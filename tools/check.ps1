#Requires -Version 5.1
# Локальная автоматическая проверка для Windows: импорт + ключевые наборы + короткая вылазка.
# Движок: GODOT_BIN, .godot/engine.exe или godot_console.exe в PATH.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$engine = $env:GODOT_BIN
if (!$engine) {
    $engine = Join-Path $root '.godot/engine.exe'
    if (!(Test-Path -LiteralPath $engine -PathType Leaf)) {
        $engine = Get-Command godot_console.exe,godot.exe,godot4.exe -CommandType Application -ErrorAction SilentlyContinue |
            Select-Object -First 1 -ExpandProperty Source
    }
}
if (!$engine -or !(Test-Path -LiteralPath $engine -PathType Leaf)) {
    throw 'Godot 4 not found. Set GODOT_BIN to the full path of the Godot console executable.'
}

Write-Host "== import ($engine)"
& $engine --headless --path $root --import
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

foreach ($suite in 'run_tests', 'ui', 'living_world', 'campaign_maps') {
    Write-Host "== tests/$suite.gd"
    & $engine --headless --fixed-fps 60 --path $root -s "res://tests/$suite.gd"
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

Write-Host '== short campaign (player-cold, balanced, seed 101, 60s)'
$argsList = @('--headless', '--fixed-fps', '60', '--path', $root, '-s', 'res://tests/campaign_player.gd', '--',
    '--mode=balanced', '--seed=101', '--living=on', '--sim-seconds=60', '--delay=0', '--no-visuals', '--refresh-world')
$output = & $engine @argsList 2>&1 | Out-String
Write-Host $output
if ($LASTEXITCODE -ne 0 -or $output -notmatch '(?m)^\[PLAYER\] ') {
    Write-Error 'Короткая вылазка не выдала [PLAYER]'
    exit 1
}
Write-Host '== OK'
