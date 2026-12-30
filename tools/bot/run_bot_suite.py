#!/usr/bin/env python3
"""Run the Goblin King bot suite and upload [SIM_JSON] payloads to the local dashboard.

The bot itself is tests/bot_autoplay.gd (three modes: aggressive, stealth, balanced).
This script starts one headless Godot process per (mode, seed), saves payload JSON/log
next to the Windows project, and optionally POSTs every payload to the dashboard
(http://127.0.0.1:8787/api/runs by default).

Example (WSL + Windows Godot, default paths):
    python3 tools/bot/run_bot_suite.py --seeds 101-110 --modes balanced,stealth,aggressive \
        --sim-seconds 240 --workers 5

Windows:
    python tools\\bot\\run_bot_suite.py --godot "C:\\Godot\\Godot_v4.8-stable_win64_console.exe" \
        --project "C:\\Goblin-king" --project-wsl "C:\\Goblin-king"
"""
from __future__ import annotations

import argparse
import concurrent.futures
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

DEFAULT_GODOT = "/mnt/c/Godot/Godot_v4.8-stable_win64_console.exe"
DEFAULT_PROJECT = r"C:\Goblin-king"
DEFAULT_PROJECT_WSL = "/mnt/c/Goblin-king"
DEFAULT_OUT_DIR = "/mnt/c/Goblin-king/bot_runs"
DEFAULT_UPLOAD = "http://127.0.0.1:8787/api/runs"


def parse_seeds(text: str) -> list[int]:
    out: list[int] = []
    for part in text.split(","):
        part = part.strip()
        if not part:
            continue
        if "-" in part:
            a, b = part.split("-", 1)
            lo, hi = int(a), int(b)
            step = 1 if hi >= lo else -1
            out.extend(range(lo, hi + step, step))
        else:
            out.append(int(part))
    return out


def parse_modes(text: str) -> list[str]:
    modes = [m.strip().lower() for m in text.split(",") if m.strip()]
    bad = [m for m in modes if m not in ("aggressive", "stealth", "balanced")]
    if bad:
        raise SystemExit(f"unknown modes: {bad}")
    return modes


def to_win_path(path: Path) -> str:
    """Convert /mnt/c/foo to C:/foo for a Windows Godot process; keep native paths as-is."""
    s = str(path)
    m = re.match(r"^/mnt/([a-zA-Z])/(.*)$", s)
    if m:
        return f"{m.group(1).upper()}:/{m.group(2)}"
    if os.name == "nt":
        return s.replace("\\", "/")
    return s


def windows_to_local(path_str: str, project: str, project_wsl: str) -> Path:
    """Map a Windows-style out path back to a path visible from this runner."""
    norm = path_str.replace("\\", "/")
    proj = project.replace("\\", "/").rstrip("/")
    if norm.lower().startswith(proj.lower() + "/"):
        rel = norm[len(proj) + 1:]
        return Path(project_wsl) / rel
    m = re.match(r"^([a-zA-Z]):/(.*)$", norm)
    if m and os.name != "nt":
        return Path(f"/mnt/{m.group(1).lower()}") / m.group(2)
    return Path(norm)


def parse_payload_from_log(log_text: str):
    idx = log_text.rfind("[SIM_JSON] ")
    if idx < 0:
        return None
    line = log_text[idx + len("[SIM_JSON] "):].splitlines()[0]
    try:
        return json.loads(line)
    except Exception:
        return None


