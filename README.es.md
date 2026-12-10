# <img src="assets/branding/pliegue.svg" width="40" alt="Pliegue"> FerruBlox

Lanzador ligero y aplicación complementaria de Roblox para macOS, con Rust y SwiftUI nativo.

[English](README.md) · [Instalación](docs/INSTALLATION.md) · [Compatibilidad](COMPATIBILITY.md)

![Panel General de FerruBlox en oscuro, con la instalación de Roblox Player verificada](assets/screenshots/general.jpg)

## Funciones

- **Lanzador y Diagnóstico** inspeccionan el cliente instalado y su editor. Puedes abrir Roblox Player o entregarle un Place ID público. El lanzamiento real se verificó en una Alpha anterior. Las pruebas de esta candidata se hicieron sin abrir Roblox.
- **Biblioteca** guarda favoritos, colecciones, un historial optativo de solicitudes y fichas públicas en caché local.
- **Rendimiento** registra y compara CPU y memoria residente disponibles, con contexto del sistema. FPS y tiempo de fotograma siguen sin estar disponibles.
- **FastFlags** edita, valida, guarda y exporta borradores locales con respaldos. La aplicación directa al cliente actual permanece bloqueada.
- **Personalización** incluye cinco estilos del lanzador de FerruBlox, perfiles portátiles y vistas previas PNG/WAV. Los cambios visuales y de sonido dentro del juego siguen sin verificarse.
- **Integraciones** ofrece barra de menús y avisos nativos opcionales. Discord Rich Presence es experimental y viene desactivado. La detección automática de cambios de experiencia sigue pendiente.

[Biblioteca](assets/screenshots/library.jpg) · [Rendimiento](assets/screenshots/performance.jpg) · [FastFlags](assets/screenshots/fastflags.jpg) · [Personalización](assets/screenshots/customization.jpg) · [Integraciones](assets/screenshots/integrations.jpg) · Vistas previas del lanzador [Classic](assets/screenshots/launcher-classic.jpg) y [Midnight](assets/screenshots/launcher-midnight.jpg)

Las capturas corresponden al recorrido visual anterior. Las vistas previas del lanzador usan estados de ejemplo.

## Requisitos e instalación

FerruBlox apunta a **Apple Silicon con macOS 13 o posterior**. macOS 13 es el mínimo declarado y compilado. La prueba física se hizo en Apple Silicon con macOS 27. Windows queda en la hoja de ruta. [Matriz de compatibilidad](COMPATIBILITY.md)

Para la beta comunitaria, verifica el DMG o ZIP ARM64 con el manifiesto SHA-256 y copia FerruBlox a Aplicaciones. La beta lleva firma ad hoc y carece de notarización de Apple. Gatekeeper puede bloquear la primera apertura de una descarga. La guía describe las opciones oficiales de Apple y la compilación local. [Instalación](docs/INSTALLATION.md) · [Desinstalación](docs/UNINSTALLATION.md) · [Limitaciones](docs/FAQ.md)

## Compilar desde código fuente

Usa Xcode, Rust y Cargo 1.89 o posterior y Python 3.11 o posterior en una Mac Apple Silicon.

```sh
./scripts/test
./scripts/build
./scripts/package
./scripts/verify-package
```

SwiftUI implementa la interfaz y los adaptadores de macOS. Rust se ocupa del análisis de entradas, FastFlags, perfiles, catálogo y métricas mediante una ABI C. El bundle queda en `build/`; los paquetes y sus sumas, en `dist/`. [Arquitectura](docs/ARCHITECTURE.md) · [Port futuro a Windows](docs/PORTING_WINDOWS.md) · [Contribuir](CONTRIBUTING.md)

## Licencia y créditos

El código original de FerruBlox usa la licencia [MIT](LICENSE). Las dependencias, recursos y referencias conservan los avisos que les corresponden. FerruBlox es un proyecto de **poshoDEV** independiente de Roblox, Discord, Corestrap y AppleBlox. [Avisos de terceros](THIRD_PARTY_NOTICES.md) · [Seguridad](SECURITY.md) · [Privacidad](PRIVACY.md) · [Historial](CHANGELOG.md)
