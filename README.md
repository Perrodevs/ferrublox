# FerruBlox

**Built with Rust. Crafted for Mac.**

FerruBlox abre el Roblox Player oficial en Apple Silicon y permite enviarle una experiencia mediante su Place ID. Verifica la firma, la versión y el proceso del cliente. En General, pulsa **Abrir Roblox** o escribe el ID numérico y elige **Abrir experiencia**. Diagnóstico muestra el resultado y permite copiar un informe anonimizado. El tema y el idioma se guardan en las preferencias de FerruBlox.

**0.5.0 Alpha · Día 09 / 30 · poshoDEV**

## Biblioteca e integraciones

Guarda experiencias públicas en favoritos y colecciones por Place ID o enlace de Roblox. Puedes habilitar un historial local que vincula solicitudes con grabaciones de Rendimiento cuando ambas se refieren a la misma instancia del Player. Discord Rich Presence, la barra de menús y las notificaciones son opcionales. [Uso y compatibilidad](docs/INTEGRATIONS.md) · [Investigación](docs/INTEGRATIONS_RESEARCH.md)

## Rendimiento

Performance Lab toma muestras de CPU y memoria del Player verificado y permite grabar, comparar y exportar sesiones locales. Diagnóstico prueba la conexión HTTPS al servicio oficial de versiones. [Metodología](docs/PERFORMANCE_LAB.md) · [Fuentes y licencias](docs/PERFORMANCE_RESEARCH_03.md)

## FastFlags

Prepara borradores, importa y exporta JSON, revisa cambios y restaura respaldos propios de FerruBlox. La escritura real en Roblox Player está bloqueada hasta confirmar una ubicación compatible que preserve su firma.

- [Configuración y almacenamiento](docs/CONFIGURATION.md)
- [Matriz de FastFlags en macOS](docs/FASTFLAGS_COMPATIBILITY.md)
- [Investigación por función y revisión](docs/FASTFLAGS_RESEARCH.md)
- [Conclusiones de Phase 02.1](docs/COMPATIBILITY_021.md)
- [Alternativas de rendimiento](docs/PERFORMANCE_RESEARCH_021.md)

## Personalización

Cinco temas del lanzador, perfiles portátiles y una biblioteca local para previsualizar cursores PNG, imágenes y sonidos WAV. La activación de perfiles cambia la apariencia de FerruBlox. [Motor y formatos](docs/CUSTOMIZATION.md) · [Investigación y compatibilidad](docs/CUSTOMIZATION_RESEARCH.md)

## Desarrollo

En una Mac Apple Silicon con Xcode, Python 3.11+ y Rust 1.89+ con Cargo, ejecuta `./scripts/test` y después `./scripts/run`. Para generar el bundle ejecuta `./scripts/build`. Para crear el DMG y el ZIP locales ejecuta `./scripts/package`. La aplicación resultante está en `build/FerruBlox.app`.

- [Arquitectura y contratos](docs/ARCHITECTURE.md)
- [Entorno y compatibilidad](docs/COMPATIBILITY.md)
- [Investigación e inventario de upstreams](docs/RESEARCH-01.md)
- [Identidad e interfaz](docs/DESIGN.md)
- [QA de 0.5.0](docs/QA_05.md) · [Memoria y arranque de 0.5.0](docs/PERFORMANCE_05.md)
- [QA de 0.4.0](docs/QA-04.md) · [Rendimiento de 0.4.0](docs/PERFORMANCE_04.md)
- [QA de 0.3.1](docs/QA-031.md) · [Memoria y arranque](docs/PERFORMANCE_031.md)
- [Pruebas y mediciones de 0.3.0](docs/QA-03.md)
- [Pruebas de 0.2.1](docs/QA-021.md)
- [Pruebas y mediciones de 0.2.0](docs/QA-02.md)
- [Portabilidad futura](docs/PORTING_WINDOWS.md)
- [Roadmap](ROADMAP.md)

## English

FerruBlox is a native launcher for the official Roblox Player on Apple Silicon Macs. Open Player or enter a numeric Place ID to send an experience to its verified installation. Check Player version, CPU architecture, code signing and running status. Appearance and language settings are stored locally. Build with `./scripts/build` and open with `./scripts/run`.

Independent software by poshoDEV. Roblox and Roblox Studio are trademarks of their respective owners.
