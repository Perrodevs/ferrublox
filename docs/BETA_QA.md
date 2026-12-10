# QA de FerruBlox v1.0.0-beta.1

La candidata conserva el código funcional de v0.6.1 Alpha. Los cambios ejecutables de esta fase se concentran en exponer una versión coherente y construir y auditar sus contenedores con la licencia y avisos. La Mac física de prueba es Apple Silicon con macOS 27.0. La compilación apunta a macOS 13 ARM64.

## Instalación y app nativa

| Control | Alcance |
| --- | --- |
| Montaje, extracción y copia | Se montó el DMG en solo lectura y sin ejecución y se extrajo el ZIP. Sus apps se copiaron a directorios desechables y coincidieron byte a byte con el build, incluida la licencia original y los avisos de dependencias. |
| Firma, integridad y arquitectura | Firma ad hoc estricta, cuatro campos de identidad y versión, target macOS 13 y arquitectura ARM64 comprobados. SHA-256 de ambos contenedores auditado junto al manifiesto. |
| Primera apertura local | Una copia de QA de la app extraída del ZIP usó un identificador propio, firma ad hoc y preferencias y directorio de datos nuevos. Se observaron General, Acerca de con la versión beta y Biblioteca vacía, sin despachar Roblox. |
| Persistencia y retirada | Tras elegir Claro, salir y reabrir, FerruBlox conservó el tema. La simulación por operaciones de archivos movió el bundle instalado fuera de la carpeta Aplicaciones aislada. Se conservó el directorio de datos de prueba. |
| Gatekeeper y Mac limpia | `syspolicy_check distribution` señaló la firma ad hoc y la ausencia de ticket. No hubo descarga pública con cuarentena ni arranque de esa descarga en una Mac distinta y limpia. Se conservaron las protecciones del sistema. |

La firma y los SHA-256 de Roblox Player e Info.plist coincidieron con el control anterior. Roblox y los juegos quedaron fuera del ensayo. Las ocho capturas de los README se tomaron de la validación interactiva de 0.6.1 y muestran tanto tema claro como oscuro. Las dos del lanzador son de vistas previas con datos de ejemplo. [QA visual completo](QA_061.md) · [Guía de instalación](INSTALLATION.md)

## Licencias y selección de evidencia

El inventario fija 21 crates y SwiftPM carece de dependencias externas. Se cotejaron los textos MIT de los crates con los avisos de la app y se conservó la licencia Unicode 3.0 donde corresponde. Se revisaron las fuentes originales de marca y catálogo, las capturas y las referencias a upstreams. No surgió una incompatibilidad para el texto MIT propuesto para el código original. Los avisos siguen aplicando a las dependencias. [Avisos](../THIRD_PARTY_NOTICES.md) · [Procedencia](THIRD_PARTY.md)

La selección pública preparada evita portadas de experiencias, cuentas, rutas privadas y pantallas de diagnóstico con rutas locales. Los logs y demás evidencias de este ensayo se mantienen fuera de Git. [Privacidad](../PRIVACY.md) · [Plan de publicación](BETA_RELEASE_PLAN.md)
