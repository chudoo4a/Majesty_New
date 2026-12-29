#!/usr/bin/env python3
"""Валидатор бестиария: JSON-карточки, enum, ассеты, промпты, статы, пулы, логова и ссылки вики."""
from __future__ import annotations

import json
import math
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BESTIARY = ROOT / "data" / "bestiary"
WIKI = ROOT / "docs" / "wiki"
BESTIARY_WIKI = WIKI / "bestiary"

ACTIVE_BIOMES = {"meadow", "dark_forest", "bog", "rocky_ridge", "old_road", "rock_cliff", "any"}
GAME_BIOMES = {"meadow", "dark_forest", "bog", "rocky_ridge", "old_road", "rock_cliff"}

# Допустимый коридор производных статов 1 уровня по тирам (с учётом архетипов-танков/боссов).
TIER_CORRIDOR = {
    1: (8, 15, 1, 3),
    2: (12, 20, 2, 4),
    3: (18, 30, 3, 6),
    4: (20, 48, 4, 9),
    5: (22, 52, 6, 10),
    6: (45, 75, 8, 14),
    # T7–T10 — боссы-POI (усилены 29.12.2026: испытание для отряда 10–12 гоблинов 6–8 ур., но убиваемы).
    7: (3000, 4700, 80, 125),
    8: (4000, 5000, 85, 130),
    9: (3800, 4500, 90, 110),
    10: (4800, 5600, 95, 115),
}

REQUIRED_CARD = [
    "schema_version", "id", "enemy_type", "enum_index", "enum_status", "name_ru",
    "biome", "biomes", "tier", "status", "in_game", "asset_status", "role",
    "tags", "description_ru", "stats", "ai", "spawn", "assets", "prompt",
]
STAT_KEYS = [
    "base_hp", "strength", "agility", "armor", "armor_pen", "base_dmg",
    "base_speed", "base_cooldown", "attack_range", "aggro_range",
    "home_radius", "leash_radius", "exp_reward", "gold_bonus", "passive_xp_interval",
]
AI_KEYS = ["is_smart", "neutral", "prefers_king", "kiting", "slow_on_hit", "retreat"]
SPAWN_KEYS = [
    "biomes", "pressure_min", "pressure_max", "wave_slots", "lair_types",
    "guard_roles", "biome_inhabitant", "boss",
]


