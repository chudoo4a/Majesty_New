#!/usr/bin/env python3
"""Быстрая CI-регрессия «Короля Гоблинов»: набор сидов против baseline-снимка.

Гейт запускает tests/campaign_player.gd на фиксированных сидах (по умолчанию
101–112, balanced, 600 с, living=on, delay=90) и сравнивает результат с
baseline-снимком tools/regression/baseline.json:

  - жёстко: rc=0, без SCRIPT ERROR/Parse Error у каждого прогона;
  - исходы по сидам: расхождений не больше допуска (max_outcome_mismatches);
  - средние метрики (прогресс, смерти, секунды) — в пределах допусков.

Использование:
  python3 tools/regression/run_regression.py                  # прогон + сравнение
  python3 tools/regression/run_regression.py --update-baseline
  python3 tools/regression/run_regression.py --compare-only last_results.json
  python3 tools/regression/run_regression.py --seeds 101-112 --seconds 600 --workers 8

При намеренных изменениях (баланс, контент, структура карты, добавление узлов,
сдвигающих instance_id) baseline обновляется явно: --update-baseline, и снимок
коммитится вместе с изменением. Exit 0 — гейт зелёный, exit 1 — дрейф/ошибки.
"""

import argparse
import json
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor, as_completed
from datetime import datetime, timezone
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent.parent
DEFAULT_BASELINE = Path(__file__).resolve().parent / "baseline.json"
DEFAULT_LAST = Path(__file__).resolve().parent / "last_results.json"
DEFAULT_EXE = "/mnt/c/Godot/Godot_v4.8-stable_win64_console.exe"
DEFAULT_PROJECT = r"C:\Goblin-king"

DEFAULT_TOLERANCES = {
    "max_outcome_mismatches": 2,   # из 12: шум instance_id допускается, системный дрейф — нет
    "progress_pp": 5.0,            # средний прогресс, процентные пункты
    "deaths": 2.5,                 # среднее число смертей
    "seconds_pct": 20.0,           # средняя длительность, %
}


def parse_seeds(spec: str) -> list:
    """'101-112' или '1,5,7-9' -> [101..112] / [1,5,7,8,9]."""
    seeds = []
    for part in spec.split(","):
        part = part.strip()
        if not part:
            continue
        if "-" in part:
            a, b = part.split("-", 1)
            seeds.extend(range(int(a), int(b) + 1))
        else:
            seeds.append(int(part))
    return seeds


def run_one(exe: str, project: str, seed: int, args) -> dict:
    cmd = [
        exe, "--headless", "--fixed-fps", "60", "--path", project,
        "-s", "tests/campaign_player.gd", "--",
        f"--mode={args.mode}", f"--seed={seed}", f"--living={args.living}",
        f"--sim-seconds={args.seconds}", f"--delay={args.delay}",
        "--no-visuals", "--refresh-world",
    ]
    t0 = time.time()
    try:
        r = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                           text=True, timeout=args.run_timeout)
        txt, rc = r.stdout, r.returncode
    except subprocess.TimeoutExpired as e:
        txt = e.stdout or ""
        if isinstance(txt, bytes):
            txt = txt.decode("utf-8", "ignore")
        rc = -9
    wall = round(time.time() - t0, 1)

    row, endline = None, ""
    errors = []
    for line in txt.splitlines():
        if line.startswith("[PLAYER] "):
            try:
                row = json.loads(line[len("[PLAYER] "):])
            except Exception:
                pass
        elif line.startswith("[PLAYER_END]"):
            endline = line
        elif "SCRIPT ERROR" in line or "Parse Error" in line or "ERROR" in line:
            errors.append(line.strip())
    return {
        "seed": seed, "rc": rc, "wall": wall, "row": row,
        "end": endline, "errors": errors[:5],
    }


def aggregates(results: list) -> dict:
    outcomes = {}
    secs, progs, deaths = [], [], []
    errors = 0
    for rec in results:
        if rec["rc"] != 0 or rec["errors"]:
            errors += 1
        row = rec.get("row") or {}
        oc = row.get("outcome", "missing")
        outcomes[oc] = outcomes.get(oc, 0) + 1
        for key, dst in (("seconds", secs), ("progress", progs), ("deaths", deaths)):
            v = row.get(key)
            if isinstance(v, (int, float)):
                dst.append(float(v))
    def mean(xs):
        return round(sum(xs) / len(xs), 2) if xs else 0.0
    return {
        "runs": len(results),
        "errors": errors,
        "outcomes": outcomes,
        "mean_seconds": mean(secs),
        "mean_progress": mean(progs),
        "mean_deaths": mean(deaths),
    }


