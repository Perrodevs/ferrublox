# QA física · FerruBlox 0.0.1-dev

El 8 de diciembre de 2026 se probó el bundle Release en un Mac con Apple M5 Pro, macOS 27.0 y sesión gráfica real. Se controló la aplicación con Accessibility y eventos de entrada de macOS. Se inspeccionaron su árbol de accesibilidad y capturas de sus ventanas.

| Prueba | Resultado observado |
| --- | --- |
| Build e integración | Seis tests Rust y cuatro XCTest aprobados. Pasaron fmt, Clippy y el inventario de dependencias. El ejecutable contiene arm64 y el bundle pasa la verificación de firma ad hoc. El ZIP local coincide con su SHA-256. |
| General | La interfaz detectó un Roblox Player, versión 0.748.0.7481526, arm64, con firma de Roblox Corporation verificada. Mostró el proceso inactivo, coherente con la consulta independiente del equipo. |
| Diagnóstico | Se leyó build 7481526 y versión del motor Rust 0.0.1-dev. Se activó el botón de actualización. |
| Navegación real | Se seleccionaron las cuatro filas de la barra lateral y se comprobó el contenido de cada panel. Acerca de mostró el autor, la plataforma y el enlace del repositorio. |
| Tema e idioma | Se seleccionaron Claro, Oscuro y Automático. Se cambió de español a inglés y de regreso. Las etiquetas, los títulos y la ventana compacta reflejaron el idioma. |
| Persistencia | Tras seleccionar inglés y oscuro desde la interfaz, se terminó el proceso y se abrió de nuevo. El selector de tema mostró Dark seleccionado y el de idioma English. Al finalizar se restablecieron automático e idioma del sistema desde la interfaz. |
| Ventana compacta | Desde General se abrió una segunda ventana de 360 × 191 puntos con la versión real y el mensaje de lanzamiento pendiente. Cerrar devolvió el foco a la principal. Roblox siguió inactivo. |
| Cliente ausente | El XCTest inyectó una ruta ausente. Para la comprobación gráfica se compiló una copia temporal de la app con la enumeración dirigida a una ruta inexistente y el estado del proceso inactivo. La misma vista General mostró «Roblox Player no encontrado», la indicación de actualizar y el estado inactivo. El cliente instalado permaneció en su lugar. |

El estado de proceso activo se cubre con el caso XCTest que inyecta un proceso activo. La prueba física de esta fase se hizo con el cliente cerrado. La ejecución en una instalación limpia de macOS 13 queda por verificar.

## Mediciones locales

Cinco aperturas de un proceso nuevo con cachés del sistema templadas. El reloj monotónico comenzó justo antes de solicitar la apertura por NSWorkspace. Se registraron la primera ventana de nivel normal visible en Core Graphics y la primera lectura del resultado de firma en el árbol de accesibilidad. El sondeo añade latencia y los datos corresponden a este equipo.

| Muestra | Ventana visible | Firma en la interfaz |
| --- | ---: | ---: |
| 1 | 327 ms | 682 ms |
| 2 | 290 ms | 612 ms |
| 3 | 305 ms | 623 ms |
| 4 | 271 ms | 586 ms |
| 5 | 280 ms | 611 ms |
| **Mediana** | **290 ms** | **612 ms** |

En el quinto arranque se dejó General abierto durante siete segundos tras detectar la firma. Se observaron diez muestras de `ps` a intervalos de un segundo. El RSS mediano fue **111,98 MiB** (111,98–114,59 MiB) y el porcentaje de CPU observado fue **0,0–0,1 %**. RSS describe la memoria residente atribuida por el sistema al proceso. El porcentaje de CPU tiene la resolución que reporta `ps`.

## Capturas locales

Se capturó exclusivamente la ventana seleccionada de FerruBlox, sin sombras. Se conservaron los PNG fuera del historial Git, en `.private/screenshots/`.

| Archivo | Estado |
| --- | --- |
| `general-es.png` | Instalación real en español |
| `apariencia-clara.png` | Tema claro |
| `appearance-dark-en.png` | Tema oscuro e inglés |
| `diagnostics-en.png` | Diagnóstico de la instalación real |
| `about-en.png` | Acerca de |
| `launch-preview-en.png` | Ventana compacta |
| `fixture-missing-es.png` | Vista real con enumeración de prueba |

Para repetir la comprobación local, ejecuta `./scripts/test`, `./scripts/package` y abre `build/FerruBlox.app`. Contrasta la versión y la arquitectura con las de tu instalación, recorre los cuatro paneles y comprueba los selectores después de cerrar y volver a abrir la app.
