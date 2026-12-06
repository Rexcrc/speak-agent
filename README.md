# speak-agent

[English](README.en.md) · **Español**

Texto a voz en la bandeja del sistema para harnesses de agentes de IA en Windows.

Lee en voz alta la **respuesta final** del agente, con un icono en la bandeja para pausar,
parar o repetir. Funciona automáticamente con **OpenCode** y con **cualquier harness**
que pueda llamar a un script.

## Características

- Icono de altavoz en la bandeja (junto al Bluetooth) con **Pausa / Seguir / Parar / Repetir**.
- Lee solo la respuesta final: sin razonamiento, sin bloques de código.
- Espera un momento para que el texto aparezca antes que el audio.
- Ignora escrituras duplicadas: nunca lee dos veces la misma respuesta.
- Arranca con Windows.
- Voz en español automática (Microsoft Sabina si está instalada), configurable.
- Sin claves de API, sin nube, sin telemetría.

## Requisitos

- Windows 10/11
- PowerShell 5.1 (incluido)
- Node.js 22+ solo para el adaptador de OpenCode (OpenCode trae su propio Node)

## Instalación

```powershell
git clone https://github.com/Rexcrc/speak-agent.git
cd speak-agent
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

El instalador crea los accesos de inicio, el comando global `speak` y arranca la bandeja
más el adaptador de OpenCode.

## Cómo funciona

```
adaptador  ->  inbox.txt  ->  bandeja (SAPI)  ->  altavoces
```

- `src/tray.ps1` controla la voz y el menú de la bandeja.
- Cualquier adaptador escribe el texto en el archivo inbox; la bandeja lo lee.
- Inbox por defecto: `%LOCALAPPDATA%\speak-agent\inbox.txt`
- Logs: `%LOCALAPPDATA%\speak-agent\logs\`

## Adaptadores

### OpenCode (automático, cero tokens)

`adapters/opencode/opencode-watch.js` lee el último mensaje terminado de la base SQLite
de OpenCode y lo escribe en el inbox. El modelo no gasta tokens repitiéndose.

```powershell
node --no-warnings adapters/opencode/opencode-watch.js
```

Cambia la base con `OPENCODE_DB` si la tuya está en otro sitio.

### Cualquier harness (una línea)

Llama a `speak` con el texto final:

```powershell
speak "Compilación terminada."
Get-Content .\respuesta.md | speak
speak -File .\respuesta.md
```

El instalador pone `speak.cmd` en tu `PATH` de usuario.

## Pausa / parar

Clic izquierdo en el icono de la bandeja:

- **Pausa / Seguir**
- **Parar**
- **Repetir última**
- **Voz PC: Encendida / Apagada** — silencia el PC de forma persistente (útil cuando el
  teléfono ya lee las respuestas). Queda guardado en `%LOCALAPPDATA%\speak-agent\muted.flag`;
  "Repetir última" sigue funcionando aunque esté apagada.
- **Abrir carpeta**
- **Salir**

## Voz en el teléfono a la vez

speak-agent no sabe nada de la app del teléfono: solo lee la respuesta final del agente en la PC.
Si además usas una app móvil que lee las respuestas en voz alta (por ejemplo
[OpenCode Mobile](https://getopencode.app), o cualquier cliente con TTS), vas a oír la misma
respuesta dos veces. **No hay integración entre las dos**: son dos reproductores independientes
sobre la misma sesión.

Lo único que las conecta es el interruptor:

1. Clic en el icono → **Voz PC: Apagada** antes de usar el modo conversación del teléfono.
2. Al terminar, **Voz PC: Encendida**.

El estado persiste hasta que lo cambies, así que no hay que apagarlo en cada respuesta.

## Actualizar

El repo es la fuente: el instalador **no copia** archivos, los lanzadores apuntan a `src\`.
Si actualizas el repo, actualizas lo que corre.

```powershell
cd speak-agent
git pull
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

Eso reinicia el tray con el código nuevo. Para el adaptador, cierra y vuelve a abrir
`speak-agent opencode` (o cierra sesión y entra). No hay nada que reinstalar aparte.

## Desinstalar

```powershell
powershell -ExecutionPolicy Bypass -File .\uninstall.ps1
```

Añade `-Purge` para borrar también `%LOCALAPPDATA%\speak-agent`.

## Licencia

MIT. Ver [LICENSE](LICENSE).
