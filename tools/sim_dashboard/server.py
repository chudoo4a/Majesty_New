#!/usr/bin/env python3
import datetime
import json
import math
import gzip
import os
import sqlite3
import time
import urllib.parse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

ROOT = Path(__file__).resolve().parent
STATIC = ROOT / 'static'
DB_PATH = ROOT / 'data' / 'stats.db'
LIVE_DIR = ROOT / 'data' / 'live_runs'
ANALYTICS_CACHE_PATH = ROOT / 'data' / 'analytics_cache.json'
ANALYTICS_CACHE_VERSION = 4
MOTIVATION_TREE_PATH = STATIC / 'motivation_tree.json'


def load_motivation_tree():
    """Статическое дерево мотиваций v3 (описание + формулы для сайта аналитики)."""
    try:
        return json.loads(MOTIVATION_TREE_PATH.read_text(encoding='utf-8'))
    except Exception as e:
        print('[dashboard] motivation_tree load error:', e)
        return {}

# Базовые цены улучшений короля (scripts/main.gd); фактические цены зависят от давления.
KING_UPGRADE_BASE = {
    'padded_litter': 45, 'royal_coin_purse': 40, 'reinforced_straps': 80, 'war_drum_skin': 75,
    'hearty_stew_pot': 60, 'royal_banner': 200, 'iron_frame': 80, 'repair_kit': 95,
    'watchtower': 180, 'guardian_plate': 150, 'guardian_arrows': 210,
}
UPGRADE_ORDER = ['padded_litter', 'royal_coin_purse', 'hearty_stew_pot', 'reinforced_straps',
                 'war_drum_skin', 'iron_frame', 'repair_kit', 'royal_banner', 'watchtower',
                 'guardian_plate', 'guardian_arrows']


def db():
    conn = sqlite3.connect(DB_PATH)
    conn.row_factory = sqlite3.Row
    return conn


def init_db():
    conn = db()
    cur = conn.cursor()
    cur.executescript('''
    CREATE TABLE IF NOT EXISTS runs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        scenario TEXT,
        seed INTEGER,
        seconds REAL,
        goblins_alive INTEGER,
        enemies_alive INTEGER,
        gold INTEGER,
        phase TEXT,
        ended_reason TEXT,
        source TEXT DEFAULT 'sim',
        session_id TEXT,
        tags TEXT DEFAULT '[]',
        raw_json TEXT
    );
    CREATE TABLE IF NOT EXISTS live_sessions (
        session_id TEXT PRIMARY KEY,
        run_id INTEGER,
        ingested_at TEXT DEFAULT CURRENT_TIMESTAMP
    );
    CREATE TABLE IF NOT EXISTS run_counters (
        run_id INTEGER,
        name TEXT,
        value REAL,
        PRIMARY KEY(run_id, name)
    );
    CREATE TABLE IF NOT EXISTS run_state_samples (
        run_id INTEGER,
        side TEXT,
        state TEXT,
        samples INTEGER,
        PRIMARY KEY(run_id, side, state)
    );
    CREATE TABLE IF NOT EXISTS goblin_snapshots (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        run_id INTEGER,
        name TEXT,
        level INTEGER,
        hp INTEGER,
        max_hp INTEGER,
        motivation REAL,
        personal_gold INTEGER,
        state TEXT
    );
    CREATE TABLE IF NOT EXISTS decision_events (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        run_id INTEGER,
        t REAL,
        unit_name TEXT,
        unit_type TEXT,
        team TEXT,
        action TEXT,
        prev_action TEXT,
        target TEXT,
        reason TEXT,
        score REAL,
        alt1_action TEXT,
        alt1_score REAL,
        alt2_action TEXT,
        alt2_score REAL,
        hp REAL,
        hp_max REAL,
        motivation REAL,
        danger REAL,
        dist_target REAL,
        extra_json TEXT
    );
    CREATE TABLE IF NOT EXISTS goblin_decision_events (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        run_id INTEGER,
        t REAL,
        unit_name TEXT,
        unit_type TEXT,
        team TEXT,
        action TEXT,
        prev_action TEXT,
        target TEXT,
        reason TEXT,
        score REAL,
        alt1_action TEXT,
        alt1_score REAL,
        alt2_action TEXT,
        alt2_score REAL,
        hp REAL,
        hp_max REAL,
        motivation REAL,
        danger REAL,
        dist_target REAL,
        extra_json TEXT
    );
    CREATE TABLE IF NOT EXISTS world_events (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        run_id INTEGER,
        t REAL,
        event TEXT,
        meta_json TEXT
    );
    CREATE INDEX IF NOT EXISTS idx_run_counters_run ON run_counters(run_id);
    CREATE INDEX IF NOT EXISTS idx_state_samples_run ON run_state_samples(run_id);
    CREATE INDEX IF NOT EXISTS idx_goblin_snapshots_run ON goblin_snapshots(run_id);
    CREATE INDEX IF NOT EXISTS idx_decision_events_run ON decision_events(run_id);
    CREATE INDEX IF NOT EXISTS idx_goblin_decision_events_run ON goblin_decision_events(run_id);
    CREATE INDEX IF NOT EXISTS idx_world_events_run ON world_events(run_id);
    ''')
    # Миграция старых баз: колонки источника/сессии/тегов для разметки живых прогонов.
    cols = {row[1] for row in conn.execute('PRAGMA table_info(runs)').fetchall()}
    if 'source' not in cols:
        conn.execute("ALTER TABLE runs ADD COLUMN source TEXT DEFAULT 'sim'")
    if 'session_id' not in cols:
        conn.execute("ALTER TABLE runs ADD COLUMN session_id TEXT")
    if 'tags' not in cols:
        conn.execute("ALTER TABLE runs ADD COLUMN tags TEXT DEFAULT '[]'")
    if 'ended_reason' not in cols:
        conn.execute("ALTER TABLE runs ADD COLUMN ended_reason TEXT")
    conn.execute("UPDATE runs SET source='sim' WHERE source IS NULL OR source=''")
    # Backfill outcome for old runs from stored raw_json (payload or config).
    missing = conn.execute("SELECT id, raw_json FROM runs WHERE ended_reason IS NULL OR ended_reason=''").fetchall()
    for row in missing:
        try:
            raw = json.loads(row['raw_json'] or '{}')
            reason = raw.get('ended_reason') or (raw.get('config') or {}).get('ended_reason') or raw.get('final_reason') or ''
            if reason:
                conn.execute("UPDATE runs SET ended_reason=? WHERE id=?", (str(reason), row['id']))
        except Exception:
            pass
    conn.commit()
    conn.close()


