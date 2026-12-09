# Motor de configuración · 0.2.0 Alpha

FastFlags permite preparar y revisar configuraciones de Player como documentos locales. El catálogo comparte un solo recurso JSON versionado entre Rust y las interfaces. La lista de Roblox acredita elegibilidad por nombre. La [matriz de macOS](FASTFLAGS_COMPATIBILITY.md) distingue esa política de ubicación, reconocimiento y efecto en un equipo concreto.

## Flujo

1. Selecciona una entrada y revisa tipo, fuente, compatibilidad y evidencia. El editor visual prepara valores de las entradas experimentales del catálogo. El editor JSON conserva claves que la app desconoce.
2. Importar carga un JSON en el editor sin reemplazar el borrador guardado. La vista previa compara por clave y distingue altas, bajas y cambios. El motor valida tanto el documento como los tipos conocidos.
3. Guardar actualiza el borrador de FerruBlox. Su predecesor se conserva como respaldo. Exportar pide un archivo nuevo y publica una copia JSON completa.
4. Restaurar recupera una revisión local por ID después de comprobar su integridad. La restauración conserva una copia de la revisión que desplaza.
5. Antes de abrir Roblox, FerruBlox valida sus datos pendientes y avisa de borradores o discrepancias. El usuario puede continuar con la apertura normal.

La interfaz distingue selección, guardado local, escritura en Player, reconocimiento y efecto físico. Los tres últimos estados se basan en evidencia independiente. En esta Alpha la escritura al cliente está bloqueada y el reconocimiento y efecto quedan pendientes de prueba física.

## Contrato entre plataforma y motor

El adaptador macOS resuelve Application Support en el dominio del usuario. El motor recibe la raíz de configuración propia de FerruBlox y sólo administra sus nombres internos. Abrir y guardar fuera del almacén requiere una selección explícita de archivo. El adaptador bloquea exportaciones a bundles, carpetas de Roblox y al almacén de FerruBlox. El motor trabaja con bytes UTF-8 y un objeto JSON, verifica tipos conocidos y conserva valores desconocidos.

La ABI de configuración usa peticiones y respuestas JSON por longitud. La plataforma presta el búfer de entrada y copia la respuesta antes de llamar a la función de liberación de Rust. Una respuesta de error contiene un código estable para traducir en Swift. El catálogo, la validación y la comparación se pueden usar sin abrir un almacén.

La lectura devuelve un ID de revisión derivado de los bytes exactos. Guardar, respaldar y restaurar exigen la revisión esperada. Un cambio externo se resuelve en la interfaz después de revisar la base y el borrador. Los respaldos contienen copia de datos y metadatos de integridad. El lanzador conserva el identificador que aceptó el usuario para detectar cambios incluso después de reiniciar. No accede a logs de Roblox ni a datos de cuenta.

Para recuperar un borrador UTF-8 con JSON dañado, corrige el editor y guarda, o restaura un respaldo válido. Si el borrador supera 1 MiB o no se puede leer como UTF-8, mueve `draft.json` a un lugar privado fuera de la raíz de configuración, recarga el editor y restaura desde el historial. Esto conserva el archivo original para una revisión posterior. El bloqueo coordina a instancias de FerruBlox. Un editor externo que ignore el bloqueo puede intervenir después de la última verificación de revisión.
