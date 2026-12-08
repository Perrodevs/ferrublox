# Agente 03 · macOS nativo

Implementé el módulo Swift `FerruPlatform`, su conexión con el motor Rust y cuatro pruebas XCTest. `RobloxInspector.inspect()` consulta Launch Services, los directorios de aplicaciones del sistema y del usuario y los procesos gráficos con el identificador del cliente. Conserva instalaciones distintas, incluso si fueron renombradas, y elimina alias simbólicos duplicados. La coincidencia de un proceso se basa en su identificador de bundle. [NSWorkspace](https://developer.apple.com/documentation/appkit/nsworkspace)

El inspector lee los metadatos actuales de cada instalación y presta al motor Rust hasta 64 KiB de la cabecera del ejecutable. Security.framework valida los recursos sellados, los componentes anidados y todas las arquitecturas con el requisito de Developer ID del cliente. El requisito fija el identificador de Roblox y el equipo de firma observado en la distribución instalada. Un cambio de equipo legítimo requerirá revisar esa política. El resultado representa el estado en el momento de la consulta. [Validación de código estático de Apple](https://developer.apple.com/documentation/security/secstaticcodecheckvalidity(_:_:_:))

## Verificación

El 8 de diciembre de 2026, un ejecutable Swift de prueba enlazado al motor Rust consultó el Mac físico. Detectó una copia del cliente, versión 0.748.0.7481526, compilación 7481526, arquitectura arm64 y firma oficial. Roblox estaba cerrado. El motor devolvió su versión 0.0.1-dev por la interfaz C.

Las cuatro pruebas pasaron al probar el módulo de forma aislada con SwiftPM y la biblioteca Rust real. Cubren ausencia, exclusión de Studio, proceso activo independiente, copia renombrada, deduplicación de enlaces, versión, detección ARM64 y actualización de metadatos tras reemplazar la descripción del ejecutable. La prueba de ausencia usa un directorio temporal.

La consulta es síncrona y debe ejecutarse fuera del hilo de la interfaz. Un cliente sin registro en Launch Services, fuera de las carpetas estándar y cerrado puede quedar fuera de la búsqueda.
