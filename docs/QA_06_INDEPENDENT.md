# QA independiente · FerruBlox 0.6.0 Alpha

## Entorno y límites de la verificación

La revisión de QA conserva el control de partida `d8d611a` y separa las comprobaciones del candidato y de los paquetes. El Mac de prueba tiene Apple Silicon, macOS 27.0, Xcode 27.2, Swift 6.4.2 y Rust 1.100.0. El QA independiente usó copias de fuente y almacenes de prueba, y verificó el cliente oficial en solo lectura. No abrió Roblox Player ni juegos ni envió actividad a Discord Desktop.

| Compatibilidad | Evidencia |
| --- | --- |
| Declarada | ARM64 de Apple Silicon, mínimo macOS 13.0 en `Info.plist`, SwiftPM y el objetivo de compilación de Rust. |
| Comprobada mediante compilación | `lipo` y `vtool` verifican arquitectura y `minos 13.0` en el Mach-O. `otool -L` identifica dependencias dinámicas del sistema. Rust se enlaza estáticamente. |
| Comprobada en una máquina física | macOS 27.0 en el Mac de pruebas. Las comprobaciones de API y de compilación de Mac con `minos 13.0` no equivalen a una prueba de ejecución en un equipo con macOS 13. |
| Windows e Intel | Fuera del alcance actual. El plan de Windows reutiliza motor y contratos. [Portabilidad](PORTING_WINDOWS.md) |

## Pruebas del control y de la candidata

