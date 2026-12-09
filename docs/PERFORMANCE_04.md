# Rendimiento · FerruBlox 0.4.0 Alpha

## Carga diferida

El arranque lee las preferencias visuales pequeñas. El controlador de Personalización se crea al abrir su sección. El panel Bootstrapper usa código SwiftUI y datos fijos de estilos. La biblioteca lee el índice al abrir una categoría de recursos o perfiles. Sus filas muestran metadatos. Al elegir un recurso, el motor verifica su hash en un trabajo asíncrono. La UI conserva sólo una miniatura o el WAV elegido y libera la vista previa al salir. El sonido se inicia por acción del usuario y el reproductor se libera al terminar o cambiar de recurso. Se conserva la carga diferida del historial de Performance Lab.

## Mediciones en este Mac

Mac Apple M5 Pro, macOS 27.0, versiones ARM64 0.3.1 y 0.4.0. Para Instruments se alternaron tres procesos nuevos por versión y se midió entre el inicio de la inicialización del sistema y el final del primer fotograma en App Launch. Para RSS y CPU se alternaron otros tres procesos nuevos por versión, con almacenes temporales equivalentes. Se tomaron diez muestras cada 250 ms con `ps`, tres segundos después de iniciar cada proceso, sin cambiar de sección. La huella física procede de `vmmap -summary` y se presenta aparte.

| Métrica de reposo al arrancar | 0.3.1 Alpha | 0.4.0 Alpha |
| --- | ---: | ---: |
| Arranque, mediana de tres trazas | 200,150 ms | 202,488 ms |
| RSS, mediana de las tres medianas | 110,66 MiB | 107,30 MiB |
| CPU, mediana | 0,0 % | 0,0 % |
| Huella física, mediana | 41,4 MiB | 42,6 MiB |

Los tiempos de arranque individuales fueron 210,489, 200,150 y 194,251 ms en 0.3.1 y 199,591, 202,488 y 205,126 ms en 0.4.0. Los rangos se solapan. Las medianas de RSS de cada proceso fueron 105,44, 110,66 y 110,69 MiB en 0.3.1 y 107,30, 112,23 y 107,23 MiB en 0.4.0.

La sesión de escritorio estaba bloqueada. Esta comparación describe procesos recién iniciados con las mismas condiciones, sin la navegación ni el foco del ensayo de Phase 03.1. Los 266 ms y los 133,7 MiB de aquella fase corresponden a condiciones distintas. La medición de retorno a General tras recorrer los paneles queda pendiente. [Metodología de 0.3.1](PERFORMANCE_031.md)
