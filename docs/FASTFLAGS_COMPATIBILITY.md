# FastFlags en Roblox Player para macOS

**Verificación del 8 de diciembre de 2026.** La compilación examinada fue Roblox Player 0.748.0.7481526 (7481526), ARM64, sobre macOS 27.0 (26A428). La comprobación de firma pasó. El gestor puede preparar borradores propios. La aplicación de FastFlags al cliente queda bloqueada porque carecemos de una ubicación externa confirmada para esta compilación.

## Rutas, firma y actualizaciones

| Ubicación | Observación en el Mac | Alcance |
|---|---|---|
| `Roblox.app/Contents/MacOS/ClientSettings/ClientAppSettings.json` | El directorio y el archivo estaban ausentes. El sello v2 incluye una regla de código anidado para `MacOS/`. | Ruta histórica usada por MacStrap. Añadir allí un JSON alteraría el contenido del bundle firmado. [MacStrap](https://github.com/CheeseCards/MacStrap) · [Reglas de firma de Apple](https://developer.apple.com/library/archive/technotes/tn2206/) |
| `Roblox.app/Contents/Resources/ClientSettings/ClientAppSettings.json` | Archivo ausente. `Resources/` figura en el sello. | Recurso interno del paquete. |
| `~/Library/Roblox/ClientSettings/ClientAppSettings.json` | El directorio existía y el archivo estaba ausente. Solo se consultó su existencia. | Candidata externa. La nota 737 anuncia persistencia para **Studio**. El equipo explicó que la migración de los clientes era independiente. [Release 737](https://create.roblox.com/docs/release-notes/release-notes-737) · [Respuesta de Roblox](https://devforum.roblox.com/t/4847844/2) |

Las notas públicas de las compilaciones 738–748 no mencionan una migración de Player al buscar referencias a `ClientAppSettings`, overrides, Fast Flags o la carpeta `ClientSettings`. La ubicación efectivamente consultada por este Player y la conservación de valores después de una actualización siguen sin verificarse. Un reemplazo del paquete puede descartar su contenido anterior. Una prueba de migración necesitaría mediciones del mismo archivo antes y después de una actualización real. [Release 748](https://create.roblox.com/docs/release-notes/release-notes-748)

**Evidencia física.** `codesign --verify --deep --strict --all-architectures` terminó con éxito. Firma Developer ID de Roblox Corporation, equipo `2CFABCH843`, bundle `com.roblox.RobloxPlayer`. El sello v2 declaró 13 reglas y 2913 archivos. SHA-256 del manifiesto `Contents/_CodeSignature/CodeResources`: `6ca6e0817444b52759cfc9801648d0ca3b10fd5ad7fdd8907fcc4445b0192e87`. Esta huella identifica el manifiesto de esta compilación.

## Permiso y evidencia por parámetro

La fuente para todas las filas es el [anuncio oficial de Roblox](https://devforum.roblox.com/t/allowlist-for-local-client-configuration-via-fast-flags/3966569/1). El post principal enumera 18 identificadores y su última edición registrada en el foro fue el 16 de octubre de 2025. Roblox puede modificar la lista. La publicación describe el filtro del cliente en general. Carece de una matriz de plataformas, valores predeterminados, rangos por build y requisitos de reinicio por parámetro.

En la tabla, **Escritura** significa escritura en configuración real del Player. **Reconocimiento**, **efecto** y **restauración** exigen pruebas independientes de una exportación o de recuperar un borrador en FerruBlox. En este Mac se conservaron todos los valores originales. Las columnas de pruebas pendientes se aplican también a ajustes de la lista que el editor visual todavía no incluye.

| Identificador | Declaración y límite en macOS | Escritura | Reconocimiento | Efecto | Restauración |
|---|---|---|---|---|---|
| `DFIntCSGLevelOfDetailSwitchingDistance` | Permitido globalmente. macOS sin verificar. | BLOCKED | NOT TESTED | NOT TESTED | NOT TESTED |
| `DFIntCSGLevelOfDetailSwitchingDistanceL12` | Permitido globalmente. macOS sin verificar. | BLOCKED | NOT TESTED | NOT TESTED | NOT TESTED |
| `DFIntCSGLevelOfDetailSwitchingDistanceL23` | Permitido globalmente. macOS sin verificar. | BLOCKED | NOT TESTED | NOT TESTED | NOT TESTED |
| `DFIntCSGLevelOfDetailSwitchingDistanceL34` | Permitido globalmente. macOS sin verificar. | BLOCKED | NOT TESTED | NOT TESTED | NOT TESTED |
| `FFlagHandleAltEnterFullscreenManually` | Permitido globalmente. macOS sin verificar. | BLOCKED | NOT TESTED | NOT TESTED | NOT TESTED |
| `DFFlagTextureQualityOverrideEnabled` | Permitido globalmente. macOS sin verificar. | BLOCKED | NOT TESTED | NOT TESTED | NOT TESTED |
| `DFIntTextureQualityOverride` | Permitido globalmente. macOS sin verificar. | BLOCKED | NOT TESTED | NOT TESTED | NOT TESTED |
| `FIntDebugForceMSAASamples` | Permitido globalmente. macOS sin verificar. | BLOCKED | NOT TESTED | NOT TESTED | NOT TESTED |
| `DFFlagDisableDPIScale` | Permitido globalmente. macOS sin verificar. | BLOCKED | NOT TESTED | NOT TESTED | NOT TESTED |
| `FFlagDebugGraphicsPreferD3D11` | Permitido globalmente. D3D11 es una API de Windows. | UNSUPPORTED | NOT TESTED | UNSUPPORTED | NOT TESTED |
| `FFlagDebugSkyGray` | Permitido globalmente. macOS sin verificar. | BLOCKED | NOT TESTED | NOT TESTED | NOT TESTED |
| `FFlagDebugPauseVoxelizer` | Permitido globalmente. macOS sin verificar. | BLOCKED | NOT TESTED | NOT TESTED | NOT TESTED |
| `DFIntDebugFRMQualityLevelOverride` | Permitido globalmente. macOS sin verificar. | BLOCKED | NOT TESTED | NOT TESTED | NOT TESTED |
| `FIntFRMMaxGrassDistance` | Permitido globalmente. macOS sin verificar. | BLOCKED | NOT TESTED | NOT TESTED | NOT TESTED |
| `FIntFRMMinGrassDistance` | Permitido globalmente. macOS sin verificar. | BLOCKED | NOT TESTED | NOT TESTED | NOT TESTED |
| `FFlagDebugGraphicsPreferVulkan` | Permitido globalmente. macOS sin verificar. | BLOCKED | NOT TESTED | NOT TESTED | NOT TESTED |
| `FFlagDebugGraphicsPreferOpenGL` | Permitido globalmente. macOS sin verificar. | BLOCKED | NOT TESTED | NOT TESTED | NOT TESTED |
| `FIntGrassMovementReducedMotionFactor` | Permitido globalmente. macOS sin verificar. | BLOCKED | NOT TESTED | NOT TESTED | NOT TESTED |
| `DFIntTaskSchedulerTargetFps` | Restringido por exclusión de la lista publicada. | UNSUPPORTED | NOT TESTED | NOT TESTED | NOT TESTED |

**PASS** corresponde aquí a la comprobación de integridad. **BLOCKED** indica que falta una vía de aplicación compatible. **UNSUPPORTED** identifica la restricción del cliente o la incompatibilidad de plataforma indicada. **NOT TESTED** indica una operación sin ejecutar. **FAIL** queda reservado para pruebas ejecutadas cuyo resultado contradiga la expectativa. La exclusión de una clave permite clasificar su ajuste local como restringido. Su retirada definitiva del motor necesitaría una fuente distinta. Ninguna de las claves examinadas cuenta con evidencia suficiente para declararla obsoleta.

Para habilitar «Aplicar», hará falta acreditar la ruta externa del Player concreto, revisar la lista vigente y pedir autorización para una prueba de un solo ajuste. Esa prueba deberá registrar el original, verificar el respaldo, comprobar la lectura y el efecto en una experiencia, restaurar el original y repetir la verificación de firma. Un cambio de build vuelve a abrir la cuestión de compatibilidad.
