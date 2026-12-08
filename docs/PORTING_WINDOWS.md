# Entrega futura al agente de Windows

Trabaja directamente en la PC Windows una vez que macOS esté completo, estable y verificado. Clona **Perrodevs/ferrublox**. Conserva el nombre FerruBlox, la identidad poshoDEV, la numeración de versiones y la marca que apruebe el titular.

1. Ejecuta `cargo test --workspace --locked` en la PC antes de implementar cambios. Los tests del núcleo usan bytes sintéticos. El lector Mach-O reconoce un formato de archivo únicamente.
2. Toma el contrato semántico de [arquitectura](ARCHITECTURE.md) como referencia. Añade en ese momento el adaptador Windows para descubrir instalaciones, verificar editor y consultar procesos con APIs de Windows. Evalúa por separado los canales de distribución presentes en esa PC.
3. Conserva los estados ausente, desconocido y firma no verificable como resultados explícitos. Un nombre de ejecutable nunca basta para validar al editor. Implementa y prueba la lectura de PE únicamente al comenzar ese port.
4. Usa almacenamiento propio de la app y conserva los valores semánticos de idioma y tema. La ubicación física y los formatos internos pueden ser nativos de cada plataforma.
5. Verifica la experiencia de lanzamiento con el cliente oficial y sus contratos vigentes cuando se autorice esa función. El adaptador de lanzamiento de la fase actual carece de operaciones ejecutables.
6. Ejecuta pruebas reales en PC y añade una matriz de CI cuando exista código Windows. Mantén verdes las pruebas existentes en macOS.

La primera versión comparte el núcleo y documenta contratos de comportamiento. Los tipos específicos de AppKit, Security y SwiftUI viven en la app macOS.
