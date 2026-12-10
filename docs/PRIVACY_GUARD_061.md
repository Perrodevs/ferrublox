# Auditoría DMG y Privacy Guard · FerruBlox 0.6.1 Alpha

El perfil de FerruBlox se integró en el comando local de poshoDEV Privacy Guard y conserva los hooks de identidad y contenido. El perfil instalado de DiskScope sigue con su verificador propio. La función de FerruBlox está versionada en [el script de auditoría](../scripts/privacy_guard_ferrublox.py).

El perfil exige un DMG y un ZIP oficiales de la misma versión Alpha ARM64, vinculados por un manifiesto SHA-256 de dos entradas. La ejecución verifica la geometría y sumas del contenedor UDZO, exige una partición HFS+ y valida los metadatos. Monta el volumen en solo lectura con `noexec,nodev,nosuid,nobrowse`. Lee los sectores expandidos, aplica filtros de privacidad y escaneo de secretos a bytes y cadenas, limita tamaños y revisa metadatos y atributos. El árbol exacto del volumen coincide con el ZIP. Los cinco archivos coinciden individualmente por SHA-256. Se verifica además el ID de bundle, versión, icono, mínimo de macOS, arquitectura y firma estricta.

En modo de revisión local se validaron el DMG, el ZIP y el manifiesto de **0.6.1 Alpha**. Cuatro pruebas automatizadas cubren el árbol del ZIP, entradas adicionales, duplicadas y relativas, symlinks y manifiestos incoherentes. En la versión instalada se comprobó el rechazo de un ZIP cuyo recurso modificado ya tenía otro SHA-256 válido en el manifiesto, de un DMG sin su ZIP y del perfil de FerruBlox para otro repositorio. El paquete de capturas también pasó revisión de Privacy Guard. [Pruebas del perfil](../scripts/tests/test_privacy_guard_ferrublox.py)

Se volvió a recorrer el historial Git alcanzable con Gitleaks y los filtros de Privacy Guard. Los informes, capturas y copias del guard anterior permanecen en áreas locales privadas. La auditoría no envió archivos a GitHub Releases ni cambió la visibilidad del repositorio.

Comando para reproducir el escaneo de estos adjuntos en la Mac con el perfil instalado:

```sh
poshodev-privacy-guard release --repo Perrodevs/ferrublox \
  dist/FerruBlox-0.6.1-alpha-arm64.dmg \
  dist/FerruBlox-0.6.1-alpha-arm64.zip dist/SHA256SUMS.txt
```