def json_response(handler, obj, status=200):
    data = json.dumps(obj, ensure_ascii=False).encode('utf-8')
    handler.send_response(status)
    handler.send_header('Content-Type', 'application/json; charset=utf-8')
    handler.send_header('Content-Length', str(len(data)))
    handler.send_header('Access-Control-Allow-Origin', '*')
    handler.send_header('Cache-Control', 'no-store')
    handler.end_headers()
    handler.wfile.write(data)


def read_json(handler):
    length = int(handler.headers.get('Content-Length', '0'))
    raw = handler.rfile.read(length) if length > 0 else b'{}'
    return json.loads(raw.decode('utf-8'))


def ingest_run(payload):
    scenario = str(payload.get('scenario') or '')
    source = str(payload.get('source') or ('live_gameplay' if scenario == 'live_play' else 'sim'))
    session_id = str(payload.get('session_id') or '')
    tags = payload.get('tags') or (['live', 'manual', 'gameplay'] if source == 'live_gameplay' else [])
    ended_reason = str(payload.get('ended_reason') or (payload.get('config') or {}).get('ended_reason') or payload.get('final_reason') or '')
    conn = db()
    cur = conn.cursor()
    cur.execute('''INSERT INTO runs(scenario,seed,seconds,goblins_alive,enemies_alive,gold,phase,ended_reason,source,session_id,tags,raw_json)
                   VALUES(?,?,?,?,?,?,?,?,?,?,?,?)''', (
        payload.get('scenario'),
        payload.get('seed'),
        payload.get('seconds'),
        payload.get('goblins_alive'),
        payload.get('enemies_alive'),
        payload.get('gold'),
        str(payload.get('phase')),
        ended_reason,
        source,
        session_id,
        json.dumps(tags, ensure_ascii=False),
        json.dumps(payload, ensure_ascii=False),
    ))
    run_id = cur.lastrowid
    for k, v in (payload.get('counters') or {}).items():
        cur.execute('INSERT OR REPLACE INTO run_counters(run_id,name,value) VALUES(?,?,?)', (run_id, str(k), float(v)))
    for side, states in (payload.get('state_samples') or {}).items():
        for st, val in (states or {}).items():
            cur.execute('INSERT OR REPLACE INTO run_state_samples(run_id,side,state,samples) VALUES(?,?,?,?)',
                        (run_id, str(side), str(st), int(val)))
    for g in (payload.get('goblins') or []):
        cur.execute('''INSERT INTO goblin_snapshots(run_id,name,level,hp,max_hp,motivation,personal_gold,state)
                       VALUES(?,?,?,?,?,?,?,?)''', (
            run_id, g.get('name'), g.get('level'), g.get('hp'), g.get('max_hp'),
            g.get('motivation'), g.get('personal_gold'), str(g.get('state'))
        ))
    for d in (payload.get('decisions') or [])[:5000]:
        cur.execute('''INSERT INTO decision_events(run_id,t,unit_name,unit_type,team,action,prev_action,target,reason,score,alt1_action,alt1_score,alt2_action,alt2_score,hp,hp_max,motivation,danger,dist_target,extra_json)
                       VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)''', (
            run_id, d.get('t'), d.get('unit_name'), d.get('unit_type'), d.get('team'), d.get('action'), d.get('prev_action'),
            d.get('target'), d.get('reason'), d.get('score'), d.get('alt1_action'), d.get('alt1_score'), d.get('alt2_action'), d.get('alt2_score'),
            d.get('hp'), d.get('hp_max'), d.get('motivation'), d.get('danger'), d.get('dist_target'), json.dumps(d.get('extra') or {}, ensure_ascii=False)
        ))
    for d in (payload.get('goblin_decisions') or [])[:5000]:
        cur.execute('''INSERT INTO goblin_decision_events(run_id,t,unit_name,unit_type,team,action,prev_action,target,reason,score,alt1_action,alt1_score,alt2_action,alt2_score,hp,hp_max,motivation,danger,dist_target,extra_json)
                       VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)''', (
            run_id, d.get('t'), d.get('unit_name'), d.get('unit_type'), d.get('team'), d.get('action'), d.get('prev_action'),
            d.get('target'), d.get('reason'), d.get('score'), d.get('alt1_action'), d.get('alt1_score'), d.get('alt2_action'), d.get('alt2_score'),
            d.get('hp'), d.get('hp_max'), d.get('motivation'), d.get('danger'), d.get('dist_target'), json.dumps(d.get('extra') or {}, ensure_ascii=False)
        ))
    for w in (payload.get('world_events') or [])[:2000]:
        cur.execute('INSERT INTO world_events(run_id,t,event,meta_json) VALUES(?,?,?,?)', (
            run_id, w.get('t'), w.get('event'), json.dumps(w.get('meta') or {}, ensure_ascii=False)
        ))
    conn.commit()
    conn.close()
    return run_id


