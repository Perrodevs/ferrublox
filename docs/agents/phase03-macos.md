# Apple Silicon · Phase 03

El proveedor obtiene una muestra bajo demanda, sin temporizador propio. Identifica al Player por su identificador, política de activación regular y verificación dinámica del editor y el bundle. Lee nuevamente la fecha de creación del PID después de verificar la firma. Un cambio de encarnación, una identidad dudosa o varios candidatos produce estado desconocido. Un auxiliar de fondo queda fuera de la sesión de juego.

| Medida | Fuente y unidad |
|---|---|
| CPU del Player o FerruBlox | `proc_pidinfo` con `PROC_PIDTASKALLINFO`. Suma de usuario y sistema de todos los hilos, convertida de unidades Mach a nanosegundos con `mach_timebase_info`. El motor puede calcular porcentaje con dos muestras de la misma encarnación. |
| Memoria del proceso | `pti_resident_size` en bytes. Puede incluir páginas compartidas. El proveedor carece de una medida fiable de memoria exclusivamente privada. |
| Tiempo de muestra | Nanosegundos de actividad desde el arranque, suministrados por `DispatchTime`. La fecha Unix de creación del proceso se usa solo para distinguir reutilización del PID. |
| Presión global de memoria | El nodo de lectura `kern.memorystatus_vm_pressure_level` devuelve una máscara de Dispatch en este macOS. Si falta, el proveedor escucha la fuente pública `DispatchSourceMemoryPressure` hasta detenerse. Antes del primer evento el nivel queda desconocido. |
| Estado térmico global | `ProcessInfo.thermalState`, en la escala de Foundation. Es una categoría del sistema. No mide temperatura, vatios ni actividad de la GPU. |

La declaración de `proc_pidinfo` está incluida en el SDK de macOS. Apple advierte en el encabezado `libproc.h` que sus interfaces de proceso son privadas y pueden cambiar. El proveedor comprueba el tamaño devuelto y tolera lecturas denegadas. La consulta usa contadores del kernel disponibles con la cuenta ordinaria. [Implementación de los tiempos en XNU](https://github.com/apple-oss-distributions/xnu/blob/f6217f891ac0bb64f3d375211650a4c1ff8ca1ea/osfmk/kern/bsd_kern.c#L1067) · [Implementación de presión en XNU](https://github.com/apple-oss-distributions/xnu/blob/f6217f891ac0bb64f3d375211650a4c1ff8ca1ea/bsd/kern/kern_memorystatus_notify.c#L1885) · [Estados térmicos de Apple](https://developer.apple.com/documentation/foundation/processinfo/thermalstate-swift.property)

Roblox ofrece diagnósticos visuales dentro del Player y capturas delimitadas de MicroProfiler. Apple describe diagnósticos por fotograma en el Metal Performance HUD. Las fuentes examinadas carecen de un flujo público continuo de tiempos de presentación del Player que FerruBlox pueda suscribir desde otro proceso de forma ordinaria. FPS, frametime y estabilidad de fotogramas permanecen sin datos en el laboratorio. [Roblox MicroProfiler](https://create.roblox.com/docs/performance-optimization/microprofiler) · [Apple Metal Performance HUD](https://developer.apple.com/documentation/xcode/understanding-metal-performance-hud-metrics)

## Pruebas

El 8 de diciembre de 2026, en el Mac ARM64, pasaron cinco XCTest del proveedor. Cubren razón Mach y desbordamiento, RSS y CPU del proceso ejecutor, señal ausente frente a permiso o identidad no verificables, PID reciclado, parada y reanudación.

Una sonda física del propio proveedor midió 114 998 208 ns acumulados de CPU. Dos lecturas independientes con `getrusage(RUSAGE_SELF)`, inmediatamente antes y después de la medida, dieron 114 995 000 y 115 001 000 ns. La base temporal Mach local fue 125/3. El proceso de sonda tenía 8 290 304 bytes residentes y el sistema reportó presión normal y estado térmico nominal. Roblox estaba cerrado. Estas cifras pertenecen a la sonda y las mediciones de la aplicación y del juego corresponden al informe de QA.
