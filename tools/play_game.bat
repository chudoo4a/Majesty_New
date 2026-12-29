@echo off
rem Запуск самой игры (ручной прогон) из той копии, где лежит этот файл.
for %%I in ("%~dp0..") do set "GK_ROOT=%%~fI"
start "" "C:\Godot\Godot_v4.8-stable_win64.exe" --path "%GK_ROOT%"
