# Auditoría de privacidad de distribución · Phase 06

El repositorio permanece privado. Los hooks de poshoDEV Privacy Guard verificaron los commits y su sincronización con la identidad pública. La auditoría independiente recorrió el historial alcanzable del control, aplicó los patrones locales sobre blobs, commits y tags y revisó las secciones de metadatos de los recursos gráficos rastreados. Gitleaks no reportó coincidencias en el historial revisado. Las trazas, impresiones de proceso, rutas de ensayo, expedientes del sistema y evidencias de ejecuciones se guardan fuera de los archivos rastreados.

| Entregable | Control |
| --- | --- |
| Código, documentos y recursos | Hooks y revisión de identidad, contenido, rutas privadas, metadatos y licencias. |
| ZIP y manifiesto SHA-256 | Pasaron `poshodev-privacy-guard release` en modo de escaneo. |
| DMG local | El perfil de DMG instalado de Privacy Guard corresponde a DiskScope y rechazó el paquete FerruBlox. El DMG de FerruBlox se verificó por separado en un montaje de solo lectura con ejecución, dispositivos y setuid desactivados. El análisis incluyó la imagen comprimida, sus sectores en formato de lectura, los nombres, los bytes y atributos de archivos montados. El bundle coincidió byte a byte con el que pasó el escaneo del ZIP. |
| Capturas | Esta fase no generó capturas reales debido al bloqueo reportado por la herramienta de escritorio. No hay capturas nuevas que se envíen al público. |

La prueba independiente confirmó que el único ejecutable de la aplicación enlaza frameworks y bibliotecas del sistema. El paquete contiene el icono Pliegue y avisos de terceros. Los perfiles de prueba, las imágenes consultadas, las preferencias, los informes de inspección y el material de cuentas no se empaquetan.

Una futura publicación que incluya un DMG necesita un perfil admitido para FerruBlox en el flujo autorizado de Privacy Guard. La inspección local no concede permiso de publicación ni sustituye ese flujo.

[QA independiente](QA_06_INDEPENDENT.md) · [Privacidad del producto](../PRIVACY.md) · [Preparación para beta](RELEASE_READINESS_06.md)
