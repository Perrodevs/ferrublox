# Compatibilidad · Phase 00

Inspección de solo lectura del 8 de diciembre de 2026. El equipo físico usó macOS 27.0 (26A428), Apple M5 Pro, arm64, Xcode 27.2, Swift 6.4.2, Apple Clang 21 y Rust/Cargo 1.100.0. Xcode proporciona el SDK y las herramientas de compilación. El bundle declara macOS 13 como mínimo de compilación. La ejecución física registrada corresponde a macOS 27.

| Aplicación | Versión de bundle | Build | Arquitectura | Firma |
| --- | --- | --- | --- | --- |
| Roblox Player | 0.748.0.7481526 | 7481526 | arm64 | Roblox Corporation · 2CFABCH843 |
| Roblox Studio | 0.0.0.1 | 691 | arm64 | Roblox Corporation · 2CFABCH843 |

Se leyeron CFBundleShortVersionString, CFBundleVersion y los ejecutables declarados. Ambos bundles pasaron `codesign --verify --strict`. La versión de Studio corresponde al campo del bundle. Studio forma parte del inventario inicial, mientras que el inspector de la app se centra en Player.

La revisión de las carpetas de aplicaciones del sistema y del usuario y una consulta de Spotlight por nombres de bootstrappers conocidos no devolvieron coincidencias. Otros nombres o ubicaciones sin indexar quedan fuera de esa observación.

FerruBlox usa NSWorkspace y Security.framework en el adaptador macOS. La interfaz Rust puede probarse sin Roblox. Para cada versión nueva del cliente conviene contrastar arquitectura y firma de nuevo desde Diagnóstico.