def live_dirs():
    """Основной каталог live_runs плюс резервные из GOBLIN_LIVE_RUNS_DIR (os.pathsep)."""
    dirs = [LIVE_DIR]
    extra = os.environ.get('GOBLIN_LIVE_RUNS_DIR', '')
    for part in extra.split(os.pathsep):
        part = part.strip()
        if part:
            p = Path(part).expanduser()
            if p not in dirs:
                dirs.append(p)
    return dirs


def ingest_live_runs():
    """Scan tools/sim_dashboard/data/live_runs/*.json and fallback directories.

    Manual game sessions write scenario='live_play' / source='live_gameplay';
    files starting with '_' are in-progress checkpoints and are skipped.
    Fallback paths (e.g. Godot user://live_runs when res:// is read-only) can be
    passed via GOBLIN_LIVE_RUNS_DIR. Deduplication is by session_id.
    Payloads may be plain .json or gzip .json.gz (Godot writes the latter from 7C).
    """
    dirs = live_dirs()
    if not any(d.exists() for d in dirs):
        return 0
    init_db()
    conn = db()
    ingested = 0
    files = []
    seen_paths = set()
    for d in dirs:
        if d.exists():
            for path in sorted(list(d.glob('*.json')) + list(d.glob('*.json.gz'))):
                key = str(path.resolve())
                if key not in seen_paths:
                    seen_paths.add(key)
                    files.append(path)
    for path in files:
        if path.name.startswith('_'):
            continue
        try:
            if path.suffix == '.gz':
                with gzip.open(path, 'rt', encoding='utf-8') as fh:
                    payload = json.load(fh)
            else:
                payload = json.loads(path.read_text(encoding='utf-8'))
        except Exception as e:
            print(f'[dashboard] skip live file {path.name}: {e}')
            continue
        if not isinstance(payload, dict):
            continue
        stem = path.name
        if stem.endswith('.json.gz'):
            stem = stem[:-len('.json.gz')]
        elif stem.endswith('.json'):
            stem = stem[:-len('.json')]
        sid = str(payload.get('session_id') or stem)
        already = conn.execute('SELECT run_id FROM live_sessions WHERE session_id=?', (sid,)).fetchone()
        if already:
            continue
        payload['scenario'] = payload.get('scenario') or 'live_play'
        payload['source'] = payload.get('source') or 'live_gameplay'
        payload['session_id'] = sid
        payload.setdefault('tags', ['live', 'manual', 'gameplay'])
        try:
            run_id = ingest_run(payload)
        except Exception as e:
            print(f'[dashboard] live ingest failed {path.name}: {e}')
            continue
        conn.execute('INSERT OR REPLACE INTO live_sessions(session_id, run_id) VALUES(?,?)', (sid, run_id))
        conn.commit()
        ingested += 1
        print(f'[dashboard] ingested live run {sid} -> run_id={run_id}')
    conn.close()
    return ingested


def _collect_policy(rows):
    agg = {}
    flows = {}
    examples = []
    for row in rows:
        if isinstance(row, sqlite3.Row):
            raw = row['extra_json']
            unit_name = row['unit_name'] if 'unit_name' in row.keys() else ''
            unit_type = row['unit_type'] if 'unit_type' in row.keys() else ''
            t_val = row['t'] if 't' in row.keys() else 0.0
            action = row['action'] if 'action' in row.keys() else ''
            reason = row['reason'] if 'reason' in row.keys() else ''
        elif isinstance(row, (tuple, list)):
            raw = row[0]
            unit_name = row[1] if len(row) > 1 else ''
            unit_type = row[2] if len(row) > 2 else ''
            t_val = row[3] if len(row) > 3 else 0.0
            action = row[4] if len(row) > 4 else ''
            reason = row[5] if len(row) > 5 else ''
        else:
            raw = row
            unit_name = unit_type = action = reason = ''
            t_val = 0.0
        try:
            ex = json.loads(raw or '{}')
        except Exception:
            continue
        act = str(ex.get('policy_action', '') or '')
        path = str(ex.get('policy_path', '') or '')
        if not act and not path:
            continue
        key = (act, path)
        entry = agg.setdefault(key, {
            'action': act, 'path': path, 'n': 0,
            'weight_sum': 0.0, 'conf_sum': 0.0,
            'reason': str(ex.get('policy_reason', '') or ''),
        })
        entry['n'] += 1
        entry['weight_sum'] += float(ex.get('policy_weight', 0.0) or 0.0)
        entry['conf_sum'] += float(ex.get('policy_confidence', 0.0) or 0.0)
        for tr in (ex.get('policy_trace') or []):
            if not isinstance(tr, dict):
                continue
            node = str(tr.get('node', '') or '')
            if not node:
                continue
            nf = flows.setdefault(node, {'node': node, 'type': str(tr.get('type', '') or ''), 'yes': 0, 'no': 0, 'leaves': {}})
            br = str(tr.get('branch', '') or '')
            if br == 'yes':
                nf['yes'] += 1
            elif br == 'no':
                nf['no'] += 1
            elif br:
                nf['leaves'][br] = int(nf['leaves'].get(br, 0)) + 1
        if len(examples) < 80:
            examples.append({
                't': float(t_val or 0.0),
                'unit_name': str(unit_name or ''),
                'unit_type': str(unit_type or ''),
                'action': str(action or ''),
                'reason': str(reason or ''),
                'policy_action': act,
                'policy_path': path,
                'weight': float(ex.get('policy_weight', 0.0) or 0.0),
                'confidence': float(ex.get('policy_confidence', 0.0) or 0.0),
                'policy_reason': str(ex.get('policy_reason', '') or ''),
                'alternatives': ex.get('policy_alternatives') or [],
                'personality': str(ex.get('personality', '') or ''),
            })
    paths = []
    for key, v in sorted(agg.items(), key=lambda kv: (-kv[1]['n'], kv[0])):
        n = max(1, int(v['n']))
        paths.append({
            'action': v['action'], 'path': v['path'], 'n': int(v['n']),
            'avg_weight': round(v['weight_sum'] / n, 3),
            'avg_confidence': round(v['conf_sum'] / n, 3),
            'reason': v['reason'],
        })
    flow_list = sorted(flows.values(), key=lambda x: x['node'])
    return {'paths': paths, 'flows': flow_list, 'examples': examples}


