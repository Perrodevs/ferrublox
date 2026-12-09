# Memoria y arranque · FerruBlox 0.3.1 Alpha

## Cambios observables

En v0.3.0, entrar en En vivo ya decodificaba el historial completo, hasta 20 sesiones de 1,800 muestras. El controlador conservaba la colección al cambiar de sección. En v0.3.1, Historial y Comparar solicitan los datos al entrar y sueltan la colección al salir. Si una carga concluye con el historial oculto, su resultado se descarta. Una reapertura durante una operación en curso solicita la actualización al terminar dicha operación.

El muestreo conserva una tarea activa sólo mientras se ve En vivo o se graba explícitamente. Al ocultar En vivo se liberan los puntos de la vista y los últimos valores publicados. Una grabación en curso conserva sus muestras y finaliza al desaparecer su fuente. La tarea no mantiene una referencia fuerte al controlador durante la espera. Los controladores de herramientas se crean al entrar en sus secciones. Las filas de historial y catálogo se construyen bajo demanda.

Swift Charts sigue enlazado por el ejecutable. La vista construye el gráfico cuando recibe puntos; los estados sin datos presentan texto y símbolo. El enlace del framework y que RSS permanezca alto tras navegar no permiten atribuir su coste a Charts ni diagnosticar una fuga. Tampoco se observó una retención de grabaciones ajena a los búferes previstos. Las tareas de diagnóstico y los observadores de estado permanecen acotados a sus operaciones.

## Comparación en el mismo Mac

Mac Apple M5 Pro, macOS 27.0. Copias ARM64 firmadas para QA, con ventanas en su tamaño predeterminado (820 × 550 puntos para 0.3.0 y 930 × 560 para 0.3.1), tema oscuro y dos almacenes aislados con el mismo historial sintético de 20 × 1,800 muestras. Navegación General → En vivo → General, sin abrir el historial y sin Player activo. Cada punto es la mediana de diez lecturas de `ps` por PID a intervalos de 250 ms. `vmmap -summary` se tomó al final de cada punto y reporta huella física por separado.

| Vista | RSS v0.3.0 | RSS v0.3.1 | CPU v0.3.0 / v0.3.1 | Huella física v0.3.0 / v0.3.1 |
| --- | ---: | ---: | ---: | ---: |
| General recién abierto | 119,87 MiB | 111,88 MiB | 0,00 % / 0,00 % | 44,7 / 41,5 MiB |
| En vivo, sin Player | 151,24 MiB | 130,48 MiB | 0,00 % / 0,10 % | 68,1 / 54,0 MiB |
| General después de En vivo | 151,64 MiB | 133,66 MiB | 0,00 % / 0,00 % | 67,3 / 50,5 MiB |

Volver a General redujo el RSS observado en 17,98 MiB, aproximadamente 12 %. La carga de una versión completa del historial explica una diferencia funcional concreta. Estas lecturas incluyen también cambios visuales, cachés y ventanas de tamaños distintos. La comparación corresponde a un recorrido por versión. El reposo recién abierto aún supera los 100 MiB de RSS. Las cifras históricas de 102,2 MiB en 0.2.0 y 150,5 MiB en 0.3.0 se obtuvieron bajo otras condiciones. Los 133,9 MiB durante una grabación real de 0.3.0 pertenecen al ensayo anterior. Este ensayo no repitió grabaciones con Player.

## Arranque con Instruments

Se alternaron tres aperturas de cada versión con la plantilla App Launch de Instruments y se exportó la tabla de fases de ciclo de vida. Se midió desde el comienzo de la inicialización registrada del sistema hasta el final del primer fotograma. Incluye el intervalo de inicialización del proceso medido por Instruments. Cada arranque usa un proceso nuevo; se mantuvieron las cachés ordinarias del sistema.

| Versión | Medidas (ms) | Mediana |
| --- | --- | ---: |
| 0.3.0 | 288,374 · 279,132 · 278,125 | 279,132 ms |
| 0.3.1 | 243,792 · 266,340 · 305,273 | 266,340 ms |

La mediana pasó de 279,1 a 266,3 ms con esta metodología. Los intervalos se solapan y la muestra es pequeña. La referencia de 316 ms de v0.2.0 se midió desde una solicitud de apertura hasta una ventana visible. Las trazas, mapas de memoria y lecturas originales quedan en el área privada de QA. [Metodología de Performance Lab](PERFORMANCE_LAB.md)
