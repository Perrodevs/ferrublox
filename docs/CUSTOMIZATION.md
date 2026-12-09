# Customization Engine · FerruBlox 0.4.0 Alpha

Personalización reúne la ventana de lanzamiento, la biblioteca local y los perfiles. Apariencia conserva los temas automático, claro y oscuro y añade cuatro acentos, densidad y reducción de animaciones. Naranja Pliegue es el valor predeterminado. Los cinco estilos de lanzamiento usan el mismo estado que produce el lanzador. La vista previa usa siete estados simulados y funciona sin acceso al lanzador. El progreso real es indeterminado mientras la operación no entregue cantidades medibles.

## Biblioteca y perfiles

- **Bootstrapper.** Fluent, Classic, Midnight, Minimal y Retro. Cada estilo se puede revisar en el tema principal que esté activo. Midnight conserva su superficie oscura.
- **Cursores y recursos visuales.** Catálogo de muestras originales dibujadas por FerruBlox e importación de PNG estático. El cursor se muestra en un panel de vista previa.
- **Sonidos.** Dos muestras originales sintetizadas al reproducirlas e importación de WAV PCM. El sonido sólo se reproduce al pulsar Reproducir.
- **Perfiles.** Default, Classic, Midnight y Minimal son presets protegidos y duplicables. Los perfiles editables guardan un nombre, tema y preferencias visuales, una instantánea del borrador FastFlags guardado, hasta seis recursos importados y notas. Editar un perfil cambia lo almacenado. Activarlo de nuevo aplica sus valores a la apariencia actual. Ajustar Apariencia después de activarlo cambia las preferencias de la app y deja intacta la instantánea.
- **FastFlags.** Activar un perfil cambia la apariencia y marca la selección local. Para llevar su borrador al editor hay que confirmar «Preparar en FastFlags» y luego guardarlo en el editor si se quiere persistir. La vista «Ver borrador» permite inspeccionar el JSON antes de ese paso. El guardado conserva las reglas y revisiones del motor FastFlags.
- **Respaldos.** Restaurar una copia crea otro perfil y conserva la selección activa. Restablecer un perfil editable conserva su nombre y archiva su configuración anterior si difería. Los respaldos son instantáneas internas. La exportación portátil permite guardar una copia fuera de la biblioteca. Eliminar un perfil activo vuelve a Default.
- **Importación y exportación.** Un perfil importado recibe un identificador local y queda disponible para revisión. Si el nombre coincide con otro, se elige un nombre libre. El archivo exportado incluye notas, borrador y recursos vinculados. Su destino debe ser un archivo nuevo elegido por el usuario.

La biblioteca de recursos sirve para preparación y vista previa. Los recursos revisados del Player están protegidos por la firma del bundle. La compatibilidad documentada de FastFlags tampoco constituye un destino de escritura autorizado en macOS. [Investigación y matriz](CUSTOMIZATION_RESEARCH.md) · [Matriz de FastFlags](FASTFLAGS_COMPATIBILITY.md)

## Contratos y límites

El crate `ferrublox-customization` es responsable de validar, identificar y conservar perfiles y recursos. Swift entrega la raíz privada y valida la decodificación PNG con ImageIO antes de importar. El AppKit controla selectores de archivo y audio. Rust desconoce las ventanas, el Player y su instalación. El paquete usa únicamente recursos originales y las API de macOS.

| Dato | Contrato |
| --- | --- |
| Archivo de perfil | JSON UTF-8 con `schema: 1`, `profile` y `assets`; máximo 16 MiB. El documento es autocontenido, sin rutas, IDs locales de perfil ni estado de selección. |
| Apariencia | Claves `theme`, `accent`, `density`, `reduce_motion`, `bootstrapper`, con valores finitos. |
| Borrador | `fastflags_json` opcional, como texto JSON exacto. El motor valida el contenido con el parser de FastFlags y su límite propio de 1 MiB. |
| Recurso | `id` derivado de tipo y SHA-256, `kind`, `name`, `format`, `size` y `bytes_hex`. Los IDs referenciados deben coincidir con los recursos del documento. |
| PNG | Hasta 1 MiB, cursor hasta 256 × 256 y recurso visual hasta 2048 × 2048. Swift sólo conserva en pantalla la miniatura del recurso seleccionado. |
| WAV | PCM, mono o estéreo, hasta 20 s y 1 MiB. |
| Biblioteca | Hasta 32 perfiles editables, 24 respaldos y 32 recursos importados con 24 MiB de datos en total. Hasta seis recursos por perfil y 4096 bytes de notas. |
| FFI | JSON UTF-8 con máximo de petición de 20 MiB. `ferrublox_customization_request` devuelve un sobre con `ok`, `value` o `error`. El dueño del puntero es Rust y Swift usa `ferrublox_customization_free`. |

Los archivos de biblioteca viven en Application Support, en el dominio propio de FerruBlox. Las operaciones usan bloqueo por almacén, un índice reemplazado atómicamente y archivos de recursos identificados por contenido. Los índices internos señalan referencias y los respaldos impiden eliminar recursos vinculados. Los PNG y WAV se leen con tamaños máximos, se revisan hashes y tamaños al recuperarlos y los destinos de exportación se publican sin reemplazar archivos existentes. [Contrato Windows futuro](PORTING_WINDOWS.md)
