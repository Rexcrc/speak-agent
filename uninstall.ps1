#requires -Version 5.1
# speak-agent uninstaller (Windows).
param([switch]$Purge)

$ErrorActionPreference = 'Stop'
$dataDir = Join-Path $env:LOCALAPPDATA 'speak-agent'
$binDir = Join-Path $dataDir 'bin'
$startup = [Environment]::GetFolderPath('Startup')

Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue |
    Where-Object { $_.CommandLine -like '*speak-agent*src\tray.ps1*' -and $_.ProcessId -ne $PID } |
    ForEach-Object {
        Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue
        Write-Host "tray detenido $($_.ProcessId)"
    }

Get-CimInstance Win32_Process -Filter "Name='node.exe'" -ErrorAction SilentlyContinue |
    Where-Object { $_.CommandLine -like '*opencode-watch.js*' } |
    ForEach-Object {
        Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue
        Write-Host "adapter detenido $($_.ProcessId)"
    }

foreach ($name in @('speak-agent tray.lnk', 'speak-agent opencode.lnk')) {
    $p = Join-Path $startup $name
    if (Test-Path $p) { Remove-Item $p -Force; Write-Host "quitado $name" }
}

$userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
if ($userPath -like "*$binDir*") {
    $newPath = ($userPath -split ';' | Where-Object { $_ -and $_ -ne $binDir }) -join ';'
    [Environment]::SetEnvironmentVariable('Path', $newPath, 'User')
    Write-Host "PATH: quitado $binDir"
}

if ($Purge -and (Test-Path $dataDir)) {
    Remove-Item $dataDir -Recurse -Force
    Write-Host "borrado $dataDir"
}

Write-Host 'speak-agent uninstalled.'