def compare(results: list, baseline: dict, tol: dict) -> tuple:
    """-> (ok, report_lines)."""
    lines = []
    ok = True
    agg = aggregates(results)
    lines.append(f"runs={agg['runs']} errors={agg['errors']} outcomes={agg['outcomes']}")
    lines.append(f"mean_progress={agg['mean_progress']} mean_deaths={agg['mean_deaths']} "
                 f"mean_seconds={agg['mean_seconds']}")

    if agg["errors"] > 0:
        ok = False
        lines.append(f"FAIL: прогоны с ошибками rc/SCRIPT: {agg['errors']}")
    if agg["runs"] != int(baseline["aggregates"]["runs"]):
        ok = False
        lines.append(f"FAIL: число прогонов {agg['runs']} != baseline {baseline['aggregates']['runs']}")

    # Исходы по сидам
    base_runs = {int(k): v for k, v in baseline["runs"].items()}
    mism = []
    for rec in results:
        seed = rec["seed"]
        want = base_runs.get(seed, {}).get("outcome")
        got = (rec.get("row") or {}).get("outcome")
        if want is None:
            mism.append(f"{seed}: нет в baseline")
        elif want != got:
            mism.append(f"{seed}: baseline={want} got={got}")
    max_mism = int(tol.get("max_outcome_mismatches", DEFAULT_TOLERANCES["max_outcome_mismatches"]))
    if mism:
        lines.append(f"outcome mismatches {len(mism)}/{agg['runs']} (допуск {max_mism}): "
                     + "; ".join(mism))
        if len(mism) > max_mism:
            ok = False
            lines.append("FAIL: расхождение исходов сверх допуска")
    else:
        lines.append("outcome mismatches 0 — исходы совпали по всем сидам")

    # Средние метрики против baseline
    ba = baseline["aggregates"]
    checks = [
        ("mean_progress", "progress_pp", abs, "прогресс (п.п.)"),
        ("mean_deaths", "deaths", abs, "смерти"),
        ("mean_seconds", "seconds_pct", None, "секунды (%)"),
    ]
    for key, tkey, mode, label in checks:
        base_v = float(ba.get(key, 0.0))
        cur_v = float(agg.get(key, 0.0))
        tol_v = float(tol.get(tkey, DEFAULT_TOLERANCES[tkey]))
        if key == "mean_seconds":
            diff_pct = abs(cur_v - base_v) / base_v * 100.0 if base_v > 0 else 0.0
            lines.append(f"{label}: base={base_v} cur={cur_v} diff={diff_pct:.1f}% (допуск {tol_v}%)")
            if diff_pct > tol_v:
                ok = False
                lines.append(f"FAIL: {label} за пределами допуска")
        else:
            diff = abs(cur_v - base_v)
            lines.append(f"{label}: base={base_v} cur={cur_v} diff={diff:.2f} (допуск {tol_v})")
            if diff > tol_v:
                ok = False
                lines.append(f"FAIL: {label} за пределами допуска")

    # Распределение исходов (информативно)
    bo, co = ba.get("outcomes", {}), agg.get("outcomes", {})
    lines.append(f"outcomes baseline={bo} current={co}")
    return ok, lines


