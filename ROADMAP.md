# Pendientes

Lista corta de lo acordado y no hecho todavía. Se tacha al cerrar (`~~así~~`), no se borra.

## Próxima tanda

- [ ] **Tag `v0.1.0`** en `main` y nota de release con lo que hay hoy (tray oculto, mute
      persistente, adaptador `session_part`, docs es/en).
- [ ] **Sección de releases** en el README: qué cambia entre versiones y cómo actualizar.
- [ ] **Captura del menú del tray** en el README (es/en): es lo que más ayuda a entender el repo
      de un vistazo.
- [ ] **`VOICE-PLAN.md`**: decisiones del setup de voz (túnel remoto, app con TTS del sistema,
      mute del PC, límites de la app móvil).

## Ideas sin fecha

- Apagar la voz del PC automáticamente cuando el teléfono esté en modo conversación.
  Hoy la app no lo expone; depende de un evento de llamada en el servidor o en el cliente.
- Reemplazar el salto de texto duplicado (`text === lastText`) para no perder dos respuestas
  idénticas seguidas.
- Tema y velocidad de voz configurables desde el menú del tray.
