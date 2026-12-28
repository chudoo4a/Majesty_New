#Requires -Version 5.1
# Keep the public commands and bounds in sync with tools/godot.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$command = if ($args.Count) { $args[0] } else { 'play' }
$fixed = @('--headless', '--fixed-fps', '60')
$release = Join-Path $root '.godot/sim-release-win64'
$engine = $null
$projectPath = $root

function Show-Usage {
    [Console]::Error.WriteLine('godot.ps1 play|version|check|test|journey|maps|ui|living|series|sim')
    [Console]::Error.WriteLine('godot.ps1 player|player-fast|player-cold [balanced|stealth|aggressive|raid] [seed] [on|off|frozen] [seconds] [delay]')
    exit 2
}

if ($command -cin 'player', 'player-fast', 'player-cold') {
    if ($args.Count -gt 6) { Show-Usage }
    $values = @('balanced', '101', 'on', '180', '0')
    for ($i = 1; $i -lt $args.Count; $i++) { $values[$i-1] = [string]$args[$i] }
    $style, $seed, $living, $seconds, $delay = $values
    if ($style -cnotin 'balanced','stealth','aggressive','raid' -or
        $living -cnotin 'on','off','frozen') { Show-Usage }
    foreach ($value in $seed, $seconds, $delay) {
        if ($value -cnotmatch '\A[0-9]+\z' -or $null -eq ($value -as [int])) { Show-Usage }
    }
    if ([int]$seed -lt 1 -or [int]$seconds -lt 1 -or [int]$seconds -gt 3600 -or
        [int]$delay -gt 3600 -or ([int]$delay -gt 0 -and $living -ne 'on')) { Show-Usage }

    $bot = @("--mode=$style", "--seed=$seed", "--living=$living", "--sim-seconds=$seconds", "--delay=$delay")
    if ($command -ne 'player') {
        $bot += '--no-visuals'
        if ($command -eq 'player-cold') { $bot += '--refresh-world' }
        $console = Join-Path $release 'engine_console.exe'
        if ((Test-Path -LiteralPath $console -PathType Leaf) -and
            (Test-Path -LiteralPath "$release/engine.exe" -PathType Leaf) -and
            (Test-Path -LiteralPath "$release/project.godot" -PathType Leaf) -and
            (Test-Path -LiteralPath "$release/source.godot" -PathType Leaf)) {
            if ((Get-FileHash -LiteralPath "$root/project.godot").Hash -eq
                (Get-FileHash -LiteralPath "$release/source.godot").Hash) {
                $engine = $console
                $projectPath = $release
            } else {
                Write-Warning 'Project settings changed. Using editor. Run tools/install-sim-release.ps1 again.'
            }
        }
    } else {
        # headless-симулятор по умолчанию data-only; player — явный opt-in с HUD.
        $bot += '--visuals=1'
    }

    $options = $fixed
    if (!$engine) { $options += @('-s', 'res://tests/campaign_player.gd') }
    $options += @('--') + $bot
} else {
    if ($args.Count -gt 1) { Show-Usage }
    $suites = @{test='run_tests'; journey='journey'; maps='campaign_maps'; ui='ui'; living='living_world'; series='living_series'}
    switch -CaseSensitive ($command) {
        'play' { $options = @() }
        'version' { $options = @('--version') }
        'check' { $options = @('--headless', '--check-only', '-s', 'res://scripts/game.gd') }
        'sim' { $options = $fixed + @('-s','res://tests/sim_stats.gd','--','--fixed-fps=60','--sim-seconds=60','--sim-seed=555','--sim-scenario=mixed') }
        default {
            if ($command -cnotin $suites.Keys) { Show-Usage }
            $options = $fixed + @('-s', "res://tests/$($suites[$command]).gd")
        }
    }
}

if (!$engine) {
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
}
$options = @('--path', $projectPath) + $options
& $engine @options
exit $LASTEXITCODE
