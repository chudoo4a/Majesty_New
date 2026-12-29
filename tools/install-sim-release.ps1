#Requires -Version 5.1
# Windows x64, Godot 4.8 stable. Optional input: official export_templates.tpz.
param([string]$Archive)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$target = Join-Path $root '.godot/sim-release-win64'
$templates = Join-Path $env:APPDATA 'Godot/export_templates/4.8.stable'
$packageHash = 'b8469c093e25fab3b78c8e3e12474cd962550116ba363eac7bb83adc9c730c78'
$files = @{
    'windows_release_x86_64.exe' = '582330ed96d4981bc408e6db5cf2c46033c5e46c43254f229a6ab1ee1711f9eb'
    'windows_release_x86_64_console.exe' = '807045fc41f3a28a2340e142399b9985c39de764fee3f07dcd682da0596e9abe'
}

function Confirm-Hash([string]$File, [string]$Expected) {
    if ((Get-FileHash -LiteralPath $File -Algorithm SHA256).Hash -ne $Expected) {
        throw "Godot 4.8 SHA-256 mismatch: $File"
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
    throw 'Import the project in Godot 4.8 before installing the simulation template.'
}
$temp = Join-Path $root ('.godot/install-' + [guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($temp) | Out-Null
try {
    $missing = $files.Keys | Where-Object { !(Test-Path -LiteralPath (Join-Path $templates $_) -PathType Leaf) }
    if ($Archive -or $missing) {
        if (!$Archive) {
            $Archive = Join-Path $temp 'templates.tpz'
            Write-Host 'Downloading official Godot 4.8 export templates (1.25 GB)...'
            $url = 'https://downloads.godotengine.org/?version=4.8&flavor=stable&slug=export_templates.tpz&platform=templates'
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
    Write-Host "Installed Godot 4.8 simulation template in $target"
} finally {
    Remove-Item -LiteralPath $temp -Recurse -Force
}