def run_one(task: dict) -> dict:
    seed = task["seed"]
    mode = task["mode"]
    seconds = task["sim_seconds"]
    out_dir = Path(task["out_dir"])
    out_dir.mkdir(parents=True, exist_ok=True)
    stem = f"{mode}_{seed}"
    payload_win = f"{task['out_dir_win']}/{stem}.json"
    payload_local = windows_to_local(payload_win, task["project"], task["project_wsl"])
    log_path = out_dir / f"{stem}.log"
    cmd = [
        task["godot"], "--headless", "--fixed-fps", "60",
        "--path", task["project"],
        "-s", "res://tests/bot_autoplay.gd",
        "--",
        f"--seed={seed}", f"--mode={mode}",
        f"--sim-seconds={seconds}", "--fixed-fps=60",
        f"--objective={task.get('objective', 'legacy')}",
        f"--policy-tree={1 if task.get('policy_tree', 0) else 0}",
        f"--curves={task.get('curves', '')}",
        f"--out={payload_win}",
    ]
    t0 = time.time()
    err = ""
    payload = None
    try:
        with open(log_path, "w", encoding="utf-8", errors="replace") as lf:
            env = os.environ.copy()
            if task.get("code_hash"):
                env["GOBLIN_GIT_SHA"] = str(task["code_hash"])
            proc = subprocess.run(cmd, stdout=lf, stderr=subprocess.STDOUT,
                                  timeout=max(90.0, seconds * 1.5), check=False, env=env)
        if proc.returncode != 0:
            err = f"rc={proc.returncode}"
    except subprocess.TimeoutExpired:
        err = "timeout"
    except Exception as e:  # pragma: no cover
        err = f"launch_error: {e}"
    if payload_local.exists():
        try:
            payload = json.loads(payload_local.read_text(encoding="utf-8", errors="replace"))
        except Exception as e:
            err = err or f"bad_payload_json: {e}"
    if log_path.exists():
        txt = log_path.read_text(encoding="utf-8", errors="replace")
        if payload is None:
            payload = parse_payload_from_log(txt)
        if not err:
            for line in txt.splitlines():
                if "SCRIPT ERROR" in line or "Parse Error" in line:
                    err = line[:200]
                    break
    elapsed_real = time.time() - t0
    result = {
        "mode": mode, "seed": seed, "real_seconds": round(elapsed_real, 1),
        "error": err, "payload": payload, "log": str(log_path),
    }
    if payload:
        res = summarize_payload(payload)
        res.update({"mode": mode, "seed": seed, "real_seconds": result["real_seconds"], "log": str(log_path)})
        result["summary"] = res
    return result


def summarize_payload(d: dict) -> dict:
    c = d.get("counters") or {}
    gobs = d.get("goblins") or []
    levels = [int(g.get("level", 1)) for g in gobs]
    cfg = d.get("config") or {}
    return {
        "scenario": d.get("scenario"),
        "ended_reason": d.get("ended_reason"),
        "phase": d.get("phase"),
        "seconds": round(float(d.get("seconds") or 0.0), 1),
        "goblins_alive": d.get("goblins_alive"),
        "enemies_alive": d.get("enemies_alive"),
        "gold": d.get("gold"),
        "lairs_destroyed": int(c.get("lair_destroyed", 0)),
        "enemy_died": int(c.get("enemy_died", 0)),
        "goblin_died": int(c.get("goblin_died", 0)),
        "goblin_spawned": int(c.get("goblin_spawned", 0)),
        "gold_picked": int(c.get("gold_picked", 0)),
        "max_level": max(levels) if levels else 0,
        "sum_level": sum(levels),
        "bot_hire": int(c.get("bot_hire", 0)),
        "bot_revive": int(c.get("bot_revive", 0)),
        "bot_upgrade": int(c.get("bot_upgrade", 0)),
        "bot_food": int(c.get("bot_food", 0)),
        "bot_drum": int(c.get("bot_drum", 0)),
        "bot_bounty_lair": int(c.get("bot_bounty_lair", 0)),
        "bot_bounty_enemy": int(c.get("bot_bounty_enemy", 0)),
        "bot_explore": int(c.get("bot_explore", 0)),
        "bot_loot_pauses": int(c.get("bot_loot_pauses", 0)),
        "bot_village_raid": int(c.get("bot_village_raid", 0)),
        "max_level": max(levels) if levels else 0,
    }


def upload_payload(url: str, payload: dict) -> tuple[bool, object]:
    data = json.dumps(payload, ensure_ascii=False).encode("utf-8")
    req = urllib.request.Request(url, data=data, method="POST",
                                 headers={"Content-Type": "application/json"})
    last_err = None
    for attempt in range(4):
        try:
            with urllib.request.urlopen(req, timeout=30) as resp:
                obj = json.loads(resp.read().decode("utf-8"))
                if obj.get("ok"):
                    return True, obj.get("run_id")
                last_err = obj
        except urllib.error.HTTPError as e:
            last_err = f"HTTP {e.code}: {e.read().decode('utf-8', errors='replace')[:200]}"
        except Exception as e:
            last_err = str(e)
        time.sleep(0.5 * (attempt + 1))
    return False, last_err


