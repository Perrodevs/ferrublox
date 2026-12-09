# Configuration Engine · Phase 02

El agente implementó el crate portable `ferrublox-config` y la ABI C. El motor valida documentos de hasta 1 MiB, rechaza claves duplicadas y anidamiento excesivo, conserva los valores desconocidos y compara números sin redondearlos a punto flotante. La revisión SHA-256 identifica los bytes exactos del borrador.

Guardar y restaurar requieren la revisión esperada y conservan el contenido anterior en un respaldo antes de reemplazarlo. Se preparan archivos temporales en el mismo directorio, se sincronizan y se renombran. La restauración valida la huella y el documento. El almacenamiento admite recuperar un borrador UTF-8 dañado sin perder sus bytes originales. Si el archivo supera el límite o contiene bytes ajenos a UTF-8, deja su contenido en disco.

Se verificaron 21 pruebas Rust del workspace, incluyendo 11 del motor nuevo. El informe se consolidó en integración a partir del código, las pruebas y los resultados comunicados por el agente.
