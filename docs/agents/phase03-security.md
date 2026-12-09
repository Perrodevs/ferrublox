# Seguridad y privacidad · Performance Lab

## Contadores y grabaciones

El proveedor lee contadores del proceso de FerruBlox y evalúa el único candidato visible con el identificador de Player. Antes de publicar una muestra de Roblox comprueba el editor del proceso y compara la identidad temporal del PID a ambos lados de la verificación. Usa contadores acumulados de CPU y memoria residente de macOS. La FFI recibe PID y tiempo de creación para detectar un proceso sustituido. Las muestras guardadas contienen tiempos relativos y excluyen estos identificadores, rutas de instalación, argumentos de proceso y contenido de memoria del juego.

El monitor funciona mientras el panel está visible o existe una grabación iniciada por el usuario. El historial se escribe al guardar. El JSON exportado incluye el título y las notas introducidos, la fecha, las versiones de Player y macOS, el intervalo, las series y sus resúmenes. El CSV contiene tiempos relativos, mediciones y estados térmicos y de presión de memoria. Los campos textuales del CSV usan un vocabulario cerrado para que un valor imprevisto termine en «unknown».

## Almacenamiento y ABI

La primera compilación de prueba generó archivos de sesión con modo 0644. La corrección abre un temporal 0600, sincroniza su contenido y lo publica mediante reemplazo atómico en el directorio privado. Los archivos del historial se leen con O_NOFOLLOW y acotación de tamaño sobre el descriptor abierto. Al hallar un registro dañado, la lectura conserva las sesiones válidas y devuelve el recuento de registros ilegibles. Las exportaciones se guardan en un archivo nuevo elegido por el usuario, con protección de rutas reservadas. La fase usa un máximo de 20 sesiones locales, 1800 muestras por grabación y 2 MiB por archivo.

El puente de rendimiento comprueba longitud y puntero antes de prestar la entrada al motor. El límite de petición es de 4 MiB. Swift copia los bytes de la respuesta y devuelve el puntero original una vez a Rust. Pasaron las cinco pruebas del motor de rendimiento y las cinco de la crate FFI.

## Solicitud de conectividad

Revisé el controlador y la construcción de la petición. Una acción explícita inicia HEAD sobre HTTPS en el servicio público de versiones MacPlayer de Roblox. Usa sesión efímera, rechaza redirecciones y deshabilita cookies, almacenamiento de credenciales y caché. La petición tiene un destino fijo, sin cuerpo ni parámetros de telemetría. El servidor recibe la conexión desde la dirección IP de salida y las cabeceras HTTP normales. Los resultados locales contienen duración, tiempo DNS cuando existe, estado HTTP o categoría de fallo. La interfaz limita la repetición y distingue la latencia de ese servicio del ping de juego. El enlace de estado abre la página oficial mediante una acción independiente.

La revisión del payload fue estática. Las pruebas automatizadas usaron un proceso de prueba, datos simulados y carpetas temporales. La comprobación física de la interfaz y del cliente corresponde a QA.

En la repetición final pasaron nueve XCTest aislados de la interfaz. La prueba adicional confirmó permisos 0700/0600, recuperación de una sesión válida junto a dos registros ilegibles (un enlace y un archivo dañado) y normalización de estados imprevistos del CSV. También comprobé que una sesión recién guardada se puede recargar, renombrar y eliminar tras corregir la comparación del nombre UUID del archivo.