def main() -> int:
    ap = argparse.ArgumentParser(description="Run Goblin King bot suite and upload to dashboard")
    ap.add_argument("--seeds", default="101-110")
    ap.add_argument("--modes", default="balanced,stealth,aggressive")
    ap.add_argument("--sim-seconds", type=float, default=240.0)
    ap.add_argument("--objective", default="legacy", choices=["legacy", "expedition", "portal", "ritual", "long"])
    ap.add_argument("--curves", type=str, default="",
                    help="CurvesRollout: список включённых драйвов кривых (''|none|hunger|hunger,fear)")
    ap.add_argument("--policy-tree", type=int, default=0, choices=[0, 1],
                    help="P0: enable experimental policy-tree hybrid (default 0; works in expedition/long too; expedition defaults to ritual)")
    ap.add_argument("--workers", type=int, default=5)
    ap.add_argument("--godot", default=os.environ.get("GODOT_EXE", DEFAULT_GODOT))
    ap.add_argument("--project", default=os.environ.get("GODOT_PROJECT", DEFAULT_PROJECT))
    ap.add_argument("--project-wsl", default=DEFAULT_PROJECT_WSL)
    ap.add_argument("--out-dir", default=DEFAULT_OUT_DIR)
    ap.add_argument("--upload-url", default=DEFAULT_UPLOAD)
    ap.add_argument("--no-upload", action="store_true")
    ap.add_argument("--summary-out", default="")
    ap.add_argument("--freeze", action="store_true", help="P0: run a frozen copy of the project for the whole series")
    args = ap.parse_args()

    seeds = parse_seeds(args.seeds)
    modes = parse_modes(args.modes)
    out_dir = Path(args.out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)
    out_dir_win = to_win_path(out_dir)
    project_local = Path(args.project_wsl)
    project_arg = args.project
    if args.freeze:
        src = Path(args.project_wsl)
        dst = Path(args.out_dir).parent / "frozen_runs" / "Goblin-king-run"
        if dst.exists():
            shutil.rmtree(dst)
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copytree(src, dst, ignore=shutil.ignore_patterns(".git", "art", "docs", "tools", ".opencode"))
        project_local = dst
        project_arg = to_win_path(dst)
    # P0: хеш содержимого скриптов (а не только git HEAD) — фиксирует незакоммиченные правки в SIM_JSON.
    code_hash = ""
    try:
        h = hashlib.sha256()
        for p in sorted((project_local / "scripts").glob("*.gd")) + [project_local / "tests" / "bot_autoplay.gd"]:
            if p.exists():
                h.update(p.read_bytes())
        code_hash = h.hexdigest()[:12]
    except Exception:
        code_hash = ""
    tasks = [{
        "seed": s, "mode": m, "sim_seconds": args.sim_seconds, "objective": args.objective,
        "policy_tree": args.policy_tree, "curves": args.curves,
        "godot": args.godot, "project": project_arg, "project_wsl": str(project_local),
        "out_dir": str(out_dir), "out_dir_win": out_dir_win, "code_hash": code_hash,
    } for s in seeds for m in modes]
    print(f"[suite] runs={len(tasks)} modes={modes} seeds={seeds} seconds={args.sim_seconds} policy_tree={args.policy_tree} workers={args.workers}")
    print(f"[suite] godot={args.godot} project={args.project} out={out_dir}")

    results: list[dict] = []
    t0 = time.time()
    with concurrent.futures.ThreadPoolExecutor(max_workers=max(1, args.workers)) as ex:
        futs = [ex.submit(run_one, t) for t in tasks]
        for fut in concurrent.futures.as_completed(futs):
            r = fut.result()
            results.append(r)
            s = r.get("summary")
            if s:
                print(f"[run] {r['mode']:10s} seed={r['seed']} {s['ended_reason']:10s} t={s['seconds']:6.1f}s "
                      f"g={s['goblins_alive']:2d} e={s['enemies_alive']:3d} gold={s['gold']:3d} "
                      f"lairs={s['lairs_destroyed']} kills={s['enemy_died']:2d} dead={s['goblin_died']:2d} "
                      f"maxLv={s['max_level']} ({r['real_seconds']:.1f}s real)")
            else:
                print(f"[run] {r['mode']:10s} seed={r['seed']} FAILED {r['error']} ({r['real_seconds']:.1f}s real)")
    results.sort(key=lambda r: (r["seed"], modes.index(r["mode"])))

    uploaded = 0
    if not args.no_upload and args.upload_url:
        for r in results:
            p = r.get("payload")
            if not p:
                continue
            ok, info = upload_payload(args.upload_url, p)
            if ok:
                r["run_id"] = info
                uploaded += 1
                print(f"[upload] {r['mode']} seed={r['seed']} -> run_id={info}")
            else:
                r["upload_error"] = info
                print(f"[upload] {r['mode']} seed={r['seed']} FAILED: {info}")

    summaries = [r["summary"] for r in results if r.get("summary")]
    by_mode: dict[str, dict] = {}
    for s in summaries:
        mode = s["mode"]
        b = by_mode.setdefault(mode, {"runs": 0, "wins": 0, "avg_seconds": 0.0, "avg_goblins": 0.0,
                                     "avg_gold": 0.0, "avg_lairs": 0.0, "avg_kills": 0.0,
                                     "avg_deaths": 0.0, "avg_max_level": 0.0})
        b["runs"] += 1
        if s["ended_reason"] == "won":
            b["wins"] += 1
        b["avg_seconds"] += s["seconds"]
        b["avg_goblins"] += s["goblins_alive"] or 0
        b["avg_gold"] += s["gold"] or 0
        b["avg_lairs"] += s["lairs_destroyed"]
        b["avg_kills"] += s["enemy_died"]
        b["avg_deaths"] += s["goblin_died"]
        b["avg_max_level"] += s["max_level"]
    for b in by_mode.values():
        n = max(1, b["runs"])
        for k in ("avg_seconds", "avg_goblins", "avg_gold", "avg_lairs", "avg_kills", "avg_deaths", "avg_max_level"):
            b[k] = round(b[k] / n, 2)
        b["win_rate"] = round(b["wins"] / n, 3)

    print("\n[suite] summary by mode:")
    for mode in modes:
        b = by_mode.get(mode)
        if b:
            print(f"  {mode:10s} wins={b['wins']}/{b['runs']} avg_t={b['avg_seconds']:.1f}s "
                  f"avg_g={b['avg_goblins']:.1f} avg_gold={b['avg_gold']:.1f} "
                  f"avg_lairs={b['avg_lairs']:.2f} avg_kills={b['avg_kills']:.1f} "
                  f"avg_deaths={b['avg_deaths']:.1f} avg_maxLv={b['avg_max_level']:.1f}")
    print(f"[suite] done runs={len(results)} uploaded={uploaded} real={time.time() - t0:.1f}s")

    summary = {
        "generated_at": time.strftime("%Y-%m-%dT%H:%M:%S"),
        "sim_seconds": args.sim_seconds,
        "objective": args.objective,
        "policy_tree": args.policy_tree, "curves": args.curves,
        "seeds": seeds,
        "modes": modes,
        "by_mode": by_mode,
        "runs": [{**r["summary"], "real_seconds": r.get("real_seconds"), "run_id": r.get("run_id"),
                  "error": r.get("error"), "log": r.get("log")} for r in results if r.get("summary")],
        "failures": [{"mode": r["mode"], "seed": r["seed"], "error": r["error"]} for r in results if not r.get("summary")],
    }
    if args.summary_out:
        Path(args.summary_out).parent.mkdir(parents=True, exist_ok=True)
        Path(args.summary_out).write_text(json.dumps(summary, ensure_ascii=False, indent=2), encoding="utf-8")
        print(f"[suite] summary saved: {args.summary_out}")
    return 0 if not summary["failures"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
