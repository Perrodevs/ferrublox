# Entrega futura al agente de Windows

Trabaja directamente en la PC Windows una vez que macOS esté completo, estable y verificado. Clona **Perrodevs/ferrublox**. Conserva el nombre FerruBlox, la identidad poshoDEV, la numeración de versiones y la marca Pliegue aprobada.

1. Ejecuta `cargo test --workspace --locked` en la PC antes de implementar cambios. Los tests del núcleo usan bytes sintéticos. El lector Mach-O reconoce un formato de archivo únicamente.
2. Toma el contrato semántico de [arquitectura](ARCHITECTURE.md) como referencia. Añade en ese momento el adaptador Windows para descubrir instalaciones, verificar editor y consultar procesos con APIs de Windows. Evalúa por separado los canales de distribución presentes en esa PC.
3. Conserva los estados ausente, desconocido y firma no verificable como resultados explícitos. Un nombre de ejecutable nunca basta para validar al editor. Implementa y prueba la lectura de PE únicamente al comenzar ese port.
4. Usa almacenamiento propio de la app y conserva los valores semánticos de idioma y tema. La ubicación física y los formatos internos pueden ser nativos de cada plataforma.
5. Implementa el contrato de lanzamiento descrito abajo cuando comience la fase Windows.
6. Ejecuta pruebas reales en PC y añade una matriz de CI cuando exista código Windows. Mantén verdes las pruebas existentes en macOS.

La primera versión comparte el núcleo y documenta contratos de comportamiento. Los tipos específicos de AppKit, Security y SwiftUI viven en la app macOS.

## Contrato de lanzamiento de la Alpha

- Entrada: cliente principal o un Place ID decimal. Reutiliza el validador Rust que devuelve un entero positivo de hasta 63 bits o cero para entrada inválida. El adaptador forma el destino desde el número canónico.
- Selección: comprobar identidad de editor y ubicación de la distribución local antes de entregar la petición. En Windows habrá que investigar el equivalente oficial para cada canal. Respetar la selección explícita incluso si otro programa registró el protocolo.
- Operación: serializar peticiones, distinguir proceso auxiliar y sesión interactiva, reutilizar la sesión oficial cuando proceda. Tras la entrega, confirmar el proceso con identidad del sistema operativo y registrar la duración con reloj monotónico.
- Estados de interfaz: detectar, validar, entregar y confirmar. Cancelar durante la preparación. Una vez entregada, la petición pertenece al cliente. Un resultado positivo acredita apertura o entrega, según la operación.
- Diagnóstico: guardar en memoria únicamente categorías de error y resultado. Omitir PID, ruta, enlace, Place ID y datos de cuenta del informe copiable. Probar cliente ausente, conflicto de firmas, entrada inválida, doble clic, cambio del PID y cierre del cliente.

## Motor compartido de configuración

- Usa el motor Rust para parser, catálogo, edición, comparación y validación. Prueba preservación de claves desconocidas y documentos que ya existan. El catálogo es compartido. La compatibilidad debe registrarse por versión y plataforma.
- El adaptador de almacenamiento Windows debe ubicar la raíz privada propia en AppData, resolver rutas y revalidar enlaces y puntos de reanálisis. La FFI distingue revisión ausente y revisión de bytes, incluye un token de concurrencia en escrituras y devuelve códigos de error sin rutas.
- Antes de habilitar un destino externo, prueba reemplazo atómico de un archivo previo, bloqueo concurrente, fallo de permisos, interrupción antes del reemplazo, copias corruptas, actualizaciones de Player y prevención de borrado silencioso. La función de reemplazo y las garantías de bloqueo deben validarse específicamente en NTFS.
- Una escritura exitosa sólo acredita persistencia. Registra por separado si el cliente reconoce el valor y si se observó el efecto. El lanzador de macOS ofrece apertura normal con o sin borrador, sin aplicar los cambios del editor.

## Motor de rendimiento

El crate `ferrublox-performance` recibe contadores acumulados en nanosegundos, RSS y memoria privada opcional en bytes, reloj monotónico e identidad de la instancia. Conviértelas desde las unidades de la API de Windows antes de invocar `sample`. Evita encadenar CPU entre procesos con el mismo PID y diferente tiempo de creación.

`summary` y `compare` reciben las series sin PID y calculan estadísticas y deltas. Si falta una lectura, conserva el opcional. El protocolo fija 100 % de CPU por núcleo. Define fuentes de presión y térmica de Windows de manera independiente y registra ausencias con claridad. Repite la validación contra una herramienta del sistema antes de habilitar métricas por proceso. La [metodología](PERFORMANCE_LAB.md) contiene las definiciones y los límites de comparación.

## Motor de personalización

Reutiliza el crate `ferrublox-customization` y el documento portátil de esquema 1. El JSON conserva las mismas claves de apariencia, texto del borrador FastFlags y referencias de recursos por contenido. [Formato y límites](CUSTOMIZATION.md)

