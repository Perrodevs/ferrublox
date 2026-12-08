# Agente 05 · Seguridad y privacidad

Revisé el código de inspección, el puente C, el almacenamiento de preferencias, los scripts de compilación, los metadatos de dependencias y el flujo de integración de Phase 00.

## Cliente y permisos

El inspector limita las lecturas explícitas de metadatos a 1 MiB, admite nombres simples de ejecutable y comprueba que la ruta resuelta permanezca dentro del bundle. La lectura para identificar arquitectura toma hasta 64 KiB. El puente recibe un préstamo temporal de esos bytes. La versión del motor apunta a una cadena estática. El núcleo Rust trabaja con slices y aritmética comprobada.

Security.framework evalúa el requisito de Roblox para el identificador del cliente, la cadena de Developer ID y el equipo de firma observado. Revisa todas las arquitecturas y el código anidado. El resultado es una comprobación estática en un instante determinado. El estado del proceso procede del identificador declarado por las aplicaciones en ejecución. La identificación criptográfica de un proceso requeriría una comprobación propia.

El código de Phase 00 consulta instalaciones y guarda tema e idioma mediante el dominio de preferencias de FerruBlox. El bundle carece de manejadores de URL registrados, instaladores privilegiados y componentes de actualización. La interfaz ofrece un enlace al repositorio que el usuario puede abrir. La ventana de lanzamiento es una vista previa.

## Dependencias y cadena de compilación

Ejecuté el inventario reproducible de dependencias. Cargo resolvió dos paquetes del workspace y SwiftPM declaró cero paquetes externos. Esta comprobación detecta cambios que requieren revisar procedencia, licencia y avisos de seguridad. El SDK y los compiladores se evalúan por separado del grafo de paquetes.

La acción de checkout está fijada a una revisión oficial. El flujo macOS declara acceso de lectura al contenido, deshabilita la persistencia de las credenciales de checkout y ejecuta pruebas, empaquetado y verificación del checksum. La firma ad hoc permite probar localmente el bundle. Una entrega distribuible deberá revisar binarios y adjuntos finales mediante el flujo de publicación autorizado.

## Licencias y entrega privada

Contrasté los manifiestos con el [inventario de terceros](../THIRD_PARTY.md). Las referencias a upstream se documentan por revisión, sin fragmentos externos declarados en el producto. MIT continúa como propuesta para el código original. Los manifiestos deshabilitan la publicación en el registro de Rust.

Comprobé la conexión de los hooks locales de Git con Privacy Guard y la configuración privada del remoto. La evidencia detallada de privacidad permanece en el entorno local.
