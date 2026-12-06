# speak-agent

**English** · [Español](README.md)

Tray text-to-speech for AI agent harnesses on Windows.

It reads the agent's **final answer** aloud, with a tray icon to pause, stop, or repeat.
Works automatically with **OpenCode**, and with **any harness** that can call a small script.

## Features

- Speaker tray icon (next to Bluetooth) with **Pause / Resume / Stop / Repeat**.
- Reads only the final answer: no reasoning, no code blocks.
- Waits a moment so the text is on screen before the audio starts.
- Ignores duplicate writes, so it never reads the same answer twice.
- Autostarts with Windows.
- Automatic Spanish voice (Microsoft Sabina if installed), configurable.
- No API keys, no cloud, no telemetry.

## Requirements

- Windows 10/11
- PowerShell 5.1 (built in)
- Node.js 22+ only for the OpenCode adapter (OpenCode ships its own Node)

## Install

```powershell
git clone https://github.com/Rexcrc/speak-agent.git
cd speak-agent
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

The installer creates the startup shortcuts, a global `speak` command, and starts the
tray plus the OpenCode adapter.

## How it works

```
adapter  ->  inbox.txt  ->  tray (SAPI)  ->  speakers
```

- `src/tray.ps1` owns the voice and the tray menu.
- Any adapter writes the text to the inbox file; the tray speaks it.
- Default inbox: `%LOCALAPPDATA%\speak-agent\inbox.txt`
- Logs: `%LOCALAPPDATA%\speak-agent\logs\`

## Adapters

### OpenCode (automatic, zero tokens)

`adapters/opencode/opencode-watch.js` reads the last finished message from OpenCode's
own SQLite database and feeds the inbox. The model does not pay tokens to repeat itself.

```powershell
node --no-warnings adapters/opencode/opencode-watch.js
```

Override the database with `OPENCODE_DB` if yours is elsewhere.

### Any harness (one line)

Call `speak` with the final text:

```powershell
speak "Build finished."
Get-Content .\answer.md | speak
speak -File .\answer.md
```

The installer puts `speak.cmd` on your user `PATH`.

## Pause / stop

Left click the tray icon:

- **Pause / Resume**
- **Stop**
- **Repeat last**
- **PC voice: On / Off** — mutes the PC persistently (handy when the phone already reads the
  replies). Stored in `%LOCALAPPDATA%\speak-agent\muted.flag`; "Repeat last" still works while off.
- **Open folder**
- **Exit**

## Phone voice at the same time

speak-agent knows nothing about the phone app: it only reads the agent's final answer on the PC.
If you also use a mobile app that speaks replies (for example
[OpenCode Mobile](https://getopencode.app), or any client with TTS), you will hear the same reply
twice. **There is no integration between them**: they are two independent players over the same
session.

The only link is the switch:

1. Left click the tray icon → **PC voice: Off** before using the phone's conversation mode.
2. When you are done, **PC voice: On**.

The state persists until you change it, so you do not have to mute on every reply.

## Update

The repo is the source: the installer **copies nothing**, the launchers point at `src\`.
Update the repo and you update what runs.

```powershell
cd speak-agent
git pull
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

That restarts the tray with the new code. For the adapter, close and reopen
`speak-agent opencode` (or sign out and back in). Nothing to reinstall separately.

## Uninstall

```powershell
powershell -ExecutionPolicy Bypass -File .\uninstall.ps1
```

Add `-Purge` to also delete `%LOCALAPPDATA%\speak-agent`.

## License

MIT. See [LICENSE](LICENSE).
