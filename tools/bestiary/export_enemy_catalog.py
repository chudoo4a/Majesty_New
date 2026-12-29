#!/usr/bin/env python3
"""Генерация scripts/enemy_catalog.gd из data/bestiary/json/*.json (один источник правды)."""
from __future__ import annotations
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BESTIARY = ROOT / "data" / "bestiary"
OUT = ROOT / "scripts" / "enemy_catalog.gd"


def main() -> None:
    cards = []
    for path in sorted((BESTIARY / "json").glob("*.json")):
        cards.append(json.loads(path.read_text(encoding="utf-8")))
    cards.sort(key=lambda c: c["enum_index"])
    rows = []
    for i, c in enumerate(cards):
        if c["enum_index"] != i:
            raise SystemExit(f"enum_index gap: {c['id']} has {c['enum_index']}, expected {i}")
        s = c["stats"]
        a = c["ai"]
        row = {
            "enum_name": c["enemy_type"],
            "id": c["id"],
            "tier": c["tier"],
            "base_hp": s["base_hp"], "strength": s["strength"], "agility": s["agility"],
            "armor": s["armor"], "armor_pen": s["armor_pen"], "base_dmg": s["base_dmg"],
            "base_speed": s["base_speed"], "base_cooldown": s["base_cooldown"],
            "attack_range": s["attack_range"], "aggro_range": s["aggro_range"],
            "home_radius": s["home_radius"], "leash_radius": s["leash_radius"],
            "exp_reward": s["exp_reward"], "gold_bonus": s["gold_bonus"],
            "passive_xp_interval": s["passive_xp_interval"],
            "is_smart": a["is_smart"], "neutral": a["neutral"], "prefers_king": a["prefers_king"],
            "kiting": a["kiting"], "kite_min_range": a.get("kite_min_range", 0),
            "slow_mult": a["slow_on_hit"]["mult"], "slow_time": a["slow_on_hit"]["time"],
            "charge_speed_mult": a.get("charge_speed_mult", 1.0),
            "regen_pct_per_sec": a.get("regen_pct_per_sec", 0.0),
            "retreat_mode": a["retreat"]["mode"], "retreat_ratio": a["retreat"]["ratio"],
            "is_boss": bool(c["spawn"]["boss"]),
            "cell_px_game": c["assets"]["cell_px_game"],
            "sheet_id": c["id"],
        }
        rows.append(row)
    lines = [
        "extends RefCounted",
        "## АВТОГЕНЕРАЦИЯ: tools/bestiary/export_enemy_catalog.py из data/bestiary.",
        "const TYPES := [",
    ]
    for row in rows:
        lines.append("\t" + json.dumps(row, ensure_ascii=False) + ",")
    lines += [
        "]",
        "",
        "static func count() -> int:",
        "\treturn TYPES.size()",
        "",
        "static func def_for(enemy_type: int) -> Dictionary:",
        "\tif enemy_type < 0 or enemy_type >= TYPES.size():",
        "\t\treturn TYPES[0]",
        "\treturn TYPES[enemy_type]",
        "",
        "## H7: дальний боец волны/пула. Порог attack_range >= 100 совпадает с rules.ranged_types",
        "## из data/bestiary/pools.json (6 типов); ближайший melee — SICKLE_BANDIT (34).",
        "static func is_ranged_type(enemy_type: int) -> bool:",
        "\treturn float(def_for(enemy_type).get(\"attack_range\", 0.0)) >= 100.0",
        "",
        "static func sheet_id(enemy_type: int) -> String:",
        "\treturn str(def_for(enemy_type).get(\"sheet_id\", \"enemy_rat\"))",
        "",
        "static func enum_index(enum_name: String) -> int:",
        "\tfor i in range(TYPES.size()):",
        "\t\tif str(TYPES[i].get(\"enum_name\", \"\")) == enum_name:",
        "\t\t\treturn i",
        "\treturn -1",
        "",
    ]
    OUT.write_text("\n".join(lines), encoding="utf-8")
    print(f"generated {OUT.relative_to(ROOT)}: {len(rows)} types")


if __name__ == "__main__":
    main()
