#!/usr/bin/env python3
import json
import os
import sqlite3
import urllib.parse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

ROOT = Path(__file__).resolve().parent
STATIC = ROOT / 'static'
DB_PATH = ROOT / 'data' / 'stats.db'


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
        raw_json TEXT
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
    CREATE TABLE IF NOT EXISTS world_events (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        run_id INTEGER,
        t REAL,
        event TEXT,
        meta_json TEXT
    );
    ''')
    conn.commit()
    conn.close()


def json_response(handler, obj, status=200):
    data = json.dumps(obj, ensure_ascii=False).encode('utf-8')
    handler.send_response(status)
    handler.send_header('Content-Type', 'application/json; charset=utf-8')
    handler.send_header('Content-Length', str(len(data)))
    handler.send_header('Access-Control-Allow-Origin', '*')
    handler.end_headers()
    handler.wfile.write(data)


def read_json(handler):
    length = int(handler.headers.get('Content-Length', '0'))
    raw = handler.rfile.read(length) if length > 0 else b'{}'
    return json.loads(raw.decode('utf-8'))


def ingest_run(payload):
    conn = db()
    cur = conn.cursor()
    cur.execute('''INSERT INTO runs(scenario,seed,seconds,goblins_alive,enemies_alive,gold,phase,raw_json)
                   VALUES(?,?,?,?,?,?,?,?)''', (
        payload.get('scenario'),
        payload.get('seed'),
        payload.get('seconds'),
        payload.get('goblins_alive'),
        payload.get('enemies_alive'),
        payload.get('gold'),
        str(payload.get('phase')),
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
    for w in (payload.get('world_events') or [])[:2000]:
        cur.execute('INSERT INTO world_events(run_id,t,event,meta_json) VALUES(?,?,?,?)', (
            run_id, w.get('t'), w.get('event'), json.dumps(w.get('meta') or {}, ensure_ascii=False)
        ))
    conn.commit()
    conn.close()
    return run_id


def _collect_policy_paths(rows):
    agg = {}
    for row in rows:
        raw = row[0] if isinstance(row, (tuple, list, sqlite3.Row)) else row
        try:
            ex = json.loads(raw or '{}')
        except Exception:
            continue
        act = str(ex.get('policy_action', '') or '')
        path = str(ex.get('policy_path', '') or '')
        if not act and not path:
            continue
        key = (act, path)
        agg[key] = agg.get(key, 0) + 1
    return [{'action': k[0], 'path': k[1], 'n': v} for k, v in sorted(agg.items(), key=lambda kv: (-kv[1], kv[0]))]


def _run_filters(args):
    where = []
    vals = []
    min_s = args.get('min_seconds', [''])[0].strip()
    max_s = args.get('max_seconds', [''])[0].strip()
    scenario = args.get('scenario', [''])[0].strip()
    if min_s != '':
        where.append('seconds >= ?')
        vals.append(float(min_s))
    if max_s != '':
        where.append('seconds <= ?')
        vals.append(float(max_s))
    if scenario != '':
        where.append('scenario = ?')
        vals.append(scenario)
    clause = ('WHERE ' + ' AND '.join(where)) if where else ''
    return clause, vals


def query_runs(args=None):
    args = args or {}
    clause, vals = _run_filters(args)
    conn = db()
    rows = conn.execute(f'SELECT * FROM runs {clause} ORDER BY id DESC LIMIT 500', vals).fetchall()
    result = []
    for r in rows:
        item = dict(r)
        counters = conn.execute('SELECT name,value FROM run_counters WHERE run_id=?', (r['id'],)).fetchall()
        item['counters'] = {c['name']: c['value'] for c in counters}
        result.append(item)
    conn.close()
    return result


def query_summary(args=None):
    args = args or {}
    clause, vals = _run_filters(args)
    conn = db()
    runs = conn.execute(f'SELECT COUNT(*) as n FROM runs {clause}', vals).fetchone()['n']
    by_scenario = [dict(r) for r in conn.execute(f'''
        SELECT scenario, COUNT(*) as runs, AVG(goblins_alive) as avg_goblins_alive,
               AVG(enemies_alive) as avg_enemies_alive, AVG(gold) as avg_gold
        FROM runs {clause} GROUP BY scenario ORDER BY runs DESC''', vals).fetchall()]
    # counters/state totals need run id filter
    id_rows = conn.execute(f'SELECT id FROM runs {clause}', vals).fetchall()
    ids = [r['id'] for r in id_rows]
    counter_avg = []
    state_totals = []
    decision_reasons = []
    policy_paths = []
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
            SELECT extra_json FROM decision_events
            WHERE run_id IN ({ph}) AND extra_json LIKE '%policy_%' ''', ids).fetchall()
        policy_paths = _collect_policy_paths(policy_rows)
    conn.close()
    return {
        'runs': runs,
        'by_scenario': by_scenario,
        'counter_avg': counter_avg,
        'state_totals': state_totals,
        'decision_reasons': decision_reasons,
        'policy_paths': policy_paths,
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
    item['state_samples'] = {}
    for x in conn.execute('SELECT side,state,samples FROM run_state_samples WHERE run_id=?', (run_id,)).fetchall():
        item['state_samples'].setdefault(x['side'], {})[x['state']] = x['samples']
    item['goblins'] = [dict(x) for x in conn.execute('SELECT * FROM goblin_snapshots WHERE run_id=? ORDER BY id', (run_id,)).fetchall()]
    item['decisions'] = [dict(x) for x in conn.execute('SELECT * FROM decision_events WHERE run_id=? ORDER BY id DESC LIMIT 300', (run_id,)).fetchall()]
    item['decision_reasons'] = [dict(x) for x in conn.execute('''
        SELECT action, reason, COUNT(*) as n, AVG(score) as avg_score
        FROM decision_events WHERE run_id=? GROUP BY action, reason ORDER BY n DESC LIMIT 100''', (run_id,)).fetchall()]
    item['policy_paths'] = _collect_policy_paths(conn.execute('''
        SELECT extra_json FROM decision_events WHERE run_id=? AND extra_json LIKE '%policy_%' ''', (run_id,)).fetchall())
    try:
        raw = json.loads(item.get('raw_json') or '{}')
        item['timeline'] = raw.get('timeline', [])
        item['config'] = raw.get('config', {})
    except Exception:
        item['timeline'] = []
        item['config'] = {}
    item['world_events'] = [dict(x) for x in conn.execute('SELECT * FROM world_events WHERE run_id=? ORDER BY id DESC LIMIT 300', (run_id,)).fetchall()]
    conn.close()
    return item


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
        data = safe.read_bytes()
        self.send_response(200)
        self.send_header('Content-Type', ctype)
        self.send_header('Content-Length', str(len(data)))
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
        if path == '/api/summary':
            return json_response(self, query_summary(args))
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
    port = int(os.environ.get('PORT', '8787'))
    server = ThreadingHTTPServer(('127.0.0.1', port), Handler)
    print(f'[dashboard] http://127.0.0.1:{port}  db={DB_PATH}')
    server.serve_forever()
