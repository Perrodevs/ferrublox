# Auditoría Swift y de integraciones · Phase 06

## Hallazgos y cambios

| Prioridad | Hallazgo | Corrección y evidencia |
| --- | --- | --- |
| Alta | Un resumen de Rendimiento alterado podía entregar una duración que la vista convertía a un entero fuera de rango. El límite de tamaño del archivo permitía ese valor. | `PerformanceArchive` comprueba el esquema, el límite de muestras, la secuencia temporal y la coherencia entre el conteo y la duración de los resúmenes. Cuenta las entradas incompatibles como ilegibles y conserva sus bytes. La vista también comprueba la conversión. Un fixture confirma que un archivo alterado queda aislado y otro registro válido sigue disponible. |
| Media | El historial volvía a resolver nombres de ruta después de validarlos y podía intentar un borrado recursivo en el nombre de un registro. La apertura final de carpetas de exportación y caché solo comprobaba el último componente. | El adaptador obtiene la ruta física de un destino autorizado y la abre componente por componente. Usa descriptores de directorio, `O_NOFOLLOW` y operaciones relativas. Rendimiento utiliza `unlinkat` sin borrado de carpetas. Los fixtures verifican exportación, un ancestro enlazado, escritura segura y conservación de un directorio con nombre de registro. |
| Media | Una salida y reapertura rápidas de Biblioteca permitían que la liberación anterior del caché coincidiera con la portada nueva. Además, dos lugares del mismo universo compartían una tarea de imagen aunque cambiara la selección. | La portada mantiene como identidad el lugar y universo. La carga espera la liberación previa y comprueba la generación de la vista. Un resultado obsoleto o cancelado carece de destino en pantalla. Los errores de metadatos están vinculados al lugar consultado. |
| Media | El transporte de metadatos no explicitaba la cancelación del flujo HTTP desde el consumidor. Un decodificador que devolviera una imagen nula se trataba como ausencia de portada. | Las respuestas se consumen hasta su límite; una cancelación detiene la tarea de red. Las portadas pasan las comprobaciones de tipo, tamaño, cuadro único, estado de ImageIO y miniatura decodificable. La marca de frescura también detecta fechas futuras. |
| Baja | La ventana y el acompañante escuchaban los mismos eventos de inicio y cierre. Al habilitar el menú se decodificaban los favoritos y su caché aunque el usuario nunca abriera el menú. | Un único observador funciona mientras la ventana o una integración lo necesitan. El menú obtiene los favoritos al abrirse por primera vez. La raíz de la ventana conserva una referencia estable al coordinador, sin observar todos sus cambios de estado. |
| Baja | La inspección de estado hacía trabajo de firma del proceso auxiliar del Player, aunque el indicador usa sesiones interactivas. Una verificación previa del tipo de archivo dejaba la apertura posterior expuesta a un cambio del archivo. | La inspección filtra los procesos no interactivos antes de comprobar su firma. Las comprobaciones de identidad del lanzador se conservan. La lectura de archivos utiliza apertura sin bloqueo seguida de validación del descriptor. |

## Ciclo de vida, red y accesibilidad

- General y Diagnóstico comparten el informe de inspección. Los eventos de inicio, cierre y activación actualizan ese informe. Al cerrar la ventana, el observador se conserva solo si está habilitada la barra de menús o Discord.
- Los buffers del gráfico en vivo duran hasta 120 muestras. Una grabación conserva hasta 1,800. El archivo de Rendimiento se carga al abrir el historial o la comparación y se libera al salir de esas vistas. Swift Charts prepara las marcas con los puntos acotados de cada serie. Se mantiene representado cualquier intervalo sin datos.
- Personalización obtiene una sola miniatura o un WAV por selección. Libera la miniatura y el audio al salir. La vista de temas usa el estado simulado del bootstrapper. El catálogo FastFlags usa un borrador y respaldos del almacén propio.
- Las solicitudes de metadatos usan HTTPS con anfitriones fijos, política de redirección cerrada, sesión efímera y límites de tiempo y tamaño. La caché de metadatos conserva hasta 72 entradas y la gráfica hasta 12 portadas. El contador de reintentos de Discord y los límites de datos se revisaron sin abrir sockets reales.
- La presencia usa un Application ID explícito y verifica al servidor local mediante el usuario del socket y la firma de Discord. El proceso de Roblox verificado habilita únicamente el estado genérico. Nombre, imagen y enlace necesitan una evidencia de experiencia confirmada. La lógica de desactivación, reconexión, limpieza de presencia y privacidad pasó con transportes simulados.
- Las notificaciones requieren permiso de macOS y activación en FerruBlox. Las pruebas simuladas verifican permisos, contenido genérico y límite por evento. Se conserva el tiempo de espera acotado del diagnóstico HTTPS bajo demanda.
- Se revisaron los identificadores y etiquetas localizadas, el origen de los comandos del menú, los avisos de error, el foco y la navegación por teclado en el código. La auditoría estática no acredita un recorrido con VoiceOver ni una validación visual de cada control.

## Pruebas

Compilación aislada para el destino declarado macOS 13 arm64 y ejecución de **50 XCTest con cero fallos** en la Mac Apple Silicon del proyecto. Incluye el flujo local repetido de Phase 06 y cuatro regresiones adicionales de esta auditoría. Los módulos de UI y de integración se compilaron y los datos y sockets de prueba quedaron separados de las preferencias del usuario.

Un ejecutable de prueba que usa el adaptador HTTP de la candidata consultó la ficha pública del Place ID 1818, resolvió el universo 13058 y decodificó su portada de 150 × 150. Se usaron únicamente los endpoints públicos y ese recurso de prueba. Las pruebas automatizadas verifican el comportamiento de los transportes bajo las condiciones modeladas. Se conservan como verificaciones independientes la aplicación visible, los paneles del sistema, el permiso de notificaciones y la conexión real con Discord autorizada. El [informe de rendimiento](PERFORMANCE_06.md) contiene la comparación por muestra de los cambios de ciclo de vida.

## Referencias

- [Ciclo de vida de las integraciones](../apps/macos/Sources/FerruBlox/IntegrationCoordinator.swift) y [menú nativo](../apps/macos/Sources/FerruBlox/MenuBarCompanion.swift)
- [Archivo de Rendimiento](../apps/macos/Sources/FerruPlatform/PerformanceSession.swift) y [apertura de directorios](../apps/macos/Sources/FerruPlatform/DirectoryDescriptor.swift)
- [Transporte público](../apps/macos/Sources/FerruPlatform/ExperienceMetadata.swift) y [caché](../apps/macos/Sources/FerruPlatform/ExperienceMetadataCache.swift)
- [Pruebas de Rendimiento](../apps/macos/Tests/FerruPlatformTests/PerformanceEngineTests.swift) y [pruebas de integraciones](../apps/macos/Tests/FerruPlatformTests/ExperienceIntegrationTests.swift)
