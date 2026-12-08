# Agente 05 · Seguridad de Phase 01

## Apertura y procedencia

Revisé la ruta completa desde la entrada de SwiftUI hasta Launch Services. La FFI entrega a Swift un entero positivo o cero. Solo un entero válido puede convertirse en el Place ID de la URL que construye FerruBlox. La entrada no se interpreta como protocolo, comando ni ticket. El lanzador selecciona una instalación por el requisito de Developer ID de Roblox y pasa su URL de bundle explícita a NSWorkspace. Desactiva la sustitución de la aplicación en ejecución y la creación intencional de otra instancia.

La aplicación comprueba el código dinámico de los procesos observados frente al mismo requisito, consulta la ruta asociada al objeto de código y distingue la aplicación regular de su auxiliar. La verificación estática y la apertura son llamadas distintas. Un cambio de archivos entre ambas, por ejemplo durante una actualización oficial, requiere comprobar de nuevo el resultado. La confirmación del proceso informa de su identidad y presencia. La carga de una experiencia requiere observación independiente dentro de Roblox.

Ejecuté cuatro pruebas dirigidas del parser Rust y su ABI y siete pruebas Swift del lanzador en aislamiento. Se cubrieron entrada inválida, instalación ausente o de otro editor, proceso sin verificar, operación superpuesta, cancelación antes de entregar la petición, error y reintento. Las siete pruebas usaron un adaptador de sistema simulado.

## Informe copiable

La copia es una acción explícita del usuario. La aplicación escribe texto en el portapapeles general de macOS. Una prueba temporal independiente ejecutó el generador real, en español y en inglés, con metadatos ficticios que incluían marcadores privados en ruta, nombre, build y versión. La salida conservó la versión numérica oficial, descartó el valor numérico del editor sin verificar y omitió los marcadores, incluso un salto de línea en una versión que aparentaba ser oficial. El código revisado conserva el PID para la vista local y excluye PID, rutas, Place ID, URL de lanzamiento y detalles crudos de errores del informe. La comprobación de conectividad consulta NWPathMonitor.

## Paquetes locales

Validé los dos SHA-256 de la Alpha. Monté el DMG local en modo de solo lectura con ejecución, dispositivos y bits de privilegio deshabilitados. El volumen contenía únicamente FerruBlox.app. Comparé los cuatro archivos del bundle entre el ZIP, el DMG y la compilación local, incluida la firma. Los contenidos coincidieron. El único ejecutable del ZIP es ARM64, con modo 0755. Los archivos de recursos tienen modo 0644. El bundle pasó la verificación estricta de firma ad hoc y carece de entitlements declarados. Este ensayo cubre integridad local. Una futura distribución requerirá su propia revisión y autorización.

El inventario de dependencias pasó con dos crates del workspace y cero paquetes Swift externos. La [revisión de upstream](../RESEARCH-01.md) documenta los símbolos consultados y las decisiones de implementación. No se declaran fragmentos externos incorporados. Las pruebas de esta auditoría se hicieron sin abrir Roblox ni interactuar con la cuenta.
