#requires -Version 5.1
# speak-agent universal adapter: put text in the inbox, the tray speaks it.
param(
    [Parameter(Position = 0)][string]$Text,
    [string]$File,
    [switch]$Clear
)

$dataDir = Join-Path $env:LOCALAPPDATA 'speak-agent'
$inbox = if ($env:SPEAK_AGENT_INBOX) { $env:SPEAK_AGENT_INBOX } else { Join-Path $dataDir 'inbox.txt' }
New-Item -ItemType Directory -Path $dataDir -Force | Out-Null

if ($Clear) {
    if (Test-Path $inbox) { Remove-Item -LiteralPath $inbox -Force }
    return
}

if ($File) {
    $Text = Get-Content -LiteralPath $File -Raw -Encoding UTF8
} elseif (-not $Text) {
    $piped = @($input)
    if ($piped.Count -gt 0) { $Text = ($piped | Out-String) }
}

if ([string]::IsNullOrWhiteSpace($Text)) { return }

Set-Content -LiteralPath $inbox -Value $Text.Trim() -Encoding UTF8
