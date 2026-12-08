# Architect · Phase 01

Integré la identidad Pliegue, los controles de apertura, la ventana compacta y el diagnóstico bilingüe en el inspector existente. El motor Rust valida el Place ID y el adaptador macOS se encarga de seleccionar el bundle, verificar firma y entregar la solicitud. La investigación y las pruebas físicas diferenciaron tres resultados: entrega del enlace, confirmación del proceso y carga visual de la experiencia.

Para mantener el coste en reposo acotado se usan notificaciones AppKit y tareas de inspección que se agrupan cuando coinciden. El monitor de conectividad se crea bajo petición y se cancela al conocer la ruta o agotar su espera. La ventana compacta se cierra tras un resultado satisfactorio. El historial de fallos contiene hasta cinco categorías en memoria.

Revisé los cambios y las pruebas de los agentes. El ZIP pasó Privacy Guard y ambos contenedores coincidieron con sus SHA-256. Monté el DMG de solo lectura, comparé su app con la compilación y verifiqué la firma y arquitectura ARM64. El perfil de publicación de DMG de Privacy Guard disponible para este entorno es específico de otro proyecto. El DMG de FerruBlox queda como entrega local.

La evidencia de experiencia, cierre, repetición y rendimiento se mantiene en [QA de Phase 01](../QA-01.md). El repositorio contiene código y documentación. Las capturas de la sesión se conservan localmente.
