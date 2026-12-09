# FerruBlox

**Built with Rust. Crafted for Mac.** · [English](README.md)

FerruBlox es un lanzador nativo de Apple Silicon para el Roblox Player oficial. Comprueba la firma y la versión de la instalación y puede entregarle una solicitud de experiencia pública por Place ID. La biblioteca guarda favoritos y colecciones en la Mac, y Rendimiento permite grabar y comparar el consumo de CPU y memoria del proceso verificado.

**0.6.0 Alpha** es una candidata privada para la beta. El DMG y el ZIP de evaluación local llevan firma ad hoc y carecen de notarización de Apple.

## Funciones y alcance

- **Biblioteca.** Agrega un Place ID o un enlace oficial, organiza favoritos y consulta el nombre, creador y portada públicos. Los datos de texto guardados siguen disponibles sin conexión.
- **Rendimiento.** Graba, compara y exporta métricas locales de CPU y memoria. El historial optativo distingue una solicitud de lanzamiento de la verificación de un proceso.
- **FastFlags y Personalización.** Prepara y exporta borradores, restaura respaldos, elige uno de los cinco temas del lanzador y previsualiza recursos PNG o WAV. Los borradores y recursos permanecen fuera del cliente oficial.
- **Integraciones.** La barra de menús, los avisos locales y Discord se activan por separado. La publicación real en Discord sigue pendiente. FerruBlox utiliza un estado genérico del Player verificado mientras la experiencia activa siga sin confirmar.

[Instalación](docs/INSTALLATION.md) · [Desinstalación](docs/UNINSTALLATION.md) · [Preguntas frecuentes y limitaciones](docs/FAQ.md) · [Compatibilidad](COMPATIBILITY.md) · [Matriz de funcionalidades](docs/FEATURE_MATRIX_06.md)

## Desarrollo

En una Mac Apple Silicon con Xcode, Rust/Cargo 1.89 o posterior y Python 3.11 o posterior, ejecuta `./scripts/test`, `./scripts/build`, `./scripts/package` y `./scripts/verify-package`. El bundle queda en `build/FerruBlox.app`, y el DMG, el ZIP y sus sumas SHA-256 en `dist/`.

[Historial de cambios](CHANGELOG.md) · [Seguridad](SECURITY.md) · [Privacidad](PRIVACY.md) · [Contribuciones](CONTRIBUTING.md) · [Avisos de terceros](THIRD_PARTY_NOTICES.md) · [Port a Windows](docs/PORTING_WINDOWS.md) · [Preparación para la beta](docs/RELEASE_READINESS_06.md)

FerruBlox es un proyecto independiente de poshoDEV. Roblox y Roblox Studio son marcas de sus respectivos titulares.
