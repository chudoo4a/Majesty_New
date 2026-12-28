#Requires -Version 5.1
# Windows x64, Godot 4.6.1 stable. Optional input: official export_templates.tpz.
param([string]$Archive)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$target = Join-Path $root '.godot/sim-release-win64'
$templates = Join-Path $env:APPDATA 'Godot/export_templates/4.6.1.stable'
$packageHash = 'e6d372afd4fdfaae9571eb5e3568afcd96ce6db9a569244034154faf0ac69875'
$files = @{
    'windows_release_x86_64.exe' = '6a0266cb7571aa4d437a32094acd353f020c77dcf7ff5a3305ae45d0609e5c20'
    'windows_release_x86_64_console.exe' = '98e7bdc59225e6b0aafaffab34070bb603d3fe01081ecebfd30a4f46b64e23a7'
}

function Confirm-Hash([string]$File, [string]$Expected) {
    if ((Get-FileHash -LiteralPath $File -Algorithm SHA256).Hash -ne $Expected) {
        throw "Godot 4.6.1 SHA-256 mismatch: $File"
    }
}

function Connect-Directory([string]$Name) {
    $source = Join-Path $root $Name
    $link = Join-Path $target $Name
    if (Test-Path -LiteralPath $link) {
        $item = Get-Item -LiteralPath $link -Force
        if ($item.LinkType -ne 'Junction' -or $source -notin $item.Target) {
            throw "Unexpected directory at $link. Check the installation path."
        }
        return
    }
    New-Item -ItemType Junction -Path $link -Target $source | Out-Null
}

if (!(Test-Path -LiteralPath "$root/.godot/imported" -PathType Container)) {
    throw 'Import the project in Godot 4.6.1 before installing the simulation template.'
}
$temp = Join-Path $root ('.godot/install-' + [guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($temp) | Out-Null
try {
    $missing = $files.Keys | Where-Object { !(Test-Path -LiteralPath (Join-Path $templates $_) -PathType Leaf) }
    if ($Archive -or $missing) {
        if (!$Archive) {
            $Archive = Join-Path $temp 'templates.tpz'
            Write-Host 'Downloading official Godot 4.6.1 export templates (1.25 GB)...'
            $url = 'https://downloads.godotengine.org/?version=4.6.1&flavor=stable&slug=export_templates.tpz&platform=templates'
            $ProgressPreference = 'SilentlyContinue'
            Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $Archive
        }
        $Archive = (Resolve-Path -LiteralPath $Archive).ProviderPath
        Confirm-Hash $Archive $packageHash
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $zip = [IO.Compression.ZipFile]::OpenRead($Archive)
        try {
            foreach ($name in $files.Keys) {
                $entry = $zip.GetEntry("templates/$name")
                [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, (Join-Path $temp $name))
            }
        } finally { $zip.Dispose() }
    } else {
        foreach ($name in $files.Keys) {
            Copy-Item -LiteralPath (Join-Path $templates $name) -Destination $temp
        }
    }
    foreach ($name in $files.Keys) { Confirm-Hash (Join-Path $temp $name) $files[$name] }

    [IO.Directory]::CreateDirectory("$target/.godot") | Out-Null
    foreach ($dir in 'assets','data','scripts','scenes','tests','.godot/imported') {
        Connect-Directory $dir
    }
    foreach ($cache in 'global_script_class_cache.cfg','uid_cache.bin') {
        Copy-Item -LiteralPath "$root/.godot/$cache" -Destination "$target/.godot" -Force
    }
    # Release builds ignore -s. Start the same bot via a dedicated main scene.
    $source = Join-Path $root 'project.godot'
    $settings = [IO.File]::ReadAllText($source)
    $pattern = '(?m)^run/main_scene=[^\r\n]*'
    if ($settings -notmatch $pattern) { throw 'Missing run/main_scene in project.godot.' }
    $settings = $settings -replace $pattern, 'run/main_scene="res://tests/campaign_release.tscn"'
    [IO.File]::WriteAllText("$target/project.godot", $settings, [Text.UTF8Encoding]::new($false))
    Copy-Item -LiteralPath $source -Destination "$target/source.godot" -Force
    Move-Item -LiteralPath "$temp/windows_release_x86_64.exe" -Destination "$target/engine.exe" -Force
    Move-Item -LiteralPath "$temp/windows_release_x86_64_console.exe" -Destination "$target/engine_console.exe" -Force
    Write-Host "Installed Godot 4.6.1 simulation template in $target"
} finally {
    Remove-Item -LiteralPath $temp -Recurse -Force
}
