#requires -Version 5.1
# speak-agent tray: reads the inbox file and speaks it.
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Speech

$mutex = New-Object System.Threading.Mutex($false, 'Global\SpeakAgentTray')
if (-not $mutex.WaitOne(0)) { exit }

$dataDir = Join-Path $env:LOCALAPPDATA 'speak-agent'
$logDir = Join-Path $dataDir 'logs'
$script:inbox = if ($env:SPEAK_AGENT_INBOX) { $env:SPEAK_AGENT_INBOX } else { Join-Path $dataDir 'inbox.txt' }
New-Item -ItemType Directory -Path $dataDir -Force | Out-Null
New-Item -ItemType Directory -Path $logDir -Force | Out-Null
$script:log = Join-Path $logDir 'tray.log'

function Write-Log($m) {
    try { Add-Content -LiteralPath $script:log -Value ('{0:HH:mm:ss} {1}' -f (Get-Date), $m) -Encoding UTF8 } catch { }
}
Write-Log "START pid=$PID inbox=$script:inbox"
[System.Windows.Forms.Application]::SetUnhandledExceptionMode([System.Windows.Forms.UnhandledExceptionMode]::CatchException)
[System.Windows.Forms.Application]::add_ThreadException({
    param($sender, $e)
    Write-Log ("UI ERROR: " + $e.Exception.ToString())
})
AppDomain::CurrentDomain.add_UnhandledException({
    param($sender, $e)
    Write-Log ("FATAL: " + $e.ExceptionObject)
})

$script:synth = New-Object System.Speech.Synthesis.SpeechSynthesizer
$script:synth.Rate = 0
$script:synth.Volume = 100
try {
    $installed = $script:synth.GetInstalledVoices() | Where-Object { $_.Enabled }
    $pref = $installed | Where-Object { $_.VoiceInfo.Name -match 'Sabina|Helena|Laura|Spanish|Espa' } | Select-Object -First 1
    if ($pref) { $script:synth.SelectVoice($pref.VoiceInfo.Name) }
    Write-Log ("VOICE " + $script:synth.Voice.Name)
} catch {
    Write-Log ("VOICE ERR " + $_.Exception.Message)
}

$script:delaySeconds = if ($env:SPEAK_AGENT_DELAY) { [int]$env:SPEAK_AGENT_DELAY } else { 1 }
$script:paused = $false
$script:muteFile = Join-Path $dataDir 'muted.flag'
$script:muted = Test-Path $script:muteFile
$script:pending = $null
$script:lastText = ''
$script:lastSpoken = ''
$script:queued = $null
$script:speakAt = $null
if (Test-Path $script:inbox) { $script:lastWrite = (Get-Item -LiteralPath $script:inbox).LastWriteTimeUtc } else { $script:lastWrite = [datetime]::MinValue }

$bmp = New-Object System.Drawing.Bitmap 32, 32
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$g.Clear([System.Drawing.Color]::Transparent)
$bg = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(0, 120, 215))
$g.FillEllipse($bg, 0, 0, 31, 31)
$white = [System.Drawing.Brushes]::White
$g.FillRectangle($white, 7, 13, 5, 6)
$poly = @(
    (New-Object System.Drawing.Point(12, 13)),
    (New-Object System.Drawing.Point(18, 8)),
    (New-Object System.Drawing.Point(18, 24)),
    (New-Object System.Drawing.Point(12, 19))
)
$g.FillPolygon($white, $poly)
$pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::White, 2)
$g.DrawArc($pen, 16, 10, 8, 12, -60, 120)
$icon = [System.Drawing.Icon]::FromHandle($bmp.GetHicon())
$g.Dispose()

$notify = New-Object System.Windows.Forms.NotifyIcon
$notify.Icon = $icon
$notify.Text = 'speak-agent'
$notify.Visible = $true

$menu = New-Object System.Windows.Forms.ContextMenuStrip
$itemPlayPause = $menu.Items.Add('Pausa')
$itemStop = $menu.Items.Add('Parar')
$itemRepeat = $menu.Items.Add('Repetir ultima')
[void]$menu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator))
$itemMute = $menu.Items.Add('Voz PC: Encendida')
if ($script:muted) { $itemMute.Text = 'Voz PC: Apagada' }
[void]$menu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator))
$itemFolder = $menu.Items.Add('Abrir carpeta')
$itemExit = $menu.Items.Add('Salir')
$notify.ContextMenuStrip = $menu

$itemPlayPause.add_Click({
    if ($script:synth.State -eq 'Speaking') {
        $script:synth.Pause()
        $script:paused = $true
    } elseif ($script:synth.State -eq 'Paused') {
        $script:synth.Resume()
        $script:paused = $false
    } else {
        $script:paused = $false
        if ($script:pending) {
            $script:lastSpoken = $script:pending
            $script:synth.SpeakAsync($script:pending)
            $script:pending = $null
        } elseif ($script:lastText) {
            $script:lastSpoken = $script:lastText
            $script:synth.SpeakAsync($script:lastText)
        }
    }
})

