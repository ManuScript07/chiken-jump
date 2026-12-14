param([string]$GodotConsole = 'godot_console.exe')

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$godot = (Get-Command $GodotConsole -CommandType Application -ErrorAction Stop).Source
$builds = Join-Path $root 'builds'
$versionLine = Select-String -LiteralPath (Join-Path $root 'project.godot') -Pattern '^config/version="([0-9.]+)"$'
if (!$versionLine) { throw 'Set the release version in project.godot first.' }
$version = $versionLine.Matches[0].Groups[1].Value
$output = Join-Path $builds 'web'
$release = Join-Path $builds "v$version"
New-Item -ItemType Directory -Force -Path $output, $release | Out-Null
if (!(Test-Path -LiteralPath (Join-Path $builds '.gdignore'))) {
    New-Item -ItemType File -Path (Join-Path $builds '.gdignore') | Out-Null
}

& $godot --headless --path $root --import
if ($LASTEXITCODE -ne 0) { throw 'Project import failed.' }
& $godot --headless --path $root --export-release Web (Join-Path $output 'index.html')
if ($LASTEXITCODE -ne 0) { throw 'Godot Web export failed.' }

# Only package the exported runtime, even if the build folder contains local diagnostics.
$files = @(
    'index.html', 'index.js', 'index.wasm', 'index.pck',
    'index.audio.worklet.js', 'index.audio.position.worklet.js',
    'index.icon.png', 'index.apple-touch-icon.png', 'index.png'
) | ForEach-Object {
    $item = Get-Item -LiteralPath (Join-Path $output $_)
    if (!$item.Length) { throw "Empty Web asset: $_" }
    $item.FullName
}
$archive = Join-Path $release "kuratenn-$version-web.zip"
Compress-Archive -LiteralPath $files -DestinationPath $archive -CompressionLevel Optimal -Force
$hash = Get-FileHash -LiteralPath $archive -Algorithm SHA256
Write-Output ("{0}  {1}" -f $hash.Hash, $archive)