El control 0.5.0 ejecutó en una copia limpia `./scripts/test` con 48 pruebas Rust y 45 XCTest. Pasaron formato, Clippy con warnings como error y la auditoría de dependencias. El inventario bloqueado conserva 21 crates revisados. SwiftPM carece de dependencias externas. OSV devolvió cero avisos para las 21 versiones exactas en la consulta de esta fase. Esa consulta refleja la fuente y el momento de verificación. [Inventario](DEPENDENCIES.json) · [Base de datos de OSV](https://osv.dev/)

La copia aislada de la candidata 0.6.0 ejecutó el mismo flujo. Pasaron 49 pruebas Rust y 50 XCTest. Se verificaron el nuevo ciclo de prueba del producto, los límites de profundidad del JSON, el confinamiento por descriptor, el archivo de Rendimiento y la validación de caché de metadatos.

Un XCTest independiente completó 100 ciclos seriales por versión, en 22.24 s para 0.5.0 y 19.20 s para 0.6.0. Cada ciclo usó un PNG de prueba, los puentes Swift–Rust y almacenes aislados. Probó importación y miniatura, crear, activar, respaldar, restaurar, exportar, reimportar y borrar perfiles, y alternó los cinco estilos con apariencia clara y oscura. También ejercitó el borrador FastFlags, la comparación y exportación de muestras de rendimiento, y la persistencia de favoritos, colecciones y actividad. Los perfiles exportados fueron autocontenidos y se guardaron en archivos nuevos. El ensayo comprueba repetición funcional en un proceso de XCTest. Una sola tanda por versión no permite atribuir una diferencia de rendimiento. Las mediciones prolongadas de la aplicación y la navegación real corresponden a comprobaciones separadas.

## Privacidad, integridad y procedencia

- Se verificaron las referencias locales del control y sus 42 commits alcanzables. Todos usan la identidad pública poshoDEV y la dirección intermediaria de GitHub para autor y committer. Gitleaks 8.30.1, con el informe redactado, devolvió cero coincidencias. El control complementario aplicó los patrones de Privacy Guard a 394 blobs, commits y tags alcanzables y devolvió cero coincidencias. El historial revisado excluye archivos de distribución, evidencia privada, árboles de compilación y preferencias de máquina.
- La comprobación de privacidad revisó el código, los documentos, recursos y metadatos rastreados. El único bloque EXIF del PNG de propuestas contiene el espacio de color y las dimensiones. Las capturas de etapas anteriores, registros, directorios de prueba y memorias del proceso se mantuvieron en el área local ignorada por Git.
- Los recursos de Pliegue y las propuestas están en el historial propio del proyecto. Se cotejaron el inventario de licencias y los avisos incluidos. Los bootstrappers y marcas externas documentados son referencias. La adopción de una licencia para el código original sigue bajo decisión del titular. [Avisos](../THIRD_PARTY_NOTICES.md) · [Procedencia](THIRD_PARTY.md)
- Roblox Player 0.748.0.7481526 está instalado como ARM64 con firma Developer ID de Roblox Corporation. Pasó `codesign --verify --deep --strict --all-architectures`. Los SHA-256 del ejecutable y de Info.plist coincidieron con el control de Phase 04. Se leyeron los archivos existentes sin modificarlos.
- La revisión de las rutas de diagnóstico, lanzamiento, ajustes e integración observó uso de APIs del sistema para identidad, despacho y contadores, y almacenamiento propio para borradores y recursos. La búsqueda estática de llamadas de inyección, ptrace, escritura en memoria del proceso y cambios de privilegios no halló mecanismos de ese tipo en el código de la app. [Arquitectura](ARCHITECTURE.md) · [Control previo](QA_05.md)

## Distribución

La candidata 0.6.0 pasó `./scripts/verify-package` desde la copia aislada. Los controles independientes adicionales verificaron SHA-256, estructura de ambos contenedores, firma estricta, binario ARM64, mínimo de macOS, bundle ID, versión, icono Pliegue y avisos. El ZIP se extrae en un directorio de QA. El DMG se monta en modo solo lectura con ejecución desactivada. Los bundles se comparan con el resultado de compilación y se verifica que las dependencias dinámicas se resuelven a bibliotecas del sistema. Se copia el bundle a una carpeta `Applications` temporal, se valida la copia y se mueve a otra carpeta de QA para representar la desinstalación con almacenamiento separado. Este ensayo verifica las operaciones de archivos y evita iniciar apps durante la auditoría.

Privacy Guard verifica el ZIP y el manifiesto. El DMG se revisa mediante la suma de comprobación, su contenido montado y la comparación con el bundle equivalente del ZIP. El perfil de publicación de DMG instalado se limita a DiskScope. Para FerruBlox, la revisión de contenido y la aprobación de ZIP y manifiesto se registran como controles diferentes. Se conservó la configuración de protección del sistema.

La evaluación local con `syspolicy_check distribution` rechazó tanto el control como la candidata ad hoc y señaló la ausencia de firma de distribución y del ticket de notarización. Una firma ad hoc válida comprueba integridad y permite pruebas locales. Para distribución pública con Gatekeeper se requiere Developer ID autorizado, runtime reforzado y notarización, seguidos de una prueba de instalación desde una copia descargada en una máquina limpia. La firma y la prueba de instalación en la versión mínima declarada son pendientes de publicación. [Notarización de Apple](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution) · [Prueba de Gatekeeper](https://developer.apple.com/library/archive/technotes/tn2206/_index.html#//apple_ref/doc/uid/DTS40007919-CH1-TNTAG12)

## Recorridos pendientes

La revisión independiente no tiene evidencia nueva de las ventanas de General, Biblioteca, Rendimiento, FastFlags, Personalización, Apariencia, Integraciones, Diagnóstico, Acerca de ni del lanzador en ambos modos. La herramienta del escritorio siguió informando bloqueo tras la intervención del usuario. Quedan pendientes el ciclo interactivo completo, las capturas reales, la verificación visual de los cinco temas y el recorrido de VoiceOver. Las observaciones históricas y simulaciones tienen sus estados propios en la [matriz de funcionalidades](FEATURE_MATRIX_06.md).

Discord real requiere el Application ID propio y autorización para publicar un estado genérico con el Player ya activo y verificado. La suite cubre IPC con fixtures. La experiencia activa, sus campos de Discord, las modificaciones dentro del Player y las métricas gráficas no se acreditan con esas pruebas.
