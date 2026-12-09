# Arquitectura e integración · Phase 03

Coordiné la investigación de fuentes y licencias, el motor de estadísticas Rust, los contadores macOS, SwiftUI, la auditoría de seguridad y QA independiente. La identidad firmada de Player y el contador de inicio delimitan cada sesión. Rust transforma los contadores y calcula resúmenes y deltas sin depender de macOS. La persistencia guarda series relativas y metadatos técnicos en el dominio privado de FerruBlox.

Integré grabación bajo demanda, historial con límite, exportaciones explícitas y una comprobación HTTPS acotada. El selector de fuentes y unidades de la interfaz distingue el proceso de Roblox, FerruBlox y el sistema completo. El preflight de lanzamiento y el editor FastFlags siguen disponibles. Los informes de investigación registran las fuentes gráficas candidatas y las limitaciones que mantienen FPS y frametime fuera de esta Alpha.

La instrucción posterior «no abras juegos» detuvo cualquier lanzamiento adicional. Una primera sesión de QA ya estaba abierta al llegar esa instrucción. El cierre de esta fase usa esa evidencia previa y pruebas aisladas del manejo de sesiones. [Metodología](../PERFORMANCE_LAB.md) · [Investigación](../PERFORMANCE_RESEARCH_03.md)