def main() -> int:
    ap = argparse.ArgumentParser(description="Быстрая регрессия: сиды против baseline-снимка")
    ap.add_argument("--exe", default=DEFAULT_EXE)
    ap.add_argument("--project", default=DEFAULT_PROJECT)
    ap.add_argument("--seeds", default="101-112")
    ap.add_argument("--mode", default="balanced")
    ap.add_argument("--living", default="on")
    ap.add_argument("--delay", type=int, default=90)
    ap.add_argument("--seconds", type=int, default=1200)
    ap.add_argument("--workers", type=int, default=8)
    ap.add_argument("--run-timeout", type=int, default=900)
    ap.add_argument("--baseline", default=str(DEFAULT_BASELINE))
    ap.add_argument("--out", default=str(DEFAULT_LAST))
    ap.add_argument("--update-baseline", action="store_true")
    ap.add_argument("--compare-only", metavar="RESULTS_JSON",
                    help="сравнить уже сохранённый результат без запуска")
    args = ap.parse_args()

    baseline_path = Path(args.baseline)
    tol = dict(DEFAULT_TOLERANCES)

    if args.compare_only:
        results = json.loads(Path(args.compare_only).read_text(encoding="utf-8"))
        if baseline_path.exists():
            baseline = json.loads(baseline_path.read_text(encoding="utf-8"))
            tol.update(baseline.get("tolerances", {}))
        else:
            print(f"FAIL: baseline не найден: {baseline_path} (сгенерируйте --update-baseline)")
            return 1
        ok, lines = compare(results, baseline, tol)
        for ln in lines:
            print(ln)
        print("REGRESSION:", "PASS" if ok else "FAIL")
        return 0 if ok else 1

    seeds = parse_seeds(args.seeds)
    print(f"START regression: {len(seeds)} сидов ({args.seeds}), mode={args.mode}, "
          f"{args.seconds}s, workers={args.workers} (0%)", flush=True)

    results = []
    done = 0
    last_bucket = 0
    with ThreadPoolExecutor(max_workers=args.workers) as ex:
        futs = {ex.submit(run_one, args.exe, args.project, s, args): s for s in seeds}
        for fut in as_completed(futs):
            rec = fut.result()
            results.append(rec)
            done += 1
            row = rec.get("row") or {}
            print(f"PROGRESS {done * 100 // len(seeds)}% ({done}/{len(seeds)}): "
                  f"seed={rec['seed']} rc={rec['rc']} outcome={row.get('outcome')} "
                  f"t={row.get('seconds')} wall={rec['wall']} errs={len(rec['errors'])}",
                  flush=True)
            bucket = (done * 20) // len(seeds)
            if bucket > last_bucket:
                last_bucket = bucket
    results.sort(key=lambda r: r["seed"])

    out_path = Path(args.out)
    out_path.write_text(json.dumps(results, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"results -> {out_path}", flush=True)

    if args.update_baseline:
        try:
            sha = subprocess.run(["git", "-C", str(REPO_ROOT), "rev-parse", "--short", "HEAD"],
                                 stdout=subprocess.PIPE, text=True).stdout.strip()
        except Exception:
            sha = ""
        baseline = {
            "created": datetime.now(timezone.utc).isoformat(timespec="seconds"),
            "git_sha": sha,
            "params": {
                "seeds": seeds, "mode": args.mode, "living": args.living,
                "delay": args.delay, "sim_seconds": args.seconds,
                "project": args.project,
            },
            "tolerances": tol,
            "runs": {
                str(r["seed"]): {
                    "outcome": (r.get("row") or {}).get("outcome"),
                    "seconds": (r.get("row") or {}).get("seconds"),
                    "progress": (r.get("row") or {}).get("progress"),
                    "deaths": (r.get("row") or {}).get("deaths"),
                } for r in results
            },
            "aggregates": aggregates(results),
        }
        baseline_path.write_text(json.dumps(baseline, ensure_ascii=False, indent=1),
                                 encoding="utf-8")
        print(f"BASELINE UPDATED -> {baseline_path} (sha={sha})", flush=True)
        bad = aggregates(results)["errors"]
        if bad:
            print(f"FAIL: {bad} прогонов с ошибками — baseline не должен фиксировать ошибки")
            return 1
        return 0

    if not baseline_path.exists():
        print(f"FAIL: baseline не найден: {baseline_path}")
        print("Сгенерируйте его: python3 tools/regression/run_regression.py --update-baseline")
        return 1
    baseline = json.loads(baseline_path.read_text(encoding="utf-8"))
    tol.update(baseline.get("tolerances", {}))

    # Параметры должны совпадать с baseline иначе сравнение бессмысленно
    bp = baseline.get("params", {})
    for key, cur in (("mode", args.mode), ("living", args.living),
                     ("delay", args.delay), ("sim_seconds", args.seconds)):
        if key in bp and bp[key] != cur:
            print(f"FAIL: параметр {key}={cur} отличается от baseline {bp[key]} — "
                  f"либо верните параметры, либо обновите baseline осознанно")
            return 1

    ok, lines = compare(results, baseline, tol)
    for ln in lines:
        print(ln)
    print("REGRESSION:", "PASS" if ok else "FAIL")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
