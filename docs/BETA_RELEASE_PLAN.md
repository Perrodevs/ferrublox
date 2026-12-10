# Plan de publicación de FerruBlox v1.0.0-beta.1

**Clasificación de la candidata: READY WITH LIMITATIONS para una beta comunitaria ad hoc.** Los contenedores y el código pueden revisarse en privado. La primera apertura de una descarga pública en una Mac limpia sigue pendiente y el paquete carece de notarización. La distribución notarizada queda **NOT READY**. Discord se conserva experimental, sin publicación probada ni detección de cambios de experiencia. [QA de la candidata](BETA_QA.md) · [Decisión de distribución](COMMUNITY_BETA_061.md)

## Metadatos propuestos de GitHub

- Identidad pública: **poshoDEV**, organización **Perrodevs**, Git **218719825+Perrodevs@users.noreply.github.com**. [Repositorio](https://github.com/Perrodevs/ferrublox)
- Description: A lightweight native Roblox bootstrapper and companion for macOS, powered by Rust and SwiftUI.
- Topics: `roblox`, `roblox-bootstrapper`, `macos`, `apple-silicon`, `rust`, `swift`, `swiftui`, `fastflags`, `roblox-launcher`, `performance-monitoring`, `native-app`, `open-source`, `roblox-macos`.
- Título de prerelease: **FerruBlox v1.0.0-beta.1 — First Community Beta**.

## Preparación privada

1. Confirmar el commit exacto, el CI del mismo commit y el árbol limpio. Compilar y probar desde un clon fresco autorizado. Confirmar los avisos, la licencia MIT propuesta, y que build, About y nombre de los paquetes identifican `1.0.0-beta.1`.
2. Solicitar a GitHub los ZIP y TAR de fuente por commit mediante acceso privado. Compararlos con el árbol Git y escanearlos, junto con todo el historial alcanzable, la selección de capturas, los adjuntos finales y las notas. Mantener fuera la evidencia de QA sin preparar. [Archivos fuente de GitHub](https://docs.github.com/en/rest/repos/contents#download-a-repository-archive-zip)
3. Conservar el DMG, el ZIP, el manifiesto de dos huellas y las notas de release auditadas. Verificar el perfil FerruBlox de Privacy Guard y los avisos de Gatekeeper. Obtener aprobación explícita antes de cambiar la visibilidad, aplicar la descripción y topics, crear un tag remoto o publicar la release.

## Después de recibir aprobación explícita

1. Confirmar alcance de distribución y huellas finales. Aplicar los metadatos autorizados, crear el tag `v1.0.0-beta.1` sobre el commit aprobado y comprobar que GitHub resuelve el tag al mismo commit. Registrar la release como **prerelease** mediante poshoDEV Privacy Guard, con el DMG, el ZIP, el manifiesto y el borrador final. [Releases de GitHub](https://docs.github.com/en/repositories/releasing-projects-on-github/about-releases)
2. Desde una sesión sin credenciales, verificar el acceso esperado al repositorio, al tag, a la prerelease y a sus archivos de fuente generados. Comparar el árbol del tag con lo aprobado y confirmar que `LICENSE`, los avisos y las capturas del README están presentes.
3. Descargar los tres adjuntos como probador anónimo y comparar sus SHA-256 con los aprobados. Verificar ambas firmas y el contenido montado/extraído justo como se entregó. Ensayar la apertura de una descarga real en una Mac Apple Silicon limpia con la política habitual y registrar la advertencia exacta, la opción individual que ofrezca Apple, persistencia y retirada.
4. Si la descarga, sus hashes o presentación difieren, detener la difusión del enlace y corregir mediante el flujo autorizado. El acompañamiento de Discord y el port a Windows quedan sujetos a su propia evidencia y alcance. [Gatekeeper](https://support.apple.com/en-us/102445) · [Windows](PORTING_WINDOWS.md)
