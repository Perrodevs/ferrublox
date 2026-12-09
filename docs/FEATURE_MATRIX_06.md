# Matriz de funcionalidades · FerruBlox 0.6.0 Alpha

| Estado | Evidencia que acredita |
| --- | --- |
| Verificada físicamente | Observación en una Mac y con el componente real pertinente, como el Player, el escritorio o un servicio HTTP público. La versión y el alcance figuran en cada fila. |
| Verificada mediante pruebas automatizadas | Comprobaciones del motor, los puentes o los archivos con resultados reproducibles. |
| Verificada mediante simulación | Fixture, transporte de prueba o estado de vista simulado. |
| Experimental | Capacidad identificada como tal, sin evidencia suficiente para prometer su funcionamiento general. |
| Bloqueada | El flujo se impide explícitamente o falta un mecanismo compatible. |
| Pendiente | La capacidad está implementada o es un objetivo de QA, y queda una comprobación necesaria. |

## General, lanzamiento y diagnóstico

| Función | Estado | Alcance |
| --- | --- | --- |
| Identificar bundle, editor, arquitectura y versión del Player instalado | Verificada físicamente y mediante pruebas automatizadas | Firma y huellas del cliente oficial comprobadas en solo lectura para 0.6.0. La suite ensaya metadatos dañados, ejecutable ausente y deduplicación. [QA independiente](QA_06_INDEPENDENT.md) |
| Distinguir sesión regular, auxiliar y proceso sin verificar | Verificada físicamente en Phase 01 y mediante simulación | La prueba antigua observó el proceso auxiliar sin ventanas. Los fixtures prueban sustitución, reutilización y rechazo de procesos no verificados. [QA de Phase 01](QA-01.md) |
| Validar Place ID o enlace de experiencia | Verificada mediante pruebas automatizadas | El número debe ser positivo y caber en 63 bits. Solo se admite la ruta de experiencia de los dominios oficiales especificados. Se eliminan parámetros y fragmento al generar la URL canónica. [Pruebas del parser](../crates/ferrublox-library/tests/library.rs) |
| Abrir y reutilizar el Player, despachar solicitud de experiencia | Verificada físicamente en Phase 01, pendiente de repetición en 0.6.0 | La versión temprana abrió el cliente y entregó Crossroads. La candidata 0.6.0 usa fixtures de despacho por falta de autorización para ejecutar Roblox. Un despacho exitoso acredita la entrega, y una sesión regular acredita el proceso. [QA de Phase 01](QA-01.md) · [Pruebas del lanzador](../apps/macos/Tests/FerruPlatformTests/RobloxLauncherTests.swift) |
| Ventana de lanzamiento, error, éxito y cancelación previa al despacho | Verificada mediante simulación; recorrido visual 0.6.0 pendiente | El progreso es indeterminado cuando se desconoce la duración. La cancelación se aplica antes de entregar la solicitud a Launch Services. La vista previa carece de despacho. [Pruebas del lanzador](../apps/macos/Tests/FerruPlatformTests/RobloxLauncherTests.swift) · [Pruebas de temas](../apps/macos/Tests/FerruBloxTests/BootstrapperThemeTests.swift) |
| Diagnóstico copiable sin información privada y prueba HTTPS | Verificada físicamente en Phase 01 y 03.1; recorrido 0.6.0 pendiente | Se observó diagnóstico sin PID, Place ID, URLs ni rutas, y una solicitud HEAD real al servicio de versiones. DNS puede estar ausente. Los resultados corresponden al endpoint, sin inferir el estado de una experiencia. [QA 01](QA-01.md) · [QA 0.3.1](QA-031.md) |

## Biblioteca

