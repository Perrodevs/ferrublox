# Rendimiento · FerruBlox 0.5.0 Alpha

Medición en la misma Mac Apple M5 Pro con macOS 27.0 que se usó para la comparación local. El control original de Phase 04 fue de 107.3 MiB de RSS y 202.5 ms de arranque. Para medir la variación del entorno, se repitió el control con 0.4.0 en la misma serie que la candidata 0.5.0.

| Variante | Arranque hasta primer fotograma | RSS en reposo | Huella física | CPU en reposo según `ps` |
| --- | ---: | ---: | ---: | ---: |
| 0.4.0 repetida | 216.6 ms | 111.5 MiB | 42.6 MiB | 0.0 % |
| 0.5.0, todas las integraciones apagadas | 238.1 ms | 111.2 MiB | 43.8 MiB | 0.0 % |
| 0.5.0, barra de menús habilitada e historial optativo configurado | 229.0 ms | 116.4 MiB | 44.7 MiB | 0.0 % |

Se usaron tres lanzamientos intercalados por variante con perfiles nuevos y firmas ad hoc. Las trazas de Instruments App Launch miden desde el inicio de la interfaz del sistema hasta que termina el primer fotograma. Para los datos de reposo se tomaron diez muestras por ejecución entre los segundos 3 y 5.25 en un proceso aparte. Se informó la mediana de las medianas de RSS y la mediana de `vmmap -summary`. Los valores de CPU se redondean a una décima. El tiempo acumulado de CPU aumentó 0.01 s en una de las 9 ventanas de observación.

Se usó la candidata funcional de Phase 05 después de cambiar el menú al adaptador AppKit. El empaquetado final también obtuvo un primer arranque estable en ambas configuraciones de prueba. La variante activa cargó el índice vacío de favoritos para el menú. Discord y los avisos nativos quedaron inactivos. La espera de reconexión y la entrega de avisos se comprobaron en fixtures, sin carga de IPC real o entrega visible. El Player local tenía un proceso anterior al ensayo. La medición no abrió ni cerró ese proceso y registró exclusivamente los contadores de FerruBlox.

Contra el control repetido, 0.5.0 mantuvo el RSS dentro de 0.3 MiB con las integraciones apagadas y tardó 21.5 ms más en la mediana de arranque. Con la barra de menús se observaron 5.2 MiB adicionales de RSS frente a la misma candidata con todo apagado. Se mantuvo por encima de la meta aspiracional de 100 MiB. Los tiempos de arranque se solaparon entre ejecuciones y esta muestra no permite atribuir la diferencia entre las dos variantes de 0.5.0 a la activación del menú.

Biblioteca inicia sus servicios públicos al consultar una ficha o portada. El caché gráfico tiene un límite fijo y se libera al salir de Biblioteca. Rendimiento conserva la carga diferida del archivo de sesiones y solo toma muestras con la vista en vivo o una grabación activa. Discord inicia tareas de IPC únicamente cuando se habilita, existe un Application ID válido y FerruBlox observa al Player firmado.

Pendientes la medición interactiva al regresar a General desde Personalización de 0.4.0 y una observación de las integraciones en uso real que requiera acceso al escritorio o autorización de publicación en Discord. [QA de Phase 05](QA_05.md)
