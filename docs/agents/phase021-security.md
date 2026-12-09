# Seguridad · Phase 02.1

## Qué se verificó en el Mac

El 8 de diciembre de 2026 repetí la verificación estricta de Roblox.app, incluidos código anidado y todas las arquitecturas. Pasó en el Player instalado. El identificador era `com.roblox.RobloxPlayer`, la identidad Developer ID pertenecía a Roblox Corporation, el equipo era `2CFABCH843` y el sello v2 declaraba 2913 archivos. Esta comprobación de solo lectura describe la instalación en ese instante. La lectura del JSON, el reconocimiento de una clave y un efecto durante el juego requieren evidencia distinta.

## Firma, copia y actualización

| Situación | Qué se puede concluir |
| --- | --- |
| Copia íntegra de un bundle | Al conservar ejecutables, recursos sellados, código anidado y firma, una copia puede satisfacer el mismo requisito de editor desde otro directorio. La ruta no identifica por sí sola al firmante ni acredita el origen de la descarga. |
| Cambios a recursos sellados | La verificación puede detectar recursos añadidos, modificados o ausentes. Un lanzamiento exitoso no sustituye una comprobación explícita de integridad. |
| Firma local o de otro editor | Puede existir una firma internamente válida. La identidad de Roblox requiere además el identificador, el equipo y la cadena Developer ID esperados. FerruBlox exige esa identidad para lanzar el cliente. |
| Actualización de Player | La siguiente compilación puede tener hashes distintos y conservar una identidad de editor válida. Se debe validar de nuevo el paquete instalado. La persistencia del borrador propio y la compatibilidad de sus valores con el nuevo Player se comprueban por separado. |

Apple describe cómo se vinculan el código y los recursos a la firma, y cómo un requisito permite comprobar la identidad de versiones sucesivas. [Guía de firma de Apple](https://developer.apple.com/library/archive/documentation/Security/Conceptual/CodeSigningGuide/AboutCS/AboutCS.html) · [Apple TN3127](https://developer.apple.com/documentation/technotes/tn3127-inside-code-signing-requirements) · [Apple TN2206](https://developer.apple.com/library/archive/technotes/tn2206/)

## Contraste con implementaciones públicas

MacStrap verifica por separado el resultado de lectura del archivo y la integridad del bundle. Su módulo de firma es de solo lectura. Los autores reconocen que su escritura interna rompe el sello y que en su equipo el cliente pudo arrancar en ese estado. Su copia por versión protege determinados ajustes y fuentes. Restaurar esos elementos requiere repetir la verificación del paquete completo. Revisé las fuentes indicadas sin ejecutar el proyecto. [Firma de MacStrap](https://github.com/CheeseCards/MacStrap/blob/26bdf86d8b3e56884fd82d69cb5ce938915902fc/Sources/MacStrap/Services/BundleSignature.swift) · [Resultado de aplicación](https://github.com/CheeseCards/MacStrap/blob/26bdf86d8b3e56884fd82d69cb5ce938915902fc/Sources/MacStrap/Core/ApplyCommand.swift) · [Respaldo por versión](https://github.com/CheeseCards/MacStrap/blob/26bdf86d8b3e56884fd82d69cb5ce938915902fc/Sources/MacStrap/Services/PristineBackup.swift)

AppleBlox prepara ajustes dentro del flujo de lanzamiento y dispone de un componente independiente que compara versiones e instala una actualización. Esas operaciones explican por qué un cambio interno puede desaparecer al reemplazar el cliente. Por sí solas carecen de evidencia sobre la lectura de una ubicación externa por el Player de este Mac. [Flujo de lanzamiento](https://github.com/AppleBlox/appleblox/blob/980ea714ddb8908ed8b390411f89c01d1bca20f6/frontend/src/windows/main/ts/roblox/launch.ts#L406) · [Actualizador](https://github.com/AppleBlox/appleblox/blob/980ea714ddb8908ed8b390411f89c01d1bca20f6/scripts/build/sidecar/roblox_updater.sh#L218)

## Destinos de FerruBlox

Seguí las entradas de guardado, respaldo, restauración, exportación y lanzamiento. El motor limita sus escrituras automáticas al almacén privado de borradores, bajo Application Support. La exportación es una segunda vía explícita que crea un archivo JSON nuevo en un destino elegido por el usuario. Excluye bundles, el almacén propio y carpetas reservadas de Roblox y protege los archivos preexistentes. El preflight consulta el borrador. El código revisado carece de una operación de escritura al cliente o de sustitución de su firma. Se repitieron las once pruebas del motor con fixtures, incluidas revisión obsoleta, recuperación y rutas protegidas. [Motor de archivos](../../crates/ferrublox-config/src/store.rs) · [Exportación](../../apps/macos/Sources/FerruPlatform/ConfigurationFiles.swift) · [Validación del editor](../../apps/macos/Sources/FerruPlatform/RobloxInspector.swift)