def _collect_drives(rows):
    agg = {}
    count = 0
    for row in rows:
        raw = row[0] if isinstance(row, (tuple, list, sqlite3.Row)) else row
        try:
            ex = json.loads(raw or '{}')
        except Exception:
            continue
        dr = ex.get('drives')
        if not isinstance(dr, dict) or not dr:
            continue
        count += 1
        for k, v in dr.items():
            try:
                agg[str(k)] = agg.get(str(k), 0.0) + float(v)
            except Exception:
                pass
    if count <= 0:
        return []
    return [{'name': k, 'avg': round(v / count, 3), 'n': count} for k, v in sorted(agg.items())]


def _collect_policy_paths(rows):
    return _collect_policy(rows)['paths']


def _run_filters(args):
    where = []
    vals = []
    min_s = args.get('min_seconds', [''])[0].strip()
    max_s = args.get('max_seconds', [''])[0].strip()
    scenario = args.get('scenario', [''])[0].strip()
    source = args.get('source', [''])[0].strip()
    if min_s != '':
        where.append('seconds >= ?')
        vals.append(float(min_s))
    if max_s != '':
        where.append('seconds <= ?')
        vals.append(float(max_s))
    if scenario != '':
        where.append('scenario = ?')
        vals.append(scenario)
    if source != '':
        where.append('source = ?')
        vals.append(source)
    clause = ('WHERE ' + ' AND '.join(where)) if where else ''
    return clause, vals


def query_runs(args=None):
    args = args or {}
    clause, vals = _run_filters(args)
    conn = db()
    rows = conn.execute(f'''SELECT id, created_at, scenario, seed, seconds, goblins_alive, enemies_alive, gold, phase,
                                   ended_reason, source, session_id, tags
                           FROM runs {clause} ORDER BY id DESC LIMIT 500''', vals).fetchall()
    result = []
    for r in rows:
        item = dict(r)
        try:
            item['tags'] = json.loads(item.get('tags') or '[]')
        except Exception:
            item['tags'] = []
        counters = conn.execute('SELECT name,value FROM run_counters WHERE run_id=?', (r['id'],)).fetchall()
        item['counters'] = {c['name']: c['value'] for c in counters}
        item['is_live'] = (item.get('source') == 'live_gameplay' or item.get('scenario') == 'live_play')
        result.append(item)
    conn.close()
    return result


def _collect_monster_life(conn, ids):
    empty = {
        'substates': {}, 'migration_biomes': {}, 'lair_treasure_avg': {},
        'investigate_total': 0, 'investigate_per_min': 0.0,
        'lair_social_total': 0, 'events_runs': 0,
    }
    if not ids:
        return empty
    ph = ','.join(['?'] * len(ids))
    substates = {}
    migr_biomes = {}
    lair_treasure = {}
    investigate = 0
    social = 0
    event_runs = set()
    rows = conn.execute(f'''
        SELECT run_id, event, meta_json FROM world_events
        WHERE run_id IN ({ph}) AND event IN
        ('enemy_life_state','enemy_migration','lair_treasure_change','enemy_investigate','lair_social')
    ''', ids).fetchall()
    for r in rows:
        event_runs.add(r['run_id'])
        try:
            meta = json.loads(r['meta_json'] or '{}')
        except Exception:
            meta = {}
        ev = r['event']
        if ev == 'enemy_life_state':
            sub = meta.get('substate')
            if sub:
                substates[sub] = substates.get(sub, 0) + 1
        elif ev == 'enemy_migration':
            b = meta.get('biome') or 'unknown'
            migr_biomes[b] = migr_biomes.get(b, 0) + 1
        elif ev == 'lair_treasure_change':
            lid = str(meta.get('lair_id', '?'))
            key = (r['run_id'], lid)
            lair_treasure[key] = max(lair_treasure.get(key, 0), int(meta.get('treasure', 0) or 0))
        elif ev == 'enemy_investigate':
            investigate += 1
        elif ev == 'lair_social':
            social += 1
    per_lair = {}
    for (rid, lid), val in lair_treasure.items():
        per_lair.setdefault(lid, []).append(val)
    lair_treasure_avg = {lid: round(sum(vals) / len(vals), 1) for lid, vals in per_lair.items()}
    total_seconds = conn.execute(f'SELECT COALESCE(SUM(seconds),0) AS s FROM runs WHERE id IN ({ph})', ids).fetchone()['s'] or 0
    minutes = max(float(total_seconds) / 60.0, 0.001)
    return {
        'substates': substates,
        'migration_biomes': migr_biomes,
        'lair_treasure_avg': lair_treasure_avg,
        'investigate_total': investigate,
        'investigate_per_min': round(investigate / minutes, 3),
        'lair_social_total': social,
        'events_runs': len(event_runs),
    }


