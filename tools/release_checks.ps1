# Godot may log a broken dependency and still exit successfully.
function Invoke-GodotBuild {
    param([string]$Engine, [string[]]$Arguments)
    $failed = $false
    $exported = $false
    & $Engine @Arguments 2>&1 | ForEach-Object {
        $line = $_.ToString() -replace '\x1b\[[0-9;]*m', ''
        if ($line -match '^\[\s*DONE\s*\] export\s*$') { $exported = $true }
        # 4.8 can query ADB shutdown after disposing the editor settings.
        # Only this exact post-export message is unrelated to game content.
        if ($exported -and $Arguments -contains 'Android' -and
            $line -eq 'ERROR: EditorSettings not instantiated yet when getting setting "export/android/shutdown_adb_on_exit".') {
            Write-Warning $line
        } elseif ($line -match '^\s*(SCRIPT )?ERROR:') {
            $failed = $true
        }
        Write-Output $line
    }
    if ($failed -or $LASTEXITCODE -ne 0) {
        throw 'Godot reported a build error. Check the import or export log.'
    }
}

function Test-ReleaseApk {
    param([string]$Package, [string]$BuildTools)
    $manifest = & (Join-Path $BuildTools 'aapt.exe') dump badging $Package
    if ($LASTEXITCODE -ne 0 -or !($manifest -match "^package: name='org\.chikenjump\.game'")) {
        throw 'Unexpected Android package.'
    }
    if ($manifest -match '^application-debuggable' -or $manifest -match '^uses-permission') {
        throw 'Review debug flags and requested permissions before releasing the offline game.'
    }
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $apk = [IO.Compression.ZipFile]::OpenRead($Package)
    try {
        $paths = $apk.Entries.FullName
        if ('assets/project.binary' -notin $paths -or 'assets/scenes/game.tscn.remap' -notin $paths) {
            throw 'Game data missing from the release.'
        }
        if ($paths -match '^assets/(tests|builds|docs|tools|addons/godot_mcp_toolkit)/|\.(keystore|jks|transfer|password\.xml)$') {
            throw 'Unexpected development or signing files in APK.'
        }
    } finally {
        $apk.Dispose()
    }
}
