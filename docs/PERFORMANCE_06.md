# Rendimiento · FerruBlox 0.6.0 Alpha

## Arranque y reposo inmediato

Apple M5 Pro, macOS 27.0. Medimos el build firmado de 0.5.0 y la candidata 0.6.0 con perfiles vacíos, en la misma serie y con y sin barra de menús. Cada variante hizo tres lanzamientos intercalados bajo Instruments App Launch. Se tomó el intervalo desde el inicio de la interfaz del sistema hasta el fin del primer fotograma. En procesos aparte se tomaron diez muestras por ejecución entre los segundos 3 y 5.25 con `ps` y una lectura de huella física con `vmmap -summary`. Para RSS se tomó la mediana de las medianas por proceso. El tiempo de arranque y la huella también se resumen mediante las medianas de las ejecuciones. El primer fotograma no mide el tiempo de completar la inspección ni de abrir una sesión de Roblox. El historial, Discord y los avisos permanecieron apagados.

| Variante | Arranque | RSS inmediato | Huella física | CPU muestreada |
| --- | ---: | ---: | ---: | ---: |
| 0.5.0, menú apagado | 244.2 ms | 114.6 MiB | 44.0 MiB | 0.0–0.1 % |
| 0.6.0, menú apagado | 229.8 ms | 109.1 MiB | 43.8 MiB | 0.0 % |
| 0.5.0, menú activo | 230.7 ms | 116.9 MiB | 44.5 MiB | 0.0 % |
| 0.6.0, menú activo | 235.3 ms | 113.4 MiB | 44.5 MiB | 0.0–0.1 % |

Con el menú apagado la mediana de RSS bajó 5.5 MiB y el arranque se redujo 14.4 ms frente al control repetido. Con el menú activo el RSS bajó 3.4 MiB y el arranque tardó 4.6 ms más. La serie anterior de v0.5.0 había dado 111.2 MiB y 238.1 ms sin menú y 116.4 MiB con menú. Se informa el control repetido porque la memoria y el tiempo varían entre series. El arranque y el RSS inmediato todavía superan las metas aspiracionales de 200 ms y 100 MiB.

## Reposo prolongado

El control y las dos variantes de la candidata completaron **30 minutos cada uno**. Se verificaron los 61 registros de cada proceso, incluida la marca a los 1 800 segundos. La tabla usa el tramo de 300 a 1 800 segundos para separar el arranque y la estabilización. En ese tramo hay 51 muestras de RSS y seis de huella por proceso. Los ensayos comenzaron en momentos distintos y coincidieron en parte con compilación y pruebas de fixtures. El resultado corresponde a esta observación, con FerruBlox en reposo y sin navegar por la interfaz.

| Variante | RSS mediano (mín.–máx.) | Huella física mediana | CPU acumulada en 25 min |
| --- | ---: | ---: | ---: |
| 0.5.0, menú apagado | 101.23 MiB (100.94–103.00) | 43.8 MiB | 0.47 s |
| 0.6.0, menú apagado | 88.73 MiB (88.69–88.97) | 37.8 MiB | 0.03 s |
| 0.6.0, menú activo | 91.31 MiB (91.16–91.47) | 38.85 MiB | 0.05 s |

La candidata permaneció por debajo de 100 MiB en el tramo estable de reposo y no mostró crecimiento sostenido durante estos ensayos. Las muestras de `ps` se redondearon a 0.0 %. Los deltas acumulados de la candidata corresponden aproximadamente al 0.002 % y al 0.003 % de un núcleo. El reposo prolongado y el RSS inmediato corresponden a ventanas distintas.

## Operaciones repetidas con fixtures

La suite `ReleaseWorkflowTests.testRepeatedLocalWorkflows` completó **177 ciclos en 1 804.2 segundos**, sin fallos, con la candidata final enlazada. Cada ciclo usó un PNG sintético, perfiles y respaldos portátiles, favoritos, colecciones, historial optativo y el archivo, comparación y exportación de muestras de Rendimiento. El caché usó una ficha local. Se alternaron los temas claro y oscuro y los cinco estilos del lanzador en los valores que guardan los perfiles. El intervalo entre ciclos fue de diez segundos. XCTest midió la duración total, incluida la espera final.

El proceso de XCTest tuvo una mediana de **29.28 MiB de RSS** entre los segundos 300 y 1 794, con **146 lecturas completas**. El consumo acumulado entre la primera y la última lectura fue de **7.91 s de CPU**, aproximadamente 0.44 % de un núcleo. Las muestras son del proceso de prueba y no incluyen navegación o ventanas reales. El ensayo independiente de 100 ciclos está en el [informe de QA independiente](QA_06_INDEPENDENT.md).

## Componentes revisados

- Instruments registró el arranque de SwiftUI hasta el primer fotograma. Los intervalos de render inicial se solaparon entre versiones. En dos trazas revisadas, las muestras de pila incluyeron AppKit, SwiftUI, Security e ImageIO. El perfil de lanzamiento y la lista de dependencias no aíslan un costo de Swift Charts en General. Swift Charts sigue enlazado como framework del sistema y las vistas de gráficos reciben series solo al abrir Rendimiento.
- El menú crea su superficie nativa al activarse y solo consulta favoritos al abrirla. La app comparte observación del Player para ventana, menú y Discord, y mantiene las actualizaciones de integración fuera de la observación directa de la raíz de la ventana. Filtra los procesos auxiliares antes de la verificación de identidad para el indicador. El conjunto de cambios es pequeño y la serie no atribuye la diferencia a una sola causa.
- La vista de Rendimiento limita su gráfica en vivo a 120 muestras. La grabación continúa fuera de su vista si el usuario la inició y conserva su tope. El archivo y sus series se liberan al dejar las vistas históricas. Un archivo de sesión alterado queda aislado en vez de interrumpir la navegación.
- Biblioteca limita portadas y ficha, descarta resultados obsoletos y cancela la lectura HTTP. Personalización valida la decodificación de PNG y WAV, y libera la vista previa al salir. Se revisaron código, fixtures y partidas del flujo local repetido. La presión de memoria por navegación gráfica y por lectura sostenida de portadas sigue pendiente de un recorrido interactivo.
- Discord usa espera progresiva y se inicia con consentimiento, Application ID y proceso de Player verificado. No hubo despacho real. Los eventos de notificación están limitados por categoría y quedan inactivos en el benchmark.
- La ABI de Rust conserva sus contratos. En el ensayo aislado de 200 validaciones de un borrador sintético de 665 618 bytes, la mediana bajó de 2162.1 a 1308.7 ms. El pico RSS bajó de 21.20 a 3.61 MiB y la huella física pico de 20.27 a 2.86 MiB. Se intercalaron tres pares de procesos nativos ARM64. Es una medición del validador bajo carga con un documento grande. [Auditoría Rust y metodología](RUST_SECURITY_06.md)

[Auditoría Swift](SWIFT_AUDIT_06.md) · [QA de Phase 06](QA_06.md)