class Validator:
    def __init__(self) -> None:
        self.errors: list[str] = []
        self.warnings: list[str] = []
        self.cards: dict[str, dict] = {}
        self.by_enum: dict[str, dict] = {}

    def err(self, msg: str) -> None:
        self.errors.append(msg)

    def warn(self, msg: str) -> None:
        self.warnings.append(msg)

    def derive_l1(self, stats: dict) -> dict:
        return {
            "hp": stats["base_hp"] + stats["strength"],
            "dmg": stats["base_dmg"] + math.floor(stats["strength"] / 2),
            "spd": stats["base_speed"] + stats["agility"],
            "cd": max(0.3, stats["base_cooldown"] - 0.02 * stats["agility"]),
        }

    def parse_enum(self) -> list[str]:
        text = (ROOT / "scripts" / "enemy.gd").read_text(encoding="utf-8")
        m = re.search(r"enum\s+EnemyType\s*\{([^}]*)\}", text)
        if not m:
            self.err("Не найден enum EnemyType в scripts/enemy.gd")
            return []
        names = [part.strip() for part in m.group(1).split(",") if part.strip()]
        return names

    def load_cards(self) -> None:
        if not (BESTIARY / "schema.json").exists():
            self.err("data/bestiary/schema.json отсутствует")
        if not (BESTIARY / "biomes.json").exists():
            self.err("data/bestiary/biomes.json отсутствует")
        files = sorted((BESTIARY / "json").glob("*.json"))
        if len(files) != 24:
            self.err(f"Ожидалось 24 карточки монстров, найдено {len(files)}")
        seen_ids = set()
        seen_enum = set()
        seen_index: dict[int, str] = {}
        for path in files:
            try:
                card = json.loads(path.read_text(encoding="utf-8"))
            except Exception as exc:
                self.err(f"{path.name}: некорректный JSON: {exc}")
                continue
            cid = card.get("id", path.stem)
            if cid != path.stem:
                self.err(f"{path.name}: id={cid!r} не совпадает с именем файла")
            if cid in seen_ids:
                self.err(f"{path.name}: дублирующийся id {cid}")
            seen_ids.add(cid)
            for key in REQUIRED_CARD:
                if key not in card:
                    self.err(f"{path.name}: нет обязательного поля {key}")
            if card.get("schema_version") != 1:
                self.err(f"{path.name}: schema_version должен быть 1")
            if card.get("status") not in ("anchor", "ready", "stub"):
                self.err(f"{path.name}: недопустимый status={card.get('status')!r}")
            if card.get("asset_status") not in ("existing", "accepted", "needs_work"):
                self.err(f"{path.name}: недопустимый asset_status={card.get('asset_status')!r}")
            if card.get("enum_status") not in ("existing", "planned_append_only"):
                self.err(f"{path.name}: недопустимый enum_status={card.get('enum_status')!r}")
            if card.get("biome") not in ACTIVE_BIOMES:
                self.err(f"{path.name}: недопустимый biome={card.get('biome')!r}")
            biomes = card.get("biomes", [])
            if not isinstance(biomes, list) or not biomes:
                self.err(f"{path.name}: biomes должен быть непустым списком")
            else:
                for b in biomes:
                    if b not in ACTIVE_BIOMES:
                        self.err(f"{path.name}: неизвестный биом {b!r} в biomes")
                if card.get("biome") not in biomes:
                    self.err(f"{path.name}: biome={card.get('biome')!r} отсутствует в biomes")
            if not isinstance(card.get("tags"), list):
                self.err(f"{path.name}: tags должен быть списком")
            et = card.get("enemy_type")
            if et in seen_enum:
                self.err(f"{path.name}: дублирующийся enemy_type {et}")
            seen_enum.add(et)
            idx = card.get("enum_index")
            if not isinstance(idx, int) or idx < 0:
                self.err(f"{path.name}: enum_index должен быть неотрицательным целым")
            elif idx in seen_index:
                self.err(f"{path.name}: enum_index {idx} уже занят {seen_index[idx]}")
            else:
                seen_index[idx] = cid
            stats = card.get("stats", {})
            if set(stats.keys()) != set(STAT_KEYS):
                self.err(f"{path.name}: stats должны содержать ровно {STAT_KEYS}")
            ai = card.get("ai", {})
            for key in AI_KEYS:
                if key not in ai:
                    self.err(f"{path.name}: в ai нет поля {key}")
            spawn = card.get("spawn", {})
            for key in SPAWN_KEYS:
                if key not in spawn:
                    self.err(f"{path.name}: в spawn нет поля {key}")
            self.cards[cid] = card
            self.by_enum[et] = card

    def check_enum(self) -> None:
        existing = self.parse_enum()
        existing_set = set(existing)
        planned_indices = []
        for cid, card in self.cards.items():
            et = card["enemy_type"]
            idx = card.get("enum_index")
            status = card["enum_status"]
            if status == "existing":
                if et not in existing_set:
                    self.err(f"{cid}: enum_status=existing, но {et} нет в EnemyType")
                elif existing.index(et) != idx:
                    self.err(f"{cid}: enum_index={idx}, а в EnemyType индекс {existing.index(et)}")
                if not card.get("in_game"):
                    self.err(f"{cid}: якорь должен иметь in_game=true")
            else:
                if et in existing_set:
                    self.err(f"{cid}: enum_status=planned_append_only, но {et} уже есть в EnemyType")
                if card.get("in_game"):
                    self.err(f"{cid}: новый тип не может иметь in_game=true до внедрения")
                if not isinstance(idx, int) or idx < len(existing):
                    self.err(f"{cid}: enum_index={idx} конфликтует с существующими 0..{len(existing)-1}")
                else:
                    planned_indices.append(idx)
        if len(set(planned_indices)) != len(planned_indices):
            self.err(f"Планируемые enum_index не уникальны: {sorted(planned_indices)}")
        expected = list(range(len(existing), len(existing) + len(planned_indices)))
        if sorted(planned_indices) != expected:
            self.err(f"Планируемые enum_index должны идти подряд с {len(existing)}: получено {sorted(planned_indices)}")
        anchors = [c for c in self.cards.values() if c["status"] == "anchor"]
        ready = [c for c in self.cards.values() if c["status"] == "ready"]
        if len(anchors) != 6 or len(ready) != 18:
            self.err(f"Ожидалось 6 якорей и 18 новых, получено {len(anchors)} и {len(ready)}")

    def check_catalog_sync(self) -> None:
        cat_path = ROOT / "scripts" / "enemy_catalog.gd"
        if not cat_path.exists():
            self.err("scripts/enemy_catalog.gd отсутствует — запустите tools/bestiary/export_enemy_catalog.py")
            return
        rows = []
        for line in cat_path.read_text(encoding="utf-8").splitlines():
            line = line.strip()
            if line.startswith("{") and line.endswith("},"):
                try:
                    rows.append(json.loads(line[:-1]))
                except Exception as exc:
                    self.err(f"enemy_catalog.gd: некорректная строка: {exc}")
        if len(rows) != len(self.cards):
            self.err(f"enemy_catalog.gd: {len(rows)} типов, ожидалось {len(self.cards)}")
            return
        by_enum = {c["enemy_type"]: c for c in self.cards.values()}
        for i, row in enumerate(rows):
            et = row.get("enum_name")
            card = by_enum.get(et)
            if card is None:
                self.err(f"enemy_catalog.gd[{i}]: неизвестный enum {et}")
                continue
            if int(card["enum_index"]) != i or card["id"] != row.get("id"):
                self.err(f"enemy_catalog.gd[{i}]: рассинхрон с карточкой {card['id']}")
            s = card["stats"]
            a = card["ai"]
            checks = {
                "base_hp": s["base_hp"], "strength": s["strength"], "agility": s["agility"],
                "armor": s["armor"], "armor_pen": s["armor_pen"], "base_dmg": s["base_dmg"],
                "base_speed": s["base_speed"], "base_cooldown": s["base_cooldown"],
                "attack_range": s["attack_range"], "aggro_range": s["aggro_range"],
                "home_radius": s["home_radius"], "leash_radius": s["leash_radius"],
                "exp_reward": s["exp_reward"], "gold_bonus": s["gold_bonus"],
                "passive_xp_interval": s["passive_xp_interval"],
                "is_smart": a["is_smart"], "neutral": a["neutral"], "prefers_king": a["prefers_king"],
                "kiting": a["kiting"], "slow_mult": a["slow_on_hit"]["mult"],
                "slow_time": a["slow_on_hit"]["time"],
                "charge_speed_mult": float(a.get("charge_speed_mult", 1.0)),
                "regen_pct_per_sec": float(a.get("regen_pct_per_sec", 0.0)),
                "retreat_mode": a["retreat"]["mode"],
                "is_boss": bool(card["spawn"]["boss"]), "sheet_id": card["id"],
            }
            for key, val in checks.items():
                if row.get(key) != val:
                    self.err(f"enemy_catalog.gd[{i}].{key}={row.get(key)!r}, ожидалось {val!r} (запустите export_enemy_catalog.py)")

    def check_stats_and_ai(self) -> None:
        for cid, card in self.cards.items():
            stats = card["stats"]
            tier = card["tier"]
            d = self.derive_l1(stats)
            # T7–T10 — коридоры боссов-POI; обычные монстры высокого тира (BRUTE T7) — по коридору T6.
            corridor_tier = tier if (tier < 7 or bool(card["spawn"].get("boss", False))) else 6
            lo_hp, hi_hp, lo_dmg, hi_dmg = TIER_CORRIDOR[corridor_tier]
            if not (lo_hp <= d["hp"] <= hi_hp):
                self.err(f"{cid}: HP ур.1={d['hp']} вне коридора T{tier} ({lo_hp}..{hi_hp})")
            if not (lo_dmg <= d["dmg"] <= hi_dmg):
                self.err(f"{cid}: DMG ур.1={d['dmg']} вне коридора T{tier} ({lo_dmg}..{hi_dmg})")
            if stats["base_cooldown"] < 0.3:
                self.err(f"{cid}: base_cooldown < 0.3")
            expected_cell = 64 if tier <= 7 else 96
            assets = card["assets"]
            if assets.get("cell_px_game") != expected_cell:
                self.err(f"{cid}: cell_px_game={assets.get('cell_px_game')} должен быть {expected_cell} для T{tier}")
            if assets.get("grid") != [4, 8]:
                self.err(f"{cid}: grid должен быть [4, 8]")

            ai = card["ai"]
            if ai["kiting"] not in ("none", "backoff", "hold"):
                self.err(f"{cid}: недопустимый kiting={ai['kiting']!r}")
            slow = ai.get("slow_on_hit", {})
            if slow.get("time", 0) > 0 and not (0 < slow.get("mult", 1) < 1):
                self.err(f"{cid}: slow_on_hit.time>0, но mult не в (0,1)")
            if slow.get("time", 0) == 0 and slow.get("mult", 1) != 1.0:
                self.err(f"{cid}: slow_on_hit.mult задан без времени")
            retreat = ai.get("retreat", {})
            if retreat.get("mode") not in ("default", "ratio", "never"):
                self.err(f"{cid}: недопустимый retreat.mode")
            charge = float(ai.get("charge_speed_mult", 1.0))
            if not (1.0 <= charge <= 2.0):
                self.err(f"{cid}: charge_speed_mult={charge} вне [1.0..2.0]")
            regen = float(ai.get("regen_pct_per_sec", 0.0))
            if not (0.0 <= regen <= 3.0):
                self.err(f"{cid}: regen_pct_per_sec={regen} вне [0..3.0]")
            if retreat.get("mode") == "ratio" and retreat.get("ratio", 0) <= 0:
                self.err(f"{cid}: retreat.mode=ratio с нулевым порогом")
            if retreat.get("mode") == "never" and retreat.get("ratio", 0) != 0:
                self.err(f"{cid}: retreat.mode=never должен иметь ratio=0")

            spawn = card["spawn"]
            slots = spawn["wave_slots"]
            if tier >= 8 and slots:
                self.err(f"{cid}: T{tier} не может быть в пулах волн")
            if spawn["boss"] and (slots or spawn.get("lair_types")):
                self.err(f"{cid}: босс не может быть в пулах волн или логовах")
            if card["status"] == "ready" and slots and (spawn["boss"] or "boss" in card["tags"]):
                self.err(f"{cid}: босс не может быть в пулах волн")
            if slots and ai["neutral"]:
                self.err(f"{cid}: нейтральный монстр не может быть в пулах волн")
            if slots and "summoner_planned" in card["tags"]:
                self.err(f"{cid}: призыватель не может быть в пулах волн")
            if "ranged" in slots and stats["attack_range"] < 100:
                self.err(f"{cid}: ranged-слот без дальнобойности (attack_range >= 100)")
            if spawn["pressure_max"] is not None and spawn["pressure_max"] < spawn["pressure_min"]:
                self.err(f"{cid}: pressure_max < pressure_min")
            for b in spawn["biomes"]:
                if b not in ACTIVE_BIOMES:
                    self.err(f"{cid}: неизвестный биом спавна {b!r}")
            if spawn["boss"] and card["status"] != "ready":
                self.err(f"{cid}: boss=true у якоря?")
            for role in spawn["guard_roles"]:
                if role not in ("key", "cell", "poi", "boss_poi"):
                    self.err(f"{cid}: недопустимая guard_role {role!r}")

    def check_assets_and_prompts(self) -> None:
        prompts_text = (BESTIARY_WIKI / "MonsterRosterPrompts.md").read_text(encoding="utf-8")
        prompt_anchors = set(re.findall(r'<a id="([a-z0-9_]+)"></a>', prompts_text))
        for cid, card in self.cards.items():
            assets = card["assets"]
            for key in ("dir", "sheet", "preview", "meta"):
                rel = assets.get(key)
                if not rel:
                    self.err(f"{cid}: пустой assets.{key}")
                    continue
                p = ROOT / rel
                if key == "dir":
                    if not p.is_dir():
                        self.err(f"{cid}: нет папки ассета {rel}")
                elif not p.is_file():
                    self.err(f"{cid}: нет файла ассета {rel}")
            if assets.get("sheet") and not (ROOT / assets["sheet"]).name.endswith("_sheet.png"):
                self.warn(f"{cid}: sheet не заканчивается на _sheet.png")
            if assets.get("preview") and not (ROOT / assets["preview"]).name.endswith("_preview.png"):
                self.warn(f"{cid}: preview не заканчивается на _preview.png")
            prompt = card["prompt"]
            pfile = ROOT / prompt["file"]
            if not pfile.is_file():
                self.err(f"{cid}: нет файла промпта {prompt['file']}")
                continue
            if prompt.get("anchor"):
                if prompt["anchor"] not in prompt_anchors:
                    self.err(f"{cid}: якорь промпта {prompt['anchor']} не найден в MonsterRosterPrompts.md")
            else:
                text = pfile.read_text(encoding="utf-8")
                if "```text" not in text:
                    self.err(f"{cid}: в файле промпта {prompt['file']} нет блока ```text")
                if cid not in text:
                    self.warn(f"{cid}: id не упомянут в {prompt['file']}")

    def check_pools_and_lairs(self) -> None:
        enum_to_card = self.by_enum
        pools = json.loads((BESTIARY / "pools.json").read_text(encoding="utf-8"))
        rules = pools.get("rules", {})
        if rules.get("ranged_cap_total") != 3:
            self.err("pools.json: ranged_cap_total должен быть 3")
        ranged_types = set(rules.get("ranged_types", []))
        def is_ranged(card: dict) -> bool:
            return card["stats"]["attack_range"] >= 100

        def is_melee_kiter(card: dict) -> bool:
            return card["stats"]["attack_range"] < 100 and card["ai"]["kiting"] != "none"

        for t in ranged_types:
            if t not in enum_to_card:
                self.err(f"pools.json: ranged_types содержит неизвестный тип {t}")
            elif not is_ranged(enum_to_card[t]):
                self.err(f"pools.json: {t} в ranged_types, но не дальник")
        for b in pools.get("by_biome", {}):
            if b not in GAME_BIOMES:
                self.err(f"pools.json: неизвестный биом {b}")
        for b, bands in pools.get("by_biome", {}).items():
            for band in bands:
                for key in ("types", "heavy", "controller"):
                    for t in band.get(key, []):
                        if t not in enum_to_card:
                            self.err(f"pools.json: {b} ссылается на неизвестный тип {t}")
                            continue
                        c = enum_to_card[t]
                        if c["tier"] >= 8:
                            self.err(f"pools.json: {t} (T{c['tier']}) не должен быть в волнах ({b})")
                        if c["ai"]["neutral"]:
                            self.err(f"pools.json: нейтрал {t} не должен быть в волнах ({b})")
                        if c["status"] == "ready" and (c["spawn"]["boss"] or "summoner_planned" in c["tags"]):
                            self.err(f"pools.json: босс/призыватель {t} не должен быть в волнах ({b})")
                        if key == "heavy" and "heavy" not in c["spawn"]["wave_slots"]:
                            self.err(f"pools.json: {t} в heavy-слоте, но wave_slots не содержит heavy")
                        if key == "controller" and "controller" not in c["spawn"]["wave_slots"]:
                            self.err(f"pools.json: {t} в controller-слоте, но wave_slots не содержит controller")
                # Проверка, что ranged-тип (дальник) в пуле входит в ranged_types.
                for t in band.get("types", []):
                    c = enum_to_card.get(t)
                    if c and is_ranged(c) and t not in ranged_types:
                        self.err(f"pools.json: дальник {t} не указан в ranged_types")

        lairs = json.loads((BESTIARY / "lairs.json").read_text(encoding="utf-8"))
        for lid, lair in lairs.get("lairs", {}).items():
            et = lair.get("enemy_type")
            if et not in enum_to_card:
                self.err(f"lairs.json: {lid} ссылается на неизвестный enemy_type {et}")
                continue
            card = enum_to_card[et]
            if lid not in card["spawn"]["lair_types"]:
                self.err(f"lairs.json: {lid} -> {et}, но в карточке {card['id']} нет lair_types {lid}")
            if lair.get("biome") != "any" and lair.get("biome") not in card.get("biomes", []):
                self.err(f"lairs.json: {lid} биом {lair.get('biome')} не совпадает с биомами {card['id']}")
            if not isinstance(lair.get("training_limit", 3), int):
                self.err(f"lairs.json: {lid} training_limit")
        for card in self.cards.values():
            for lid in card["spawn"]["lair_types"]:
                if lid not in lairs.get("lairs", {}):
                    self.err(f"{card['id']}: lair_types ссылается на отсутствующее логово {lid}")

        guards = json.loads((BESTIARY / "guard_packs.json").read_text(encoding="utf-8"))
        by_biome_guards = guards.get("by_biome", {})
        if not isinstance(by_biome_guards, dict) or not by_biome_guards:
            self.err("guard_packs.json: нет by_biome")
        for biome, packs in by_biome_guards.items():
            if biome not in GAME_BIOMES:
                self.err(f"guard_packs.json: неизвестный биом {biome}")
            if not isinstance(packs, dict) or "key" not in packs or "cage" not in packs:
                self.err(f"guard_packs.json: {biome} должен содержать key и cage")
                continue
            for pack_kind, pack in packs.items():
                if not isinstance(pack, list) or len(pack) < 2:
                    self.err(f"guard_packs.json: {biome}.{pack_kind} должен быть списком >=2")
                    continue
                for t in pack:
                    if t not in enum_to_card:
                        self.err(f"guard_packs.json: неизвестный тип {t} в {biome}.{pack_kind}")
                    elif enum_to_card[t]["status"] == "ready" and enum_to_card[t]["spawn"]["boss"]:
                        self.err(f"guard_packs.json: босс {t} не должен быть стражем ({biome}.{pack_kind})")
        # Совместимость со старой структурой (если останется в других ветках).
        for section in ("key_packs", "cage_packs"):
            for pack in guards.get(section, []):
                for t in pack.get("types", []):
                    if t not in enum_to_card:
                        self.err(f"guard_packs.json: неизвестный тип {t} в {section}")

    def check_wiki_links(self) -> None:
        index = BESTIARY_WIKI / "Bestiary.md"
        if not index.exists():
            self.err("docs/wiki/bestiary/Bestiary.md отсутствует — запустите tools/bestiary/generate_wiki.py")
            return
        pages = sorted(BESTIARY_WIKI.glob("*.md"))
        # Проверяем, что для каждого биома и каждого монстра есть страница.
        for b in json.loads((BESTIARY / "biomes.json").read_text(encoding="utf-8"))["biomes"]:
            if not (BESTIARY_WIKI / f"Bestiary-{b['id']}.md").exists():
                self.err(f"Нет страницы биома Bestiary-{b['id']}.md")
        for cid in self.cards:
            card_page = BESTIARY_WIKI / f"{cid}.md"
            if not card_page.exists():
                self.err(f"Нет карточки монстра docs/wiki/bestiary/{cid}.md")
                continue
            text = card_page.read_text(encoding="utf-8")
            for heading in ("## Описание", "## Параметры", "## Ассет монстра", "## Промпт монстра"):
                if heading not in text:
                    self.err(f"{cid}: в карточке нет раздела {heading}")
            for biomes in self.cards[cid]["biomes"]:
                if biomes == "any":
                    continue
                bpage = BESTIARY_WIKI / f"Bestiary-{biomes}.md"
                if bpage.exists() and f"({cid}.md)" not in bpage.read_text(encoding="utf-8"):
                    self.err(f"Биом {biomes} не ссылается на карточку {cid}")

        md_link_re = re.compile(r"!?\[[^\]]*\]\(([^)\s]+)\)")
        html_src_re = re.compile(r'src="([^"]+)"')
        heading_anchor_cache: dict[Path, str] = {}
        for page in pages:
            if not page.exists():
                self.err(f"Нет страницы {page.relative_to(ROOT)}")
                continue
            text = page.read_text(encoding="utf-8")
            targets = md_link_re.findall(text) + html_src_re.findall(text)
            for target in targets:
                if target.startswith(("http://", "https://", "mailto:")):
                    continue
                path_part = target.split("#", 1)[0]
                anchor = target.split("#", 1)[1] if "#" in target else ""
                if not path_part:
                    continue
                resolved = (page.parent / path_part).resolve()
                if not resolved.exists():
                    self.err(f"{page.relative_to(ROOT)}: битая ссылка {target}")
                    continue
                if anchor and resolved.is_file() and resolved.suffix == ".md" and resolved.name == "MonsterRosterPrompts.md":
                    if resolved not in heading_anchor_cache:
                        heading_anchor_cache[resolved] = resolved.read_text(encoding="utf-8")
                    if f'id="{anchor}"' not in heading_anchor_cache[resolved] and f"<a id=\"{anchor}\"" not in heading_anchor_cache[resolved]:
                        self.err(f"{page.relative_to(ROOT)}: якорь #{anchor} не найден в {resolved.name}")
            if page.parent == BESTIARY_WIKI and page.name.startswith("enemy_"):
                for cid in re.findall(r"`(enemy_(?!type\b)[a-z0-9_]+)`", text):
                    if cid not in self.cards:
                        self.err(f"{page.relative_to(ROOT)}: упомянут неизвестный id {cid}")

    def run(self) -> bool:
        self.load_cards()
        self.check_enum()
        self.check_catalog_sync()
        self.check_stats_and_ai()
        self.check_assets_and_prompts()
        self.check_pools_and_lairs()
        self.check_wiki_links()
        for w in self.warnings:
            print(f"WARN: {w}")
        if self.errors:
            print(f"FAIL: {len(self.errors)} ошибок")
            for e in self.errors[:80]:
                print(f"  - {e}")
            return False
        print(
            f"OK: {len(self.cards)} карточек "
            f"({sum(1 for c in self.cards.values() if c['status']=='anchor')} якорей, "
            f"{sum(1 for c in self.cards.values() if c['status']=='ready')} новых), "
            f"{len(list(BESTIARY_WIKI.glob('enemy_*.md')))} карточек вики"
        )
        return True


if __name__ == "__main__":
    sys.exit(0 if Validator().run() else 1)