La app macOS usa AppKit para selección de archivos, ImageIO para confirmar la decodificación PNG y multimedia nativa para WAV. El adaptador Windows deberá ofrecer esas comprobaciones con API propias y validar el directorio privado de Windows, ACL, puntos de reanálisis, bloqueo y reemplazo del índice en NTFS. Las pruebas Rust de perfiles, formatos y metadatos sirven como contrato compartido. Añade pruebas del almacenamiento Windows cuando exista ese adaptador.

La activación actual controla la apariencia de FerruBlox. Los recursos del jugador conservados en un perfil son datos locales. La entrega a un cliente Windows requerirá su propia evidencia de compatibilidad e integridad.

## Biblioteca, actividad e integraciones

El crate `ferrublox-library` provee el parser de ID, favoritos, colecciones y las invariantes de historial. La FFI `ferrublox_library_request` recibe JSON UTF-8 y devuelve un resultado tipado que se libera con `ferrublox_library_free`. El esquema 1 usa IDs numéricos de hasta 63 bits, fecha en milisegundos Unix y UUID locales. Conserva los límites y valida el almacenamiento protegido, los puntos de reanálisis, el bloqueo y el reemplazo atómico de NTFS antes de adaptar la raíz. No reutilices ubicaciones de Roblox para el índice.

Mantén las señales separadas. Una solicitud proporciona destino e instante. La verificación del proceso confirma su identidad y permite asociar una grabación si coincide PID y fecha de creación. Para mostrar una experiencia activa se requiere una fuente adicional compatible y consentimiento cuando corresponda. Mantén fuera de la FFI cualquier token, dato de cuenta, ID de instancia privada o URL de servidor.

El adaptador macOS contiene el transporte público, la decodificación de imágenes, la caché local, la detección de procesos, los sockets Unix de Discord, la barra de menús y las notificaciones de Apple. Los contratos de consulta y estados son reutilizables. Implementa transportes, permisos, superficie de acceso rápido y notificaciones del sistema de destino solo al iniciar el port. La documentación del proveedor distingue los sockets Unix de las tuberías de Windows. [Contrato y límites](INTEGRATIONS.md) · [Evidencia y fuentes](INTEGRATIONS_RESEARCH.md)

## Secuencia del port después de la Alpha

1. En la PC objetivo, inventaría versiones de Windows y canales oficiales de Player, el procesador y sus requisitos de distribución. Registra las combinaciones probadas físicamente antes de prometer otras arquitecturas.
2. Ejecuta la suite Rust con el lockfile actual, incluido el ABI C. Conserva entradas JSON UTF-8 con longitud explícita, respuesta de propiedad del motor y liberación con la función del mismo módulo. En Windows usa tamaños ABI exactos, preserva enteros de 64 bits y evita comparar IDs mediante números de punto flotante. Agrega pruebas de contrato para perfiles de esquema 1, borradores y sus revisiones, biblioteca, historial y métricas. Mantén los 21 crates de terceros inventariados salvo que el adaptador requiera otros paquetes justificados. [ABI y arquitectura](ARCHITECTURE.md) · [Inventario](DEPENDENCIES.json)
3. Empieza con inspección y lanzamiento normal verificado. Valida la firma del editor y la instancia del proceso con APIs de Windows antes de habilitar Performance Lab. Aísla NTFS, permisos y puntos de reanálisis en el adaptador Windows. Mantén los estados sin evidencia que muestren General, FastFlags, Biblioteca y Rendimiento.
4. Prototipa una ventana nativa compacta con **WinUI 3 / Windows App SDK** y enlaza el motor Rust mediante su ABI C. Evalúa arranque, accesibilidad, navegación con teclado, modo oscuro y empaquetado en la PC real antes de fijar la tecnología. Conserva Pliegue, naranja, nombres de navegación, estados de evidencia y ambos idiomas. Define un límite claro entre vistas Windows y proveedores de lanzamiento, seguridad, conectividad, métricas, archivos e integraciones. [WinUI 3](https://learn.microsoft.com/en-us/windows/apps/winui/winui3/) · [Windows App SDK](https://learn.microsoft.com/en-us/windows/apps/windows-app-sdk/)
5. Implementa biblioteca y personalización con archivos propios bajo AppData. Adapta el decodificador gráfico y de audio, exportaciones y selectores de archivos, icono de la bandeja y notificaciones del sistema. Verifica que retirar la aplicación deje disponibles las exportaciones y las preferencias que el usuario quiera conservar.
6. Para Discord, arranca con la tubería local documentada de Windows y audita identidad, propietario y permisos del peer antes del saludo. Conserva el Application ID voluntario, las opciones desactivadas por defecto, el reconocimiento del acuse y las esperas de reconexión. El adaptador Apple no se reutiliza a nivel de sockets. [Discord RPC](https://docs.discord.com/developers/topics/rpc#rpc-over-ipc)
7. Cierra con pruebas nativas del usuario, costos de memoria, firma, distribución y CI para Windows. La matriz de macOS sigue como requisito de regresión. Las funciones experimentales necesitan evidencia nueva para cambiar su estado en Windows. [Matriz de funcionalidades](FEATURE_MATRIX_06.md)
