# Agente 00 · Arquitectura e integración

Coordiné seis subagentes independientes con propiedad delimitada de archivos. Investigación se encargó de upstreams y licencias. Rust implementó el núcleo y el puente C. macOS implementó detección y pruebas del adaptador. UI/UX creó SwiftUI y los controles bilingües. Seguridad revisó código, dependencias y empaquetado. QA se encargó de la verificación física. Cada informe se conserva en este directorio.

Integré los cambios en el repositorio privado con commits por hito. El contrato mantiene los servicios de Apple en Swift y el analizador binario en Rust sin dependencias externas. El mismo repositorio incluye la guía para el futuro agente de Windows.

Preparé tres identidades y tres maquetas para revisión. El bundle usa un icono provisional. La auditoría de integración detectó referencias de depuración del enlazador a rutas de compilación y el riesgo de arrastrar archivos de un bundle anterior. La compilación arma cada bundle desde cero, elimina esas referencias y lo firma después. El ZIP local pasó el escaneo de Privacy Guard.

Los resultados observados, sus límites y el método de medición se encuentran en [QA](../QA.md).
