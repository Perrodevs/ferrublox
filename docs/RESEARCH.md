# Investigación de Phase 00

Consulta del 8 de diciembre de 2026. Se contrastaron las páginas de los proyectos con la API de GitHub y se inspeccionaron los árboles y archivos de revisiones concretas. Las fechas de la tabla corresponden al commit de la rama principal en UTC. Los proyectos de terceros se revisaron de forma estática. La validación física corresponde a FerruBlox.

| Proyecto solicitado | Estado observado | Revisión |
| --- | --- | --- |
| AppleBlox | Repositorio público de la organización AppleBlox, abierto. Launcher para Mac basado en Neutralino y Svelte. | [8 de abril de 2026](https://github.com/AppleBlox/appleblox/blob/980ea714ddb8908ed8b390411f89c01d1bca20f6/README.md) |
| Bloxstrap | GitHub redirige la URL histórica a Corestrap. Ambas solicitudes devuelven el ID de repositorio 520583586 y el mismo HEAD. Para distinguir las etapas se examinó también Bloxstrap v2.10.0, dirigido a Windows. | [Versión histórica](https://github.com/selvoxel/corestrap/blob/1a63b597c853a83846a8c4d63184dcb888331a76/README.md) · [URL solicitada](https://github.com/bloxstraplabs/bloxstrap) |
| Corestrap | El mantenedor fecha el cambio de nombre el 28 de noviembre de 2026 y declara modo de mantenimiento. GitHub mantiene el repositorio abierto. | [5 de diciembre de 2026](https://github.com/selvoxel/corestrap/blob/9b92a0193f536c41f03a43613c31fbe56012b186/README.md) |
| Fishstrap | Repositorio público abierto de la organización Fishstrap. El proyecto se identifica como fork de Corestrap y añade funciones para Windows. | [25 de noviembre de 2026](https://github.com/fishstrap/fishstrap/blob/a14279a010751983456f2cf764a6d4c8c70445f1/README.md) |
| MacStrap | Repositorio público abierto de CheeseCards con un launcher Swift para macOS. La revisión consultada carece de archivo de licencia y el README no declara una licencia. | [7 de septiembre de 2026](https://github.com/CheeseCards/MacStrap/blob/26bdf86d8b3e56884fd82d69cb5ce938915902fc/README.md) |
| Vinegar | Referencia adicional para delimitar compatibilidad. El proyecto de VinegarHQ ejecuta Studio sobre Linux mediante Wine y su backend depende de ese entorno. | [1 de diciembre de 2026](https://github.com/vinegarhq/vinegar/blob/a8b04c2f541d09b6c983a931e0b9be31f71f7269/README.md) |

## Decisiones para macOS

AppleBlox busca candidatos con Spotlight y ubicaciones convencionales. Su función de versión extrae tres caracteres de un número de compilación XML. Una versión visible completa y un número de compilación son dos datos distintos. FerruBlox debe consultar los metadatos del bundle mediante Foundation y preservar ambos cuando estén disponibles. Los tests deben incluir una compilación con más de tres dígitos y una instalación ausente. [Búsqueda](https://github.com/AppleBlox/appleblox/blob/980ea714ddb8908ed8b390411f89c01d1bca20f6/frontend/src/windows/main/ts/roblox/path.ts) · [Versión](https://github.com/AppleBlox/appleblox/blob/980ea714ddb8908ed8b390411f89c01d1bca20f6/frontend/src/windows/main/ts/roblox/version.ts)

MacStrap distingue Player y Studio por bundle y usa AppKit para observar procesos. Apple proporciona NSWorkspace para descubrir aplicaciones y la API de firma estática para evaluar código en disco. Nombre, ruta y bundle ID sirven para encontrar candidatos. La confianza en el editor requiere verificar también la firma contra un requisito de identidad. [Implementación comparada](https://github.com/CheeseCards/MacStrap/blob/26bdf86d8b3e56884fd82d69cb5ce938915902fc/Sources/MacStrap/Services/RobloxEnvironment.swift) · [AppKit](https://developer.apple.com/documentation/appkit/nsworkspace) · [Security](https://developer.apple.com/documentation/security/secstaticcodecheckvalidity(_:_:_:))

Roblox documenta por separado la instalación de Player y Studio y el flujo de abrir un enlace desde el navegador. Eso orienta la separación de productos en el diagnóstico. La Phase 00 puede ejercitarse sin iniciar juegos, descargar clientes ni registrar manejadores de URL. [Soporte oficial de Roblox](https://en.help.roblox.com/hc/en-us/articles/204473560-How-to-Install-and-Play-Roblox)

Los proyectos Windows separan la consulta de versión remota del proceso de instalación. Sus rutas, formatos de despliegue y los binarios Windows impiden validar el cliente de Mac mediante esos procedimientos. El catálogo de candidatos conserva las referencias para una futura revisión. [Despliegue](https://github.com/selvoxel/corestrap/blob/9b92a0193f536c41f03a43613c31fbe56012b186/Bloxstrap/RobloxInterfaces/Deployment.cs) · [Inventario](UPSTREAM_MAP.md)

Ninguna medición publicada por otra herramienta se transfiere a FerruBlox. La revisión del código tampoco certifica que una flag, modificación o integración concreta funcione en una versión actual de Roblox.
