# Mecanismos de configuración de Player en macOS · 02.1

**Resultado del 8 de diciembre de 2026: BLOCKED.** La instalación oficial pasó la comprobación de integridad. Para Player en este Mac falta acreditar que lea un archivo de overrides externo al paquete. La presencia de un directorio de Roblox y la lista oficial de flags, por separado o en conjunto, son insuficientes para autorizar una escritura.

## Instalación inspeccionada

| Dato | Observación |
|---|---|
| Sistema | macOS 27.0 (26A428), arm64 |
| Aplicación | Roblox Player 0.748.0.7481526, build 7481526, ejecutable arm64 |
| Identidad | `com.roblox.RobloxPlayer`, Developer ID Application de Roblox Corporation, equipo `2CFABCH843` |
| Verificación | `codesign --verify --deep --strict --all-architectures` verificó el contenido y el requisito designado |
| Recursos | Sello v2 con 13 reglas y 2913 archivos. El manifiesto incluye la regla de código anidado para `MacOS/` |
| SHA-256 de `Contents/_CodeSignature/CodeResources` | `6ca6e0817444b52759cfc9801648d0ca3b10fd5ad7fdd8907fcc4445b0192e87` |

La consulta anónima al servicio de versiones devolvió **0.750.0.7502041** para MacPlayer. La versión instalada durante la inspección fue **0.748.0.7481526**. Los resultados de este informe corresponden a esa última versión instalada. El servicio de versiones identifica compilaciones y carece de información sobre qué directorio consulta cada una. [API documentada](https://create.roblox.com/docs/cloud/reference/domains/clientsettings) · [Respuesta pública de MacPlayer](https://clientsettingscdn.roblox.com/v2/client-version/MacPlayer)

## Destinos propuestos

Se comprobó por `lstat` la existencia del directorio de configuración y del archivo exacto `ClientAppSettings.json` en cada ubicación. Esta operación consulta metadatos sin abrir los archivos de configuración.

| Ubicación de referencia | Directorio de configuración | JSON | Aplicabilidad en el Player instalado |
|---|---|---|---|
| `Roblox.app/Contents/MacOS` | Ausente | Ausente | Ruta histórica de AppleBlox y MacStrap. Crear el archivo cambiaría el contenido del paquete oficial firmado y colocaría datos en una ubicación de código anidado. Descartada. |
| `Roblox.app/Contents/Resources` | Ausente | Ausente | Directorio de recursos sellados. Descartado para escrituras de configuración. |
| `~/Library/Roblox` | Directorio | Ausente | Destino externo candidato. La comprobación del directorio acredita su existencia. Se desconoce si Player busca aquí el JSON en el arranque. |
| `~/Library/Application Support/Roblox` | Ausente | Ausente | Destino externo sin contrato identificado en las fuentes revisadas. Ausencia del archivo y ausencia de acceso por el cliente son hechos distintos. |
| `~/Library/Preferences/com.roblox.Roblox` | Padre ausente | Ausente | La documentación de AppleBlox sitúa el JSON directamente en este directorio. Su código de escritura inspeccionado elige la ubicación interna. [Ubicaciones documentadas](https://github.com/AppleBlox/docs/blob/e8672f8fd6f798a95b753ecf95b305dcf4585862/reference/file-locations.md) |

Apple documenta el alcance del sello moderno y la finalidad de las ubicaciones de código anidado. Poder crear un archivo según los permisos POSIX no demuestra que el cambio conserve la integridad del paquete. [Apple TN2206](https://developer.apple.com/library/archive/technotes/tn2206/) · [Apple TN3126](https://developer.apple.com/documentation/technotes/tn3126-inside-code-signing-hashes) · [AppleBlox, destino implementado](https://github.com/AppleBlox/appleblox/blob/980ea714ddb8908ed8b390411f89c01d1bca20f6/frontend/src/windows/main/ts/roblox/fflags.ts#L215)

## Control de firma en un bundle de prueba

Para comprobar el comportamiento del verificador, construí una app temporal mínima y la firmé localmente. La verificación estricta pasó. Añadí un JSON vacío en un directorio `ClientSettings` junto al ejecutable de esa app de prueba y la verificación devolvió `a sealed resource is missing or invalid`. Al retirar el recurso de prueba, la verificación volvió a pasar. El ensayo demuestra la reacción del sello de macOS en un fixture propio. La verificación por separado de Roblox acredita la integridad del Player instalado.

## Alcance de la documentación de Roblox

La nota 737 anuncia la persistencia de overrides en el directorio de datos de **Studio**. En septiembre de 2026 el equipo describió la migración del resto de los productos como objetivo posterior. En el mismo hilo se discute la coexistencia de Studio y Client en una carpeta compartida, dentro de una consulta sobre Windows. No se identifica el directorio del Player para Apple Silicon ni las versiones que lo leerían. [Nota 737](https://create.roblox.com/docs/release-notes/release-notes-737) · [Discusión del equipo](https://devforum.roblox.com/t/studio-changed-its-fast-flag-look-up-to-legacy/4847844)

La revisión alcanzó las entradas oficiales 737–749 del Creator Hub. Se comprobaron los textos de cambios buscando el nombre del JSON, los términos de overrides, las variantes de Fast Flags, `ClientSettings` y `AppData`. El único resultado fue la nota de Studio en 737. Al consultar el enlace siguiendo el mismo patrón, la página de notas 750 devolvió HTTP 404. Estas observaciones acotan la búsqueda documental y dejan abierta la posibilidad de comportamiento sin documentar. [Nota 748](https://create.roblox.com/docs/release-notes/release-notes-748) · [Nota 749](https://create.roblox.com/docs/release-notes/release-notes-749)

La lista de excepciones publicada por Roblox contiene 18 identificadores y puede cambiar. Describe el filtro de valores locales del cliente. La elegibilidad de una clave no implica que cualquier archivo con ese nombre se lea, ni documenta su efecto en Metal. [Lista oficial del cliente](https://devforum.roblox.com/t/allowlist-for-local-client-configuration-via-fast-flags/3966569/1)

## Criterio para reabrir las pruebas

Una fuente atribuible a Roblox que identifique el archivo externo y la versión de **Mac Player**, o una observación pasiva y atribuible a ese ejecutable que muestre que efectivamente abre ese archivo para overrides, cambiaría el nivel de evidencia sobre el destino. Seguiría pendiente la autorización del usuario antes de cualquier escritura. Con autorización, el ensayo de una clave permitida tendría que preservar la ausencia o los bytes originales, verificar el reconocimiento, observar el efecto frente al control y comprobar la restauración e integridad. En esta investigación los resultados de aplicación, reconocimiento, efecto y restauración del cliente permanecen pendientes. [Matriz de parámetros](FASTFLAGS_COMPATIBILITY.md)