$itemStop.add_Click({
    $script:synth.SpeakAsyncCancelAll()
    $script:paused = $false
    $script:pending = $null
})

$itemRepeat.add_Click({
    if ($script:lastText) {
        $script:synth.SpeakAsyncCancelAll()
        Start-Sleep -Milliseconds 150
        $script:lastSpoken = $script:lastText
        $script:synth.SpeakAsync($script:lastText)
    }
})

$itemFolder.add_Click({ Start-Process explorer.exe $dataDir })

$itemMute.add_Click({
    $script:muted = -not $script:muted
    try {
        if ($script:muted) {
            Set-Content -LiteralPath $script:muteFile -Value (Get-Date -Format 's') -Encoding UTF8
            $script:synth.SpeakAsyncCancelAll()
            $script:paused = $false
            $script:pending = $null
            $script:queued = $null
            $script:speakAt = $null
        } else {
            Remove-Item -LiteralPath $script:muteFile -ErrorAction SilentlyContinue
        }
    } catch { Write-Log ("MUTE ERR " + $_.Exception.Message) }
    $itemMute.Text = if ($script:muted) { 'Voz PC: Apagada' } else { 'Voz PC: Encendida' }
    $notify.Text = if ($script:muted) { 'speak-agent (voz PC apagada)' } else { 'speak-agent' }
    Write-Log ("MUTE " + $script:muted)
})

$itemExit.add_Click({
    $r = [System.Windows.Forms.MessageBox]::Show('Cerrar speak-agent? La voz del PC dejara de funcionar hasta el proximo inicio.', 'speak-agent', [System.Windows.Forms.MessageBoxButtons]::YesNo, [System.Windows.Forms.MessageBoxIcon]::Question)
    if ($r -ne [System.Windows.Forms.DialogResult]::Yes) { return }
    $timer.Stop()
    $notify.Visible = $false
    $notify.Dispose()
    [System.Windows.Forms.Application]::ExitThread()
})

$notify.add_MouseClick({
    param($sender, $e)
    if ($e.Button -eq [System.Windows.Forms.MouseButtons]::Left) {
        $menu.Show([System.Windows.Forms.Cursor]::Position)
    }
})

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 500
$timer.add_Tick({
  try {
    if ($script:synth.State -eq 'Speaking') { $itemPlayPause.Text = 'Pausa' }
    elseif ($script:synth.State -eq 'Paused') { $itemPlayPause.Text = 'Seguir' }

    if (Test-Path $script:inbox) {
        $fi = Get-Item -LiteralPath $script:inbox
        if ($fi.LastWriteTimeUtc -ne $script:lastWrite) {
            $script:lastWrite = $fi.LastWriteTimeUtc
            $content = ''
            try { $content = Get-Content -LiteralPath $script:inbox -Raw -Encoding UTF8 -ErrorAction Stop } catch { }
            if (-not [string]::IsNullOrWhiteSpace($content)) {
                $t = $content.Trim()
                if ($t -eq $script:lastSpoken) {
                    Write-Log "SKIP DUPLICADO len=$($t.Length)"
                } else {
                    $script:lastText = $t
                    if ($script:muted) {
                        Write-Log "MUTED len=$($t.Length)"
                    } else {
                        $script:queued = $t
                        $script:speakAt = (Get-Date).AddSeconds($script:delaySeconds)
                        Write-Log "QUEUED len=$($t.Length) espera=$($script:delaySeconds)s"
                    }
                }
            }
        }
    }

    if ($script:queued -and $script:speakAt -and (Get-Date) -ge $script:speakAt) {
        if ($script:paused -or $script:synth.State -eq 'Paused') {
            $script:pending = $script:queued
            $script:queued = $null
            $script:speakAt = $null
            Write-Log "PENDING"
        } else {
            $t = $script:queued
            $script:queued = $null
            $script:speakAt = $null
            if ($script:muted) {
                Write-Log "MUTED DROP len=$($t.Length)"
            } else {
            try {
                $script:synth.SpeakAsyncCancelAll()
                $script:synth.SpeakAsync($t)
                $script:lastSpoken = $t
                Write-Log "SPEAK len=$($t.Length)"
            } catch {
                Write-Log ("SPEAK ERROR: " + $_.Exception.Message)
            }
            }
        }
    }
  } catch {
    Write-Log ("TICK ERROR: " + $_.Exception.Message)
  }
})
$timer.Start()

$context = New-Object System.Windows.Forms.ApplicationContext
[System.Windows.Forms.Application]::Run($context)
$timer.Stop()
$script:synth.Dispose()
