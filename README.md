# FerruBlox

**Built with Rust. Crafted for Mac.**

FerruBlox es una herramienta nativa para inspeccionar la instalación de Roblox Player en Apple Silicon. Esta primera versión muestra la versión, la arquitectura, el estado del proceso y la firma del cliente. El tema y el idioma se guardan en las preferencias de FerruBlox.

**0.0.1-dev · Día 09 / 30 · poshoDEV**

## Desarrollo

En una Mac Apple Silicon con Xcode, Cargo y Rust, ejecuta `./scripts/test` y después `./scripts/run`. Para generar el bundle ejecuta `./scripts/build`. Para crear un ZIP local ejecuta `./scripts/package`. La aplicación resultante está en `build/FerruBlox.app`.

- [Arquitectura y contratos](docs/ARCHITECTURE.md)
- [Entorno y compatibilidad](docs/COMPATIBILITY.md)
- [Investigación e inventario de upstreams](docs/RESEARCH.md)
- [Identidad e interfaz](docs/DESIGN.md)
- [Pruebas y mediciones](docs/QA.md)
- [Portabilidad futura](docs/PORTING_WINDOWS.md)
- [Roadmap](ROADMAP.md)

## English

FerruBlox is a native, read-only Roblox installation inspector for Apple Silicon Macs. Check Player version, CPU architecture, code signing and running status. Appearance and language settings are stored locally. Build with `./scripts/build` and open with `./scripts/run`.

Independent software by poshoDEV. Roblox and Roblox Studio are trademarks of their respective owners.
