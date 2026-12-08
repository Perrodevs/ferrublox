# Adaptador macOS · Phase 01

El agente macOS implementó RobloxLauncher con dos entregas de Launch Services dirigidas a la URL del bundle. La política evita sustituciones por aplicaciones en otras ubicaciones. El actor serializa solicitudes y valida el requisito de firma en disco y en el proceso recibido. El informe de integración cubre el seguimiento físico; los tests del adaptador usan un entorno inyectado.

Las pruebas cubren un auxiliar sin ventana, la transición a un nuevo PID regular, rechazo de copias sin verificar, doble solicitud, experiencia durante una sesión existente y recuperación tras un error de entrega. La observación tras la entrega tiene un límite de 12 segundos.
