# QA independiente · FerruBlox 0.5.0 Alpha

Las comprobaciones usaron una copia aislada de la candidata y fixtures locales. El equipo de QA no abrió FerruBlox, Discord Desktop, Roblox Player ni juegos. Los transportes HTTP e IPC y la entrega de notificaciones de esta revisión fueron simulados. La suite completa ejecutó 48 pruebas Rust y 45 XCTest sin fallos, con formato, Clippy y auditoría del inventario en verde.

| Área | Evidencia |
| --- | --- |
| Motor Rust y ABI | `cargo test --locked --workspace` pasó 48 pruebas. Las diez de Biblioteca cubren extracción del identificador público, límites, favoritos, colecciones, consentimiento, borrado, vínculos con Rendimiento y preservación de un almacén dañado. La prueba nueva de la ABI comprueba la respuesta del motor desde su interfaz C. |
| Metadatos y caché | Cuatro XCTest nuevos cubren la ruta de metadatos pública con fixtures, selección del universo solicitado, limpieza de texto, caducidad de seis horas, reapertura del caché con permisos 0600 y una consulta sin conexión. También comprueban la carga diferida de portadas, rechazo de un CDN no admitido, liberación del caché incluso con una descarga pendiente y pausa tras HTTP 429. |
| Discord | Diez XCTest con un transporte local simulado cubren ajustes privados por defecto, identidad propia, publicación genérica, consentimiento por campo, descarte de valores no admitidos, acuses, pausa y retiro. Una prueba de QA aislada confirmó que al salir se prepara una actividad nula y se espera su acuse simulado antes de desconectar. |
| Notificaciones | Los fixtures confirman que una notificación requiere permiso del sistema y que la opción local esté activa. Comprueban que enviar un evento no solicita permiso y que el límite de 30 s por categoría se aplica aunque otras categorías sigan disponibles. Se cubre el reintento tras un fallo de entrega. |
| Cliente oficial | `codesign --verify --deep --strict --all-architectures` pasó. Los SHA-256 del ejecutable y de Info.plist coincidieron con el control de Phase 03.1. |

Se revisó la asociación a Rendimiento por PID y hora de inicio, ambos transitorios. Un token de generación descarta resultados de comprobaciones anteriores. El historial registra la experiencia solicitada como tal; un proceso firmado acredita que Player se ejecuta y carece de evidencia sobre el mundo al que se conectó.

La presencia real en un perfil de Discord sigue pendiente de un Application ID propio y de la autorización para una prueba que pueda publicar actividad. La publicación de nombre, imagen o enlace necesita una fuente legítima de experiencia confirmada. Las comprobaciones interactivas de ventanas, elementos de barra de menús y avisos de macOS corresponden al recorrido de integración.

[Pruebas de metadatos y notificaciones](../apps/macos/Tests/FerruPlatformTests/ExperienceIntegrationTests.swift) · [Pruebas de Discord](../apps/macos/Tests/FerruPlatformTests/DiscordPresenceTests.swift) · [Investigación](INTEGRATIONS_RESEARCH.md)
