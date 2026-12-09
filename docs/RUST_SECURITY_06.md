# Auditoría de Rust y almacenamiento local

FerruBlox v0.6.0 Alpha para Apple Silicon. Se revisaron los seis crates, las declaraciones C, el inventario de paquetes y las operaciones de persistencia. Las pruebas del motor usaron archivos y entradas de prueba. No iniciaron Roblox Player, juegos ni Discord.

## Hallazgos

| Severidad | Componente | Resultado |
| --- | --- | --- |
| Media | Directorios de datos | Un directorio propio existente podía ser escribible por grupo u otros. En Unix, el motor rechaza esos permisos en la raíz de FerruBlox, la del almacén y la de respaldos de FastFlags. Conserva la creación con permisos 0700 y la escritura normal con permisos 0600. La prueba cubre los tres directorios y verifica que el borrador anterior queda disponible. |
| Media | Validación de FastFlags | Cada validación construía y descartaba árboles semánticos completos, incluyendo la validación de borradores asociados a perfiles y respaldos. La validación comprueba estructura y tipos y reserva la normalización para comparaciones entre valores distintos. Las pruebas preservan las cifras exactas, los campos desconocidos y el rechazo de claves duplicadas, niveles excesivos y escapes Unicode inválidos. |
| Baja | IDs de respaldo | La validación dividía todo el ID en campos antes de comprobar su tamaño. Ahora descarta entradas que superan la longitud máxima del formato antes de dividirlas. Conserva los IDs existentes. |
| Baja | Restauración de perfiles | Se convertía cada recurso a hexadecimal para descartarlo al terminar la comprobación. La restauración sigue comprobando tamaño, formato y hash y conserva la codificación en los flujos que devuelven bytes al adaptador. |

No surgieron hallazgos críticos o altos en este alcance. Quedan documentados dos límites operativos. El bloqueo de archivos coordina a los escritores de FerruBlox. Las rutas de Rust usan comprobaciones sobre el árbol privado y aperturas finales que rechazan symlinks en Unix, sin prometer aislamiento ante software que actúe con la misma identidad del usuario. El listado de respaldos de FastFlags recorre el directorio, de modo que su coste crece con la cantidad de copias acumuladas. Los perfiles, sus respaldos, los registros de actividad y las referencias de recursos sí tienen topes explícitos.

## Controles revisados

| Superficie | Alcance comprobado |
| --- | --- |
| `ferrublox-core` | El Place ID admite hasta 19 dígitos ASCII y debe ser positivo y representable en un entero de 63 bits. El análisis Mach-O limita la lectura a 64 KiB y comprueba tamaños antes de recorrer las tablas. Los flags describen el encabezado y la verificación de firma corresponde al adaptador. |
| `ferrublox-config` | Los borradores se limitan a 1 MiB y 64 niveles. La comparación conserva la precisión decimal. Las revisiones usan SHA-256. El escritor comprueba revisiones y respalda el contenido anterior antes del reemplazo. Una copia dañada se rechaza sin sobrescribir el borrador. El núcleo guarda borradores propios y carece de una operación para aplicar cambios a Roblox. |
| `ferrublox-customization` | Valida esquema, tipos, tamaños, referencias y digest de cada recurso. Cada recurso admite hasta 1 MiB y cada perfil enlaza hasta seis. Las comprobaciones de PNG estático limitan dimensiones y verifican contenedor y CRC. WAV usa PCM con límites de canales, frecuencia, duración y longitud de bloques. La decodificación nativa de imágenes se verifica aparte y la revisión de Rust no la sustituye. |
| `ferrublox-library` | El parser extrae el ID de enlaces HTTPS de los dos hosts oficiales admitidos y descarta parámetros y fragmentos. La biblioteca conserva hasta 200 favoritos, 24 colecciones y 100 registros de actividad. El historial es optativo y distingue las solicitudes y la evidencia de un proceso verificado. El crate no hace solicitudes HTTP. |
| `ferrublox-performance` | Valida identidad del proceso para deltas, orden monotónico, valores finitos y un máximo de 10 000 puntos por serie. El motor acepta contadores que suministra el adaptador y sus resúmenes excluyen los PID. El cálculo no infiere FPS ni actividad dentro de una experiencia. |
| `ferrublox-ffi` | Comprueba punteros nulos o longitudes fuera de rango antes de leer. Los buffers de entrada se toman prestados durante la llamada. Las funciones de liberación consumen el puntero de respuesta una sola vez. La seguridad de un puntero válido depende de que el cliente de la ABI respete su contrato. No cambió la ABI. |

Los tres almacenes Rust determinan las rutas internas desde una raíz propia, comprueban enlaces simbólicos y nombres planos, bloquean solicitudes simultáneas y escriben en la misma carpeta mediante reemplazo atómico. En Personalización, los recursos están vinculados por el digest de los bytes y los archivos de salida se crean mediante el adaptador. Los blobs se escriben antes de actualizar sus referencias. Un corte puede dejar un recurso sin referencia y una importación posterior puede retomar la limpieza de esos archivos propios. Los mensajes de errores de E/S contienen la categoría y omiten la ruta.

El motor carece de APIs para inyectar código, leer memoria privada de procesos, cambiar anticheat o despachar aplicaciones. La apertura normal del cliente, las consultas públicas y los permisos de los servicios externos pertenecen al adaptador de macOS.

## Medición del validador

Se compiló un programa de prueba nativo ARM64 en modo `release` con Rust 1.100.0. Usó el mismo documento sintético de 665 618 bytes con listas, objetos, cadenas, números y campos desconocidos, durante 200 validaciones por proceso tras un calentamiento. Tres pares de procesos intercalaron el commit `d8d611a` y la candidata. Se reportan medianas de tiempo y picos de cada proceso obtenidos con `/usr/bin/time -l`.

| Variante | Tiempo para 200 validaciones | RSS máximo | Huella física máxima |
| --- | ---: | ---: | ---: |
| 0.5.0 | 2162.1 ms | 21.20 MiB | 20.27 MiB |
| 0.6.0 | 1308.7 ms | 3.61 MiB | 2.86 MiB |

El tiempo bajó 39.5 % en esta entrada. La medición aísla el validador bajo carga sintética. El RSS y el arranque de la app se miden por separado.

## Verificación reproducible

- `cargo fmt --all -- --check`, `cargo clippy --locked --offline --workspace --all-targets -- -D warnings` y `cargo test --locked --offline --workspace`. Pasaron 49 pruebas Rust, incluidas las de ABI.
- `./scripts/audit --advisories`. Coincidieron versiones, fuentes, hashes y licencias de los 21 crates del inventario. OSV no devolvió avisos para esas versiones el día de la consulta. Swift Package Manager no declaró dependencias externas.
- La compilación y pruebas de esta revisión se hicieron localmente en ARM64 con Rust 1.100.0. El workspace declara Rust 1.89 como mínimo. Este resultado no representa una ejecución con la versión mínima.

[Inventario revisado](DEPENDENCIES.json) · [Licencias de crates](CRATES_LICENSES.txt) · [Contratos de arquitectura](ARCHITECTURE.md)