def query_summary(args=None):
    args = args or {}
    clause, vals = _run_filters(args)
    conn = db()
    runs = conn.execute(f'SELECT COUNT(*) as n FROM runs {clause}', vals).fetchone()['n']
    by_scenario = [dict(r) for r in conn.execute(f'''
        SELECT scenario, COUNT(*) as runs, AVG(goblins_alive) as avg_goblins_alive,
               AVG(enemies_alive) as avg_enemies_alive, AVG(gold) as avg_gold
        FROM runs {clause} GROUP BY scenario ORDER BY runs DESC''', vals).fetchall()]
    by_source = [dict(r) for r in conn.execute(f'''
        SELECT source, COUNT(*) as runs FROM runs {clause} GROUP BY source ORDER BY runs DESC''', vals).fetchall()]
    # counters/state totals need run id filter
    id_rows = conn.execute(f'SELECT id FROM runs {clause}', vals).fetchall()
    ids = [r['id'] for r in id_rows]
    counter_avg = []
    state_totals = []
    decision_reasons = []
    policy_paths = []
    policy_flows = []
    policy_examples = []
    drive_avgs = []
    monster_life = _collect_monster_life(conn, ids)
    if ids:
        ph = ','.join(['?'] * len(ids))
        counter_avg = [dict(r) for r in conn.execute(f'''
            SELECT name, AVG(value) as avg_value, SUM(value) as sum_value
            FROM run_counters WHERE run_id IN ({ph}) GROUP BY name ORDER BY name''', ids).fetchall()]
        state_totals = [dict(r) for r in conn.execute(f'''
            SELECT side, state, SUM(samples) as samples
            FROM run_state_samples WHERE run_id IN ({ph}) GROUP BY side, state ORDER BY side, samples DESC''', ids).fetchall()]
        decision_reasons = [dict(r) for r in conn.execute(f'''
            SELECT action, reason, COUNT(*) as n, AVG(score) as avg_score
            FROM decision_events WHERE run_id IN ({ph})
            GROUP BY action, reason ORDER BY n DESC LIMIT 50''', ids).fetchall()]
        policy_rows = conn.execute(f'''
            SELECT extra_json, unit_name, unit_type, t, action, reason FROM decision_events
            WHERE run_id IN ({ph}) AND extra_json LIKE '%policy_%' ORDER BY id DESC LIMIT 2000''', ids).fetchall()
        pdata = _collect_policy(policy_rows)
        policy_paths = pdata['paths']
        policy_flows = pdata['flows']
        policy_examples = pdata['examples']
        drive_rows = conn.execute(f'''
            SELECT extra_json FROM decision_events
            WHERE run_id IN ({ph}) AND extra_json LIKE '%"drives"%' LIMIT 3000''', ids).fetchall()
        drive_avgs = _collect_drives(drive_rows)
    conn.close()
    return {
        'runs': runs,
        'by_scenario': by_scenario,
        'by_source': by_source,
        'counter_avg': counter_avg,
        'state_totals': state_totals,
        'decision_reasons': decision_reasons,
        'policy_paths': policy_paths,
        'policy_flows': policy_flows,
        'policy_examples': policy_examples,
        'drive_avgs': drive_avgs,
        'monster_life': monster_life,
        'filters': {k:v[0] for k,v in args.items()},
    }


