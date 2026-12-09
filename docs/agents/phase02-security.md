# Seguridad y privacidad · Phase 02

## Archivos, destino y autorización

El adaptador macOS obtiene Application Support del dominio del usuario. Rust exige una raíz absoluta con el sufijo de FerruBlox, rechaza componentes ascendentes y comprueba la raíz resuelta antes de crear el almacén. Durante la revisión se unificaron las comparaciones de componentes protegidos sin distinguir mayúsculas. El motor trabaja con nombres internos fijos para el borrador y los respaldos. Un ID de restauración sigue una gramática cerrada. Las nuevas carpetas de datos se crean con modo 0700 y los archivos con 0600 en este Mac.

La exportación necesita una selección explícita. Comprueba el directorio resuelto, excluye los bundles, las carpetas reservadas de Roblox y el almacén propio. Ancla las operaciones al descriptor del directorio seleccionado. Crea un temporal, sincroniza sus datos y publica mediante un enlace exclusivo que falla si el destino ya existe. El lanzador consulta el borrador. El producto carece de una operación para aplicarlo a Player. Esta revisión usó archivos temporales, sin escribir ajustes del cliente ni tocar datos de cuenta.

## Concurrencia y recuperación

La revisión del borrador se calcula con SHA-256 de los bytes originales. Guardar comprueba la revisión, prepara el documento validado, respalda el anterior y vuelve a comprobar la revisión antes del reemplazo atómico. Todos los escritores que usan el motor comparten un bloqueo. Frente a un programa externo que ignore el bloqueo, la segunda lectura detecta cambios observables hasta ese instante. Persiste una ventana entre esa comprobación y el reemplazo. El historial permite recuperar los bytes que el motor llegó a respaldar.

Los respaldos se comprueban por ID, huella e integridad JSON antes de restaurarlos. Las pruebas cubrieron un respaldo alterado o eliminado, una revisión antigua, borrador malformado, permisos denegados, destinos enlazados, bloqueo ocupado y temporales abandonados. Una recuperación válida crea un respaldo del estado que desplaza. Un borrador UTF-8 con sintaxis rota y dentro del límite admite recuperación tras revisar su nueva huella.

Si un borrador externo contiene bytes no UTF-8 o supera 1 MiB, su lectura falla y la interfaz carece de una revisión utilizable. Para recuperar un respaldo anterior, cierra FerruBlox, mueve únicamente el archivo draft.json a un lugar privado, conserva la carpeta backups, vuelve a abrir el gestor y selecciona la revisión que deseas restaurar. Así se conservan los bytes originales para revisión.

## FFI y pruebas

El núcleo de configuración prohíbe código unsafe. La ABI C acepta una petición UTF-8 prestada y comprueba el límite antes de crear la vista de memoria. Swift copia la respuesta y libera una sola vez el puntero original mediante defer. Las 11 pruebas del motor y tres XCTest del puente y exportación pasaron en este Mac. Una sonda C compilada con AddressSanitizer repitió mil ciclos reales de petición y liberación, y verificó entrada nula, longitud fuera de rango y liberación nula.

## Dependencias

Verifiqué las 21 versiones, fuentes, sumas y expresiones de licencia de Cargo.lock. SwiftPM declara cero paquetes externos. Comparé los textos MIT de los 21 paquetes resueltos y el aviso Unicode adicional de unicode-ident con el recurso de avisos incluido en la compilación. Coinciden. La consulta del 8 de diciembre de 2026 mediante scripts/audit --advisories devolvió cero avisos de OSV para esas versiones. El resultado refleja la base de avisos consultada en esa fecha. [Inventario](../DEPENDENCIES.json) · [Avisos distribuidos](../CRATES_LICENSES.txt)
