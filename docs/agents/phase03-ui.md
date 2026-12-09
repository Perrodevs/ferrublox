# SwiftUI · Performance Lab

El panel Rendimiento conserva la navegación de Inspector. **En vivo** muestra las mediciones del Player, las del proceso FerruBlox y las del sistema en secciones distintas. Swift Charts dibuja CPU o memoria residente contra segundos de muestreo. Los valores ausentes interrumpen las series. La memoria se expresa en MiB y el porcentaje de CPU toma un núcleo como referencia.

La grabadora permite intervalos de 1, 2 o 5 segundos. Al detenerla, el usuario puede guardar o descartar la sesión. Se muestran duración, recuento de muestras y feedback de errores. Historial permite consultar condiciones y estadísticas, renombrar, exportar en JSON o CSV y confirmar una eliminación. El panel avisa si existen archivos de historial ilegibles. Las exportaciones pasan por el selector nativo y el escritor del controlador.

Comparar presenta dos sesiones elegidas manualmente, sus intervalos, versiones, estados térmicos y de memoria, y notas. La gráfica utiliza un trazo discontinuo para B y uno continuo para A. El motor Rust calcula las diferencias absolutas y relativas del promedio, la mediana, el pico y la duración fuera del hilo principal. Los resultados describen diferencias observadas entre las sesiones.

Las recomendaciones locales se activan por un estado térmico grave o crítico, presión de memoria elevada, seis muestras consecutivas de Roblox a partir de 100 % de CPU o un error de la prueba HTTPS más reciente. El panel identifica el dato que activó cada regla. FPS, frametime y memoria privada se presentan como no disponibles cuando carecen de fuente verificada.

La compilación SwiftPM para Apple Silicon enlazó correctamente los cuatro archivos del panel con el motor Rust y los marcos nativos. Las mediciones físicas y capturas se registran en el informe independiente de QA.