| Función | Estado | Alcance |
| --- | --- | --- |
| Favoritos, colecciones y persistencia | Verificada mediante pruebas automatizadas | Altas, borrados, deduplicación, límites, protección de archivos y descarte de enlaces. [Pruebas de Biblioteca](../crates/ferrublox-library/tests/library.rs) |
| Búsqueda, orden, abrir ficha oficial y controles de favoritos | Pendiente | Existe el flujo de escritorio. La consulta de metadatos y la URL del juego se prueban por separado. El enlace abre el sitio oficial a petición del usuario. [Biblioteca](INTEGRATIONS.md) |
| Metadatos de universo y portada pública | Verificada físicamente en Phase 05 y Phase 06; experimental respecto a disponibilidad futura de la API | La consulta 0.6.0 obtuvo ficha y portada para el Place ID público 1818. El nombre, creador e imagen describen el universo de la ficha. No prueban la experiencia activa. [QA 0.6.0](QA_06.md) · [Investigación de endpoints](INTEGRATIONS_RESEARCH.md) |
| Caché de fichas, portada diferida, modo offline y límites HTTP | Verificada mediante simulación | Transporte de prueba con respuestas y caídas controladas, caducidad, suspensión tras 429, límites de CDN y liberación de portadas. El trabajo sin red conserva las funciones locales. [Pruebas de integración](../apps/macos/Tests/FerruPlatformTests/ExperienceIntegrationTests.swift) |
| Historial de solicitudes, consentimiento, borrado y enlace con Rendimiento | Verificada mediante pruebas automatizadas y simulación | El historial comienza apagado. Asocia una grabación si coincide la instancia verificada del Player. Conserva solicitud, resultado y versión disponible; PID y hora de inicio son transitorios. Falta la comprobación conjunta con un despacho real en 0.6.0. [Contrato](INTEGRATIONS.md) · [Pruebas de Biblioteca](../crates/ferrublox-library/tests/library.rs) |
| Identificar una experiencia activa | Bloqueada | Falta una señal legítima que confirme a qué experiencia se conectó el proceso. Un Place ID solicitado o una ficha pública carecen de esa evidencia. [Investigación](INTEGRATIONS_RESEARCH.md) |

## Rendimiento

| Función | Estado | Alcance |
| --- | --- | --- |
| CPU, RSS, estado térmico y presión de memoria | Verificada físicamente en Phase 03 y mediante simulación | CPU por núcleo y RSS de ambos procesos se observaron con Player real en la fase anterior. Los fixtures prueban ausencia de datos y sustitución de PID. La revisión 0.6.0 mide solo FerruBlox, sin juego. [QA de Phase 03](QA-03.md) · [Proveedor](../apps/macos/Tests/FerruPlatformTests/PerformanceProviderTests.swift) |
| Grabar, guardar, cargar, renombrar, eliminar y exportar CSV/JSON | Verificada físicamente en Phase 03 y mediante pruebas automatizadas | Grabación anterior con proceso oficial y exportaciones a archivos de prueba. Regresión en el ciclo de muestreo, controles de archivo y exportación con muestras sintéticas. [QA de Phase 03](QA-03.md) · [Pruebas del archivo](../apps/macos/Tests/FerruPlatformTests/PerformanceEngineTests.swift) |
| Comparar sesiones, deltas y gráficas | Verificada físicamente en Phase 03.1 con datos simulados y mediante pruebas automatizadas | Se comprobaron la interfaz y los deltas contra fixtures. La comparación es descriptiva. Falta comparar dos partidas equivalentes. [QA 0.3.1](QA-031.md) |
| FPS, frametime y memoria privada del Player | Bloqueada | Estos datos se presentan como no disponibles. El RSS no equivale a memoria privada, y el reloj de muestreo no mide fotogramas. [Contrato de métricas](PERFORMANCE_LAB.md) |

## FastFlags, Personalización y Apariencia

