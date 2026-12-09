# Arquitectura de FerruBlox

La aplicación SwiftUI consume una instantánea del cliente. El adaptador macOS usa servicios del sistema para obtenerla y entrega la cabecera del ejecutable al motor Rust para clasificar sus arquitecturas. Todo el trabajo de inspección de disco y firma ocurre fuera del hilo de la interfaz.

```mermaid
flowchart LR
  UI["SwiftUI"] --> Inspector["FerruPlatform"]
  UI --> Prefs["UserDefaults de FerruBlox"]
  Inspector --> Mac["NSWorkspace · Foundation · Security"]
  Inspector --> ABI["CFerruBlox · ABI C"]
  ABI --> Core["ferrublox-core · Rust portable"]
```

## Contratos comunes

Estas operaciones describen el comportamiento que debe conservar cada plataforma. Los nombres de los tipos nativos y el almacén de preferencias pueden variar. No hace falta transportar JSON ni mantener una segunda copia de la información en Rust.

| Área y operación lógica | Entrada | Resultado y semántica |
| --- | --- | --- |
| Detección · inspect | Cliente Player en el equipo local | Instantánea con cero o más instalaciones deduplicadas y estado del proceso observado en la consulta. Studio es un producto distinto. |
| Diagnóstico · refresh | Petición del usuario o primera apertura | Actualiza la instantánea, hora y versión del motor al terminar. Conserva versión de la app y compilación como cadenas independientes. Expone arquitecturas y estado de firma por instalación. |
| Configuración · read / set | `appearance.theme` o `appearance.language` | Tema `system/light/dark`, idioma `system/es/en`. La ausencia usa la preferencia del sistema. Los controles guardan cada elección en el dominio propio y la aplican a ambas ventanas. |
| Lanzamiento · launch | Cliente principal o Place ID decimal | Detecta y valida la aplicación, solicita a Launch Services la apertura en el bundle explícito y confirma un proceso interactivo del editor y ubicación esperados. Devuelve PID local, versión, reutilización y duración en segundos. |

Una instalación expone un identificador local de ubicación, nombre, versión, compilación, familias de CPU y estado de firma. La interfaz muestra únicamente el nombre final de la ubicación. Una firma puede ser oficial, válida con editor sin verificar, ausente, inválida o no verificable. Una arquitectura desconocida se representa mediante una lista vacía. Los metadatos ausentes aparecen como un guion. La ausencia de instalaciones es un resultado válido. La sesión activa requiere un Player regular con firma dinámica e identidad verificadas. Los auxiliares que Roblox precarga pueden seguir activos tras cerrar su ventana.

## Implementación de referencia

- `apps/macos/Sources/FerruBlox` contiene la navegación, los controles bilingües, la ventana compacta y el estado de presentación. `AppState` evita solapar dos inspecciones.
- `apps/macos/Sources/FerruPlatform` resuelve candidatos por Launch Services, carpetas de aplicaciones y bundles de procesos activos. Lee metadatos de forma acotada y verifica las firmas con Security.framework.
- `crates/ferrublox-core` interpreta cabeceras Mach-O en memoria. Este formato es específico de las plataformas Apple. El algoritmo y las pruebas se ejecutan sin APIs del sistema operativo.
- `crates/ferrublox-ffi` contiene la biblioteca estática, el encabezado C y el module map. El workspace contiene únicamente esos dos crates.

## ABI y propiedad de memoria

[El encabezado C](../crates/ferrublox-ffi/include/ferrublox.h) es la referencia de los tres símbolos exportados.

