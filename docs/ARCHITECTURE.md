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
| Lanzamiento · preview | Última instantánea o inspección inicial | Abre una ventana local del prototipo. Presenta la versión o la ausencia del cliente. La operación efectiva de abrir Player queda fuera de Phase 00. |

Una instalación expone un identificador local de ubicación, nombre, versión, compilación, familias de CPU y estado de firma. La interfaz muestra únicamente el nombre final de la ubicación. Una firma puede ser oficial, válida con editor sin verificar, ausente, inválida o no verificable. Una arquitectura desconocida se representa mediante una lista vacía. Los metadatos ausentes aparecen como un guion. La ausencia de instalaciones es un resultado válido. El indicador de proceso procede del identificador del bundle de una aplicación en ejecución y es independiente de la firma en disco.

## Implementación de referencia

- `apps/macos/Sources/FerruBlox` contiene la navegación, los controles bilingües, la ventana compacta y el estado de presentación. `AppState` evita solapar dos inspecciones.
- `apps/macos/Sources/FerruPlatform` resuelve candidatos por Launch Services, carpetas de aplicaciones y bundles de procesos activos. Lee metadatos de forma acotada y verifica las firmas con Security.framework.
- `crates/ferrublox-core` interpreta cabeceras Mach-O en memoria. Este formato es específico de las plataformas Apple. El algoritmo y las pruebas se ejecutan sin APIs del sistema operativo.
- `crates/ferrublox-ffi` contiene la biblioteca estática, el encabezado C y el module map. El workspace contiene únicamente esos dos crates. Los módulos de lanzamiento efectivo y perfiles se añadirán cuando exista una función autorizada.

## ABI y propiedad de memoria

[El encabezado C](../crates/ferrublox-ffi/include/ferrublox.h) es la referencia de los dos símbolos exportados.

- `ferrublox_version()` devuelve una cadena UTF-8 estática terminada en NUL, válida durante la vida de la biblioteca. Swift copia su contenido. El llamador debe conservar intacta la memoria y dejar su propiedad a Rust.
- `ferrublox_architectures(bytes, len)` toma prestado un búfer inicializado e inmutable. El llamador garantiza hasta `min(len, 65536)` bytes legibles mientras dura la llamada. El resultado es una máscara, con arm64 = 1, x86_64 = 2 y otra familia = 4. Un puntero nulo, longitud cero, formato desconocido o tabla truncada devuelven 0. Se pueden combinar bits. El lector clasifica lo declarado en la cabecera. Security.framework verifica el contenido firmado.
- Las dos llamadas carecen de estado compartido mutable. No se intercambian handles, asignaciones dinámicas ni errores con propiedad transferida. Los estados de detección y firma permanecen en el resultado del adaptador.

## Compilación y distribución local

SwiftPM enlaza la biblioteca Rust estática. El script crea el bundle en un directorio temporal, retira referencias locales de depuración del ejecutable y valida arquitectura y firma ad hoc antes de colocarlo en su destino. El ZIP conserva el bundle firmado y dispone de un SHA-256. Se prueba el árbol de dependencias resuelto con `./scripts/audit`. Cualquier paquete externo nuevo exige revisar el inventario y su licencia.

La [guía para Windows](PORTING_WINDOWS.md) define el punto de partida para implementar estos contratos en la futura PC de desarrollo.
