# Desarrollo de FerruBlox

Prioridad actual: macOS Apple Silicon. Mantén la lógica portable en Rust, y las llamadas a AppKit y Security en el adaptador macOS. Consulta los contratos de arquitectura antes de cambiar la ABI.

Phase 02 autoriza editar borradores propios de FerruBlox y abrir Roblox mediante el bundle verificado. La escritura al cliente queda bloqueada por la falta de una ruta compatible confirmada. Mantén el cliente, sus asociaciones de URL y sus datos intactos. Comprueba el estado ausente además del cliente instalado. No leas datos de cuenta. Mantén las dos traducciones alineadas.

Performance Lab trata los PID como datos transitorios y mantiene el historial en el dominio propio de FerruBlox. Las métricas gráficas requieren evidencia verificable de una fuente compatible. Los ensayos con Roblox deben respetar las instrucciones del usuario vigentes.

Verifica con `./scripts/test` y `./scripts/build`. Usa únicamente la identidad pública poshoDEV al sincronizar. En el entorno personal del mantenedor están activos los hooks pre-commit y pre-push de poshoDEV Privacy Guard. Antes de cualquier publicación consulta las instrucciones del directorio contenedor. Una release requiere autorización explícita y el comando `poshodev-privacy-guard publish` con notas y todos los adjuntos. Conserva localmente cualquier evidencia que contenga información personal.