| Función | Estado | Alcance |
| --- | --- | --- |
| Catálogo, editor, borrador JSON, importación, exportación y restauración | Verificada físicamente en Phase 03.1 con borradores locales y mediante pruebas automatizadas | Cambios y respaldos del almacén de FerruBlox. Las pruebas incluyen errores, conflictos, valores desconocidos y destinos protegidos. [QA 0.3.1](QA-031.md) · [Pruebas de configuración](../apps/macos/Tests/FerruPlatformTests/ConfigurationEngineTests.swift) |
| Aplicar FastFlags directamente, reconocimiento y efecto dentro del Player | Bloqueada | La interfaz advierte que solo administra el borrador local. Falta una vía autorizada y evidencia de reconocimiento o efecto. [Matriz específica](FASTFLAGS_COMPATIBILITY.md) |
| Crear, activar, duplicar, renombrar, restaurar, restablecer y borrar perfiles | Verificada mediante pruebas automatizadas; recorrido 0.6.0 pendiente | Se verifican integridad, recuperación, permisos y límites. Activar cambia la apariencia de FerruBlox, y preparar un borrador desde un perfil requiere confirmación independiente. [QA 0.4.0](QA-04.md) · [Pruebas de personalización](../crates/ferrublox-customization/tests/engine.rs) |
| Importar y exportar perfiles portátiles | Verificada mediante pruebas automatizadas | Documento JSON autocontenido que incluye borrador y recursos seleccionados. La operación de archivo usa almacén y destinos de prueba. Falta repetir los selectores y recuperar un perfil desde la interfaz de 0.6.0. [Contrato](CUSTOMIZATION.md) |
| Validar y previsualizar PNG, cursores y WAV | Verificada mediante pruebas automatizadas y simulación | Formato, tamaño e integridad de los recursos locales. Las pruebas de decodificación y los renders usan fixtures. Reproducción audible y recorrido de biblioteca 0.6.0 pendientes. [QA 0.4.0](QA-04.md) |
| Cursores, sonidos y recursos visuales dentro de Roblox | Bloqueada | Los recursos se administran en FerruBlox. Falta un mecanismo compatible y autorizado para aplicarlos en el cliente firmado. [Investigación](CUSTOMIZATION_RESEARCH.md) |
| Temas automático, claro y oscuro, idioma, navegación y Acerca de | Verificada físicamente en Phase 03.1 para el alcance de esa fase; recorrido 0.6.0 pendiente | Se observaron ambos modos en seis secciones y persistencia del claro. Las revisiones posteriores añaden paneles y ajustes. Los atajos y el árbol de accesibilidad anterior no sustituyen un recorrido actual con VoiceOver. [QA 0.3.1](QA-031.md) |
| Acentos, densidad, reducción de movimiento y cinco temas del launcher | Verificada mediante pruebas automatizadas y simulación | Persistencia de valores y vistas simuladas de Fluent, Classic, Midnight, Minimal y Retro en ambos modos. Capturas reales de los cinco temas en la candidata pendientes. [QA 0.4.0](QA-04.md) |

## Integraciones y distribución

| Función | Estado | Alcance |
| --- | --- | --- |
| Discord genérico, privacidad, retirada y reconexión | Verificada mediante simulación; servicio real pendiente | Las pruebas emulan el protocolo IPC, fallos, acuses y limpieza. La prueba real requiere Application ID propio y autorización explícita. La opción comienza deshabilitada. [Integración Discord](DISCORD_05.md) |
| Discord con nombre, enlace, imagen y experiencia activa | Bloqueada | Los campos dependen de una experiencia comprobada. El texto genérico está condicionado a un proceso oficial verificado. [Integración Discord](DISCORD_05.md) |
| Barra de menús, accesos y cierre de la última ventana | Pendiente | El proceso se midió con la preferencia activa y un perfil aislado en 0.5.0 y 0.6.0. Falta el recorrido visual de abrir, cerrar, volver a mostrar y salir con el menú real de 0.6.0. [Rendimiento de Phase 06](PERFORMANCE_06.md) |
| Permisos y avisos de macOS | Verificada mediante simulación; entrega nativa pendiente | Los fixtures comprueban permiso, consentimiento local, deduplicación y fallos. Un aviso real depende de los ajustes del sistema. [Pruebas de integración](../apps/macos/Tests/FerruPlatformTests/ExperienceIntegrationTests.swift) |
| Paquetes ARM64, icono, firma ad hoc, SHA-256 y avisos de licencias | Verificada físicamente y mediante pruebas automatizadas | Inspección del bundle y de ambos contenedores. Gatekeeper y notarización son comprobaciones separadas. [QA independiente](QA_06_INDEPENDENT.md) |
| Notarización, Developer ID y primera instalación pública | Pendiente | Los paquetes Alpha usan firma ad hoc. Falta un artefacto firmado por un Developer ID autorizado y notarizado para calificar el flujo normal de distribución pública. [QA independiente](QA_06_INDEPENDENT.md) |
| Windows, instalación del cliente Roblox y actualización de FerruBlox | Bloqueada | El port a Windows es futuro. El alcance actual abre un cliente oficial ya instalado y prepara paquetes de actualización manual. [Portabilidad](PORTING_WINDOWS.md) |