def query_run(run_id):
    conn = db()
    r = conn.execute('SELECT * FROM runs WHERE id=?', (run_id,)).fetchone()
    if not r:
        conn.close()
        return None
    item = dict(r)
    item['counters'] = {x['name']: x['value'] for x in conn.execute('SELECT name,value FROM run_counters WHERE run_id=?', (run_id,)).fetchall()}
    try:
        item['tags'] = json.loads(item.get('tags') or '[]')
    except Exception:
        item['tags'] = []
    item['is_live'] = (item.get('source') == 'live_gameplay' or item.get('scenario') == 'live_play')
    item['state_samples'] = {}
    for x in conn.execute('SELECT side,state,samples FROM run_state_samples WHERE run_id=?', (run_id,)).fetchall():
        item['state_samples'].setdefault(x['side'], {})[x['state']] = x['samples']
    item['goblins'] = [dict(x) for x in conn.execute('SELECT * FROM goblin_snapshots WHERE run_id=? ORDER BY id', (run_id,)).fetchall()]
    item['decisions'] = [dict(x) for x in conn.execute('SELECT * FROM decision_events WHERE run_id=? ORDER BY id DESC LIMIT 300', (run_id,)).fetchall()]
    item['goblin_decisions'] = [dict(x) for x in conn.execute('SELECT * FROM goblin_decision_events WHERE run_id=? ORDER BY id DESC LIMIT 300', (run_id,)).fetchall()]
    item['decision_reasons'] = [dict(x) for x in conn.execute('''
        SELECT action, reason, COUNT(*) as n, AVG(score) as avg_score
        FROM decision_events WHERE run_id=? GROUP BY action, reason ORDER BY n DESC LIMIT 100''', (run_id,)).fetchall()]
    policy_rows = conn.execute('''
        SELECT extra_json, unit_name, unit_type, t, action, reason FROM decision_events
        WHERE run_id=? AND extra_json LIKE '%policy_%' ORDER BY id DESC LIMIT 1000''', (run_id,)).fetchall()
    pdata = _collect_policy(policy_rows)
    item['policy_paths'] = pdata['paths']
    item['policy_flows'] = pdata['flows']
    item['policy_examples'] = pdata['examples']
    drive_rows = conn.execute('''
        SELECT extra_json FROM decision_events
        WHERE run_id=? AND extra_json LIKE '%"drives"%' LIMIT 1000''', (run_id,)).fetchall()
    item['drive_avgs'] = _collect_drives(drive_rows)
    try:
        raw = json.loads(item.get('raw_json') or '{}')
        item['timeline'] = raw.get('timeline', [])
        item['config'] = raw.get('config', {})
    except Exception:
        item['timeline'] = []
        item['config'] = {}
    item.pop('raw_json', None)
    item['world_events'] = [dict(x) for x in conn.execute('SELECT * FROM world_events WHERE run_id=? ORDER BY id DESC LIMIT 300', (run_id,)).fetchall()]
    conn.close()
    return item


def _analytics_group(scenario, source, raw, seconds):
    """Группа для графиков: сценарий + длительность серии (для live — просто live_play)."""
    if source == 'live_gameplay' or scenario == 'live_play':
        return 'live_play', 'Живой прогон'
    cfg = raw.get('config') or {}
    req = cfg.get('sim_seconds') or cfg.get('seconds_requested')
    if not req:
        req = seconds
    try:
        req_i = int(round(float(req)))
    except Exception:
        req_i = 0
    if scenario.startswith('bot_') and req_i > 0:
        return f'{scenario}@{req_i}', f'{scenario} · {req_i}с'
    return str(scenario or 'other'), str(scenario or 'other')


def _compact_timeline(raw, seconds, max_pts=48):
    tl = raw.get('timeline') or []
    if not isinstance(tl, list) or not tl:
        return {'duration': float(seconds or 0), 'samples': 0, 'pts': []}
    n = len(tl)
    if n <= max_pts:
        idxs = list(range(n))
    else:
        idxs = sorted(set(int(round(i * (n - 1) / (max_pts - 1))) for i in range(max_pts)))
    pts = []
    for i in idxs:
        st = tl[i] or {}
        if not isinstance(st, dict):
            continue
        frac = (float(i) / float(n - 1)) if n > 1 else 0.0
        pts.append([round(frac, 4), st.get('khp'), st.get('e_alive'), st.get('g_alive'), st.get('p')])
    return {'duration': float(seconds or 0), 'samples': n, 'pts': pts}


def _goblins_summary(raw):
    gs = raw.get('goblins') or []
    if not isinstance(gs, list):
        gs = []
    types = {}
    specs = {}
    levels = []
    trees = []
    maxed = 0
    pg = 0
    for g in gs:
        if not isinstance(g, dict):
            continue
        t = str(g.get('type') or '?')
        types[t] = types.get(t, 0) + 1
        sp = str(g.get('specialization') or '')
        if sp:
            specs[sp] = specs.get(sp, 0) + 1
        levels.append(float(g.get('level', 1) or 1))
        tl = g.get('tree_learned')
        if tl is not None:
            trees.append(float(tl))
        if g.get('tree_maxed'):
            maxed += 1
        pg += float(g.get('personal_gold', 0) or 0)
    return {
        'count': len(gs),
        'avg_level': round(sum(levels) / len(levels), 2) if levels else 0.0,
        'max_level': int(max(levels)) if levels else 0,
        'types': types,
        'specs': specs,
        'tree_learned_avg': round(sum(trees) / len(trees), 2) if trees else 0.0,
        'tree_learned_max': int(max(trees)) if trees else 0,
        'maxed': maxed,
        'personal_gold_avg': round(pg / len(gs), 1) if gs else 0.0,
    }


def _run_timestamp(row, raw, source):
    """Epoch seconds запуска/записи прогона: live — config.started_at, иначе created_at (UTC)."""
    cfg = raw.get('config') or {}
    if source == 'live_gameplay':
        s = cfg.get('started_at') or cfg.get('saved_at')
        if s:
            try:
                txt = str(s).strip().replace('Z', '+00:00')
                dt = datetime.datetime.fromisoformat(txt)
                # naive started_at/saved_at в config live-сессии — локальное время машины игрока
                return int(dt.timestamp()), str(s)
            except Exception:
                pass
    ca = row['created_at']
    if ca:
        try:
            dt = datetime.datetime.strptime(str(ca), '%Y-%m-%d %H:%M:%S').replace(tzinfo=datetime.timezone.utc)
            return int(dt.timestamp()), str(ca)
        except Exception:
            pass
    return 0, ''


