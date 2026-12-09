# Motor Rust de rendimiento · Phase 03

El crate portable `ferrublox-performance` procesa contadores suministrados por el proveedor de macOS. Reutiliza serde y serde_json del lockfile existente. Su código es original. La adquisición de contadores del sistema y las condiciones térmicas se mantienen en el adaptador nativo.

## Medición

La CPU se calcula como `100 × Δtiempo CPU / Δtiempo monotónico`, ambos en nanosegundos. El tiempo CPU acumula usuario y sistema para todos los hilos de un proceso. Un resultado de 150 % equivale a un núcleo y medio ocupado, en promedio, durante ese intervalo. El proveedor verifica la identidad del proceso y el motor exige coincidencia entre PID e instante de creación. Ante la primera muestra, cambio de instancia, falta de contadores, retroceso del contador o reloj sin avance, el resultado CPU es nulo. Un intervalo medido sin avance del contador CPU produce cero.

La memoria residente y la privada se expresan en bytes. Cada valor es opcional y conserva su significado. El proveedor puede dejar la privada sin dato. El PID y el identificador de inicio solo figuran en la solicitud transitoria. Cada serie describe un único proceso. La presión de memoria y el estado térmico describen el sistema.

## Contrato

`ferrublox_performance_request` recibe JSON UTF-8 prestado de hasta 4 MiB. Devuelve JSON propio con `ok` y `data` o `error`. Swift libera cada respuesta una sola vez mediante `ferrublox_performance_free`. [Cabecera C](../../crates/ferrublox-ffi/include/ferrublox.h)

| Operación | Entrada | Salida |
|---|---|---|
| `sample` | Muestra cruda actual y anterior opcional del mismo proveedor. Cada una contiene PID, identidad de arranque, reloj monotónico y los contadores disponibles. | Punto temporal con CPU y tamaños disponibles. |
| `summary` | Hasta 10 000 puntos en orden temporal estricto. | Duración entre primer y último punto, número de puntos, media aritmética, mediana, máximo y número de observaciones válidas por métrica. |
| `compare` | Dos series independientes, cada una con al menos un punto. | Diferencias de duración y de los tres estadísticos por métrica. |

La media da el mismo peso a cada observación válida. Si el muestreo fue irregular, puede diferir de la media ponderada por tiempo. Una muestra sola tiene duración observada cero. Un punto sin dato de CPU sigue contando para las métricas de memoria que sí aporta. La comparación usa candidato menos referencia en unidades originales y porcentaje relativo a la referencia. Una referencia cero conserva la diferencia absoluta y deja el porcentaje sin dato. La comparación por sí sola no establece causalidad.

## Verificación

Pasaron las 27 pruebas del workspace, incluidas cinco del procesamiento portable y una de propiedad de memoria de la nueva ABI. Se comprobaron formato, Clippy con advertencias como errores y compilación release con lockfile y sin red. Una sonda independiente compilada con Swift invocó `sample` y `summary` mediante el módulo C, comprobó CPU del 50 % y duración de un segundo para contadores controlados, y liberó ambas respuestas.
