@echo off
cd /d %~dp0
set PORT=8787
echo Starting Goblin King Sim Dashboard on http://127.0.0.1:%PORT%
python server.py