- `ferrublox_version()` devuelve una cadena UTF-8 estática terminada en NUL, válida durante la vida de la biblioteca. Swift copia su contenido. El llamador debe conservar intacta la memoria y dejar su propiedad a Rust.
- `ferrublox_architectures(bytes, len)` toma prestado un búfer inicializado e inmutable. El llamador garantiza hasta `min(len, 65536)` bytes legibles mientras dura la llamada. El resultado es una máscara, con arm64 = 1, x86_64 = 2 y otra familia = 4. Un puntero nulo, longitud cero, formato desconocido o tabla truncada devuelven 0. Se pueden combinar bits. El lector clasifica lo declarado en la cabecera. Security.framework verifica el contenido firmado.
- `ferrublox_place_id(bytes, len)` valida de 1 a 19 dígitos ASCII sin guardar el búfer. Retorna un entero positivo en el rango de un entero de 64 bits con signo o cero para una entrada inválida.
- Las tres llamadas carecen de estado compartido mutable. No se intercambian handles, asignaciones dinámicas ni errores con propiedad transferida. Los estados de detección y firma permanecen en el resultado del adaptador.

## Compilación y distribución local

SwiftPM enlaza la biblioteca Rust estática. El script crea el bundle en un directorio temporal, retira referencias locales de depuración del ejecutable y valida arquitectura y firma ad hoc antes de colocarlo en su destino. El ZIP conserva el bundle firmado y dispone de un SHA-256. Se prueba el árbol de dependencias resuelto con `./scripts/audit`. Cualquier paquete externo nuevo exige revisar el inventario y su licencia.

La [guía para Windows](PORTING_WINDOWS.md) define el punto de partida para implementar estos contratos en la futura PC de desarrollo.


## Entrega, confirmación y diagnóstico

El actor RobloxLauncher admite una operación de apertura a la vez. Launch Services recibe el bundle concreto, con sustitución entre copias deshabilitada. Si se solicita una experiencia, el adaptador entrega el enlace construido a partir del número canónico. La firma del proceso se valida contra el requisito de Roblox y se contrasta su ubicación. El mismo bundle puede pasar de accesorio a interfaz regular con otro PID. La espera de confirmación posterior a la entrega está acotada a aproximadamente 12 segundos. El tiempo que tarde Launch Services en responder es independiente.

La ventana permite cancelar antes de la entrega y usa actividad indeterminada mientras trabaja. La confirmación identifica el proceso. La carga del mundo ocurre dentro de Roblox. Durante una ejecución de FerruBlox, Diagnóstico conserva el último resultado y hasta cinco categorías de error. El informe copiable omite rutas, PID, identificadores de lugar y mensajes crudos del sistema. La prueba de conectividad consulta la ruta local de Network.framework una vez bajo demanda. Las actualizaciones del cliente quedan a cargo de Roblox.

## Phase 02 · Configuración

`ferrublox-config` contiene el parser, el catálogo compartido, la comparación por clave y el almacenamiento de borradores y respaldos. `ConfigurationEngine` adapta sus respuestas al código Swift. La interfaz mantiene las ediciones pendientes durante la navegación y carga el catálogo al abrir FastFlags. La revisión de preapertura pasa por el mismo motor. [Contrato y flujo](CONFIGURATION.md)

## Phase 03 · Rendimiento

`PerformanceProvider` obtiene los contadores de macOS para el único Player regular verificado. `ferrublox-performance` calcula CPU por intervalo, resúmenes y comparaciones mediante una ABI de tres operaciones JSON. `PerformanceController` mantiene un ciclo de muestreo mientras la vista en vivo está abierta o hay una grabación. `PerformanceArchive` conserva series relativas, sin PID ni instantes absolutos de arranque del proceso. El diagnóstico HTTPS hace una solicitud independiente y no comparte datos del historial. [Unidades, retención y límites](PERFORMANCE_LAB.md)

## Personalización

`ferrublox-customization` define perfiles, presets, recursos y documentos portátiles. Usa el almacén propio del proyecto para serie de operaciones atómicas con bloqueo. `CustomizationEngine.swift` adapta la FFI y los selectores nativos a las vistas; `CustomizationMedia.swift` valida imágenes antes de importarlas. La vista de lanzamiento recibe un estilo y un estado del controlador. Las vistas previas usan la misma presentación con estados simulados independientes. [Contrato y tamaños máximos](CUSTOMIZATION.md)
