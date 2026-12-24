#!/usr/bin/env python3
"""Ingest [SIM_JSON] payloads from simulation log files into the dashboard SQLite DB.

Usage:
    python3 tools/sim_dashboard/ingest_sim_logs.py /tmp/run20_*.log
"""
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import server  # noqa: E402


def main() -> int:
    paths = [Path(a) for a in sys.argv[1:]]
    if not paths:
        print('usage: ingest_sim_logs.py <log files...>')
        return 1
    server.init_db()
    ingested = 0
    for p in paths:
        if not p.exists():
            continue
        text = p.read_text(encoding='utf-8', errors='ignore')
        for line in text.splitlines():
            idx = line.find('[SIM_JSON] ')
            if idx < 0:
                continue
            raw = line[idx + len('[SIM_JSON] '):].strip()
            try:
                payload = json.loads(raw)
            except Exception as e:
                print(f'skip {p.name}: bad JSON: {e}')
                continue
            run_id = server.ingest_run(payload)
            ingested += 1
            print(f'ingested {p.name}: run_id={run_id} scenario={payload.get("scenario")} seed={payload.get("seed")} phase={payload.get("phase")}')
    print(f'done: {ingested} runs')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