def _derive_run_analytics(row, counters):
    raw = {}
    try:
        raw = json.loads(row['raw_json'] or '{}')
    except Exception:
        raw = {}
    scenario = str(row['scenario'] or raw.get('scenario') or '')
    source = str(row['source'] or raw.get('source') or 'sim')
    seconds = float(row['seconds'] or raw.get('seconds') or 0.0)
    cfg = raw.get('config') or {}
    req = cfg.get('sim_seconds') or cfg.get('seconds_requested') or seconds
    try:
        req_i = int(round(float(req)))
    except Exception:
        req_i = int(round(seconds))
    group_key, group_label = _analytics_group(scenario, source, raw, seconds)
    try:
        tags = json.loads(row['tags'] or '[]')
    except Exception:
        tags = []
    ended = str(row['ended_reason'] or raw.get('ended_reason') or raw.get('final_reason') or '')
    phase_s = str(raw.get('phase') if raw.get('phase') is not None else (row['phase'] or ''))
    low = ended.lower()
    if low in ('won', 'win') or phase_s in ('1', 'WON'):
        outcome = 'win'
    elif low in ('lost', 'loss') or phase_s in ('2', 'LOST'):
        outcome = 'loss'
    elif low == 'time_limit':
        outcome = 'time_limit'
    else:
        outcome = 'other'
    if not ended:
        ended = 'won' if outcome == 'win' else ('lost' if outcome == 'loss' else '')
    events = raw.get('world_events') or []
    if not isinstance(events, list):
        events = []
    upgrades = []
    for k, v in counters.items():
        if k.startswith('bot_upgrade_') and float(v or 0) > 0:
            upgrades.append(k[len('bot_upgrade_'):])
    event_upgrade_cost = {}
    for e in events:
        if not isinstance(e, dict):
            continue
        if e.get('event') == 'buy_upgrade':
            meta = e.get('meta') or {}
            uid = str(meta.get('id') or '')
            if uid and uid not in upgrades:
                upgrades.append(uid)
            if uid:
                try:
                    event_upgrade_cost[uid] = int(float(meta.get('cost') or 0))
                except Exception:
                    event_upgrade_cost[uid] = 0
    upgrade_spent = None
    if event_upgrade_cost:
        total_cost = sum(event_upgrade_cost.get(u, 0) or 0 for u in upgrades)
        if total_cost > 0:
            upgrade_spent = total_cost
    upgrades = [u for u in UPGRADE_ORDER if u in upgrades] + [u for u in upgrades if u not in UPGRADE_ORDER]
    revive_spent = int(float(counters.get('revive_gold_spent', 0) or 0))
    if revive_spent <= 0:
        for e in events:
            if isinstance(e, dict) and e.get('event') == 'goblin_revived':
                meta = e.get('meta') or {}
                try:
                    revive_spent += int(float(meta.get('cost') or 0))
                except Exception:
                    pass
    tl_pts = _compact_timeline(raw, seconds)
    khp_min = raw.get('king_hp_min')
    if khp_min is None:
        vals = [p[1] for p in tl_pts.get('pts', []) if p[1] is not None]
        if vals:
            khp_min = min(vals)
    if khp_min is None:
        vals = []
        for e in events:
            if isinstance(e, dict) and e.get('event') in ('king_under_pressure', 'king_hit'):
                meta = e.get('meta') or {}
                if 'hp' in meta:
                    try:
                        vals.append(int(meta['hp']))
                    except Exception:
                        pass
        if vals:
            khp_min = min(vals)
    pressure_end = raw.get('pressure_level_end')
    if pressure_end is None:
        pressure_end = raw.get('world_pressure_level')
    if pressure_end is None:
        pressure_end = 0
    max_pressure = raw.get('max_pressure_level')
    if max_pressure is None:
        max_pressure = pressure_end
    osc = raw.get('osc_metrics') or {}
    mode = 'live' if source == 'live_gameplay' or scenario == 'live_play' else (scenario[4:] if scenario.startswith('bot_') else scenario)
    return {
        'id': int(row['id']),
        'scenario': scenario,
        'source': source,
        'ts': _run_timestamp(row, raw, source)[0],
        'ts_src': _run_timestamp(row, raw, source)[1],
        'mode': mode,
        'group': group_key,
        'group_label': group_label,
        'seed': row['seed'],
        'tags': tags,
        'seconds': round(seconds, 2),
        'requested': req_i,
        'ended_reason': ended,
        'outcome': outcome,
        'gold': int(row['gold'] or raw.get('gold') or 0),
        'goblins_alive': int(row['goblins_alive'] or raw.get('goblins_alive') or 0),
        'enemies_alive': int(row['enemies_alive'] or raw.get('enemies_alive') or 0),
        'king_hp_min': int(khp_min) if khp_min is not None else None,
        'pressure_end': int(pressure_end or 0),
        'max_pressure': int(max_pressure or 0),
        'git_sha': str(cfg.get('git_sha') or ''),
        'policy_tree': bool(cfg.get('policy_tree') or cfg.get('policy_tree_enabled') or False),
        'osc': {
            'index': float(osc.get('osc_index', 0) or 0),
            'decisions': int(osc.get('policy_decisions', 0) or 0),
            'mismatch': int(osc.get('policy_mismatch', 0) or 0),
            'switches': int(osc.get('action_switches', 0) or 0),
            'aba_10s': int(osc.get('aba_10s', 0) or 0),
            'choices': int(osc.get('choice_decisions', 0) or 0),
        },
        'counters': counters,
        'upgrades': upgrades,
        'upgrade_spent': int(upgrade_spent) if upgrade_spent is not None else None,
        'revive_spent': int(revive_spent),
        'goblins_summary': _goblins_summary(raw),
        'timeline': tl_pts,
    }


