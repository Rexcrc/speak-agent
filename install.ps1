#requires -Version 5.1
# speak-agent installer (Windows).
# Creates startup shortcuts, a global "speak" command, and starts the tray + OpenCode adapter.
param(
    [switch]$NoStartup,
    [switch]$NoStart
)

$ErrorActionPreference = 'Stop'
$repo = $PSScriptRoot
$dataDir = Join-Path $env:LOCALAPPDATA 'speak-agent'
$logDir = Join-Path $dataDir 'logs'
$binDir = Join-Path $dataDir 'bin'
New-Item -ItemType Directory -Path $dataDir, $logDir, $binDir -Force | Out-Null

function Find-Node {
    $c = Get-Command node -ErrorAction SilentlyContinue
    if ($c) { return $c.Source }
    $candidates = @(
        (Join-Path $env:LOCALAPPDATA 'hermes\node\node.exe'),
        (Join-Path $env:ProgramFiles 'nodejs\node.exe')
    )
    foreach ($p in $candidates) { if (Test-Path $p) { return $p } }
    return $null
}

$node = Find-Node

# Global "speak" command
$speakCmd = Join-Path $binDir 'speak.cmd'
$speakBody = "@echo off`r`npowershell -NoProfile -ExecutionPolicy Bypass -File `"$repo\src\speak.ps1`" %*`r`n"
Set-Content -LiteralPath $speakCmd -Value $speakBody -Encoding ascii -NoNewline

$userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
if ($userPath -notlike "*$binDir*") {
    [Environment]::SetEnvironmentVariable('Path', ($userPath.TrimEnd(';') + ';' + $binDir), 'User')
    Write-Host "PATH: agregado $binDir"
}

$ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$startup = [Environment]::GetFolderPath('Startup')

# Hidden launcher (no console window)
$trayVbs = Join-Path $dataDir 'tray.vbs'
$trayVbsBody = "Set sh = CreateObject(`"WScript.Shell`")`r`nsh.Run `"powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"`"$repo\src\tray.ps1`"`"`", 0, False`r`n"
Set-Content -LiteralPath $trayVbs -Value $trayVbsBody -Encoding ascii -NoNewline

if (-not $NoStartup) {
    $ws = New-Object -ComObject WScript.Shell

    $lnkTray = $ws.CreateShortcut((Join-Path $startup 'speak-agent tray.lnk'))
    $lnkTray.TargetPath = "$env:SystemRoot\System32\wscript.exe"
    $lnkTray.Arguments = "`"$trayVbs`""
    $lnkTray.WorkingDirectory = $dataDir
    $lnkTray.Description = 'speak-agent tray'
    $lnkTray.Save()

    if ($node) {
        $vbs = Join-Path $dataDir 'opencode-watch.vbs'
        $vbsBody = "Set sh = CreateObject(`"WScript.Shell`")`r`nsh.Run `"`"`"$node`"`" --no-warnings `"`"$repo\adapters\opencode\opencode-watch.js`"`"`", 0, False`r`n"
        Set-Content -LiteralPath $vbs -Value $vbsBody -Encoding ascii -NoNewline

        $lnkWatch = $ws.CreateShortcut((Join-Path $startup 'speak-agent opencode.lnk'))
        $lnkWatch.TargetPath = "$env:SystemRoot\System32\wscript.exe"
        $lnkWatch.Arguments = "`"$vbs`""
        $lnkWatch.WorkingDirectory = $dataDir
        $lnkWatch.Description = 'speak-agent OpenCode adapter'
        $lnkWatch.Save()
    }
}

if (-not $NoStart) {
    Start-Process -FilePath "$env:SystemRoot\System32\wscript.exe" -ArgumentList @("`"$trayVbs`"")
    if ($node) {
        Start-Process -FilePath 'wscript.exe' -ArgumentList @((Join-Path $dataDir 'opencode-watch.vbs')) -WindowStyle Hidden
    }
}

Write-Host ''
Write-Host 'speak-agent installed.'
Write-Host ("  tray:     " + (Join-Path $repo 'src\tray.ps1'))
if ($node) { Write-Host ("  opencode: enabled (node: " + $node + ")") } else { Write-Host '  opencode: disabled (node not found)' }
Write-Host ("  inbox:    " + (Join-Path $dataDir 'inbox.txt'))
Write-Host ("  speak:    " + $speakCmd)