def _build_analytics():
    init_db()
    conn = db()
    runs = conn.execute("SELECT id, created_at, scenario, seed, seconds, goblins_alive, enemies_alive, gold, phase, ended_reason, source, session_id, tags, raw_json FROM runs ORDER BY id DESC LIMIT 2000").fetchall()
    counter_rows = conn.execute('SELECT run_id, name, value FROM run_counters').fetchall()
    conn.close()
    by_run = {}
    for cr in counter_rows:
        by_run.setdefault(cr['run_id'], {})[cr['name']] = cr['value']
    items = []
    for r in runs:
        try:
            items.append(_derive_run_analytics(r, by_run.get(r['id'], {})))
        except Exception as e:
            print('[dashboard] analytics skip run', r['id'], e)
    return items


def query_analytics():
    conn = db()
    info = conn.execute('SELECT COUNT(*) AS n, COALESCE(MAX(id),0) AS mx FROM runs').fetchone()
    conn.close()
    key = f"v{ANALYTICS_CACHE_VERSION}:{info['n']}:{info['mx']}"
    if ANALYTICS_CACHE_PATH.exists():
        try:
            cached = json.loads(ANALYTICS_CACHE_PATH.read_text(encoding='utf-8'))
            if str(cached.get('cache_key')) == key and isinstance(cached.get('runs'), list):
                return cached
        except Exception:
            pass
    runs = _build_analytics()
    data = {
        'cache_key': key,
        'generated_at': time.strftime('%Y-%m-%d %H:%M:%S'),
        'upgrade_order': UPGRADE_ORDER,
        'upgrade_base_cost': KING_UPGRADE_BASE,
        'motivation_tree': load_motivation_tree(),
        'runs': runs,
    }
    try:
        ANALYTICS_CACHE_PATH.parent.mkdir(parents=True, exist_ok=True)
        ANALYTICS_CACHE_PATH.write_text(json.dumps(data, ensure_ascii=False), encoding='utf-8')
    except Exception as e:
        print('[dashboard] analytics cache write error:', e)
    return data


class Handler(BaseHTTPRequestHandler):
    def log_message(self, fmt, *args):
        print('[dashboard] ' + fmt % args)

    def _serve_static(self, path):
        if path == '/':
            path = '/index.html'
        # prevent traversal
        safe = (STATIC / path.lstrip('/')).resolve()
        if not str(safe).startswith(str(STATIC.resolve())) or not safe.exists() or not safe.is_file():
            self.send_error(404)
            return
        ctype = 'text/plain; charset=utf-8'
        if safe.suffix == '.html': ctype = 'text/html; charset=utf-8'
        elif safe.suffix == '.js': ctype = 'application/javascript; charset=utf-8'
        elif safe.suffix == '.css': ctype = 'text/css; charset=utf-8'
        elif safe.suffix == '.json': ctype = 'application/json; charset=utf-8'
        data = safe.read_bytes()
        self.send_response(200)
        self.send_header('Content-Type', ctype)
        self.send_header('Content-Length', str(len(data)))
        self.send_header('Cache-Control', 'no-store')
        self.end_headers()
        self.wfile.write(data)

    def do_OPTIONS(self):
        self.send_response(204)
        self.send_header('Access-Control-Allow-Origin', '*')
        self.send_header('Access-Control-Allow-Methods', 'GET,POST,OPTIONS')
        self.send_header('Access-Control-Allow-Headers', 'Content-Type')
        self.end_headers()

    def do_GET(self):
        parsed = urllib.parse.urlparse(self.path)
        path = parsed.path
        args = urllib.parse.parse_qs(parsed.query)
        if path in ('/api/summary', '/api/runs', '/api/analytics'):
            try:
                ingest_live_runs()
            except Exception as e:
                print('[dashboard] live scan error:', e)
        if path == '/api/summary':
            return json_response(self, query_summary(args))
        if path == '/api/analytics':
            return json_response(self, query_analytics())
        if path == '/api/runs':
            return json_response(self, {'runs': query_runs(args)})
        if path.startswith('/api/runs/'):
            try:
                run_id = int(path.rsplit('/', 1)[1])
            except ValueError:
                return json_response(self, {'error': 'bad id'}, 400)
            item = query_run(run_id)
            if not item:
                return json_response(self, {'error': 'not found'}, 404)
            return json_response(self, item)
        return self._serve_static(path)

    def do_POST(self):
        parsed = urllib.parse.urlparse(self.path)
        if parsed.path == '/api/runs':
            try:
                payload = read_json(self)
                run_id = ingest_run(payload)
                return json_response(self, {'ok': True, 'run_id': run_id})
            except Exception as e:
                return json_response(self, {'ok': False, 'error': str(e)}, 400)
        return json_response(self, {'error': 'not found'}, 404)


if __name__ == '__main__':
    init_db()
    try:
        ingest_live_runs()
    except Exception as e:
        print('[dashboard] live scan error:', e)
    port = int(os.environ.get('PORT', '8787'))
    server = ThreadingHTTPServer(('127.0.0.1', port), Handler)
    print(f'[dashboard] http://127.0.0.1:{port}  db={DB_PATH}')
    server.serve_forever()
