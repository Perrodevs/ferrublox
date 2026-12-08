# Agente 02 · Rust Core

El motor interpreta la arquitectura declarada en los primeros 64 KiB de un ejecutable. El workspace contiene dos crates originales. `ferrublox-core` recibe bytes y devuelve una máscara numérica. Sus pruebas usan datos en memoria y pueden ejecutarse en cualquier sistema compatible con Rust. `ferrublox-ffi` expone el motor como biblioteca estática al módulo C que importa Swift. El árbol de Cargo contiene únicamente estos dos paquetes locales.

El contrato se encuentra en [ferrublox.h](../../crates/ferrublox-ffi/include/ferrublox.h). La versión es una cadena inmutable propiedad de la biblioteca. La función de arquitectura recibe un búfer prestado durante la llamada y no conserva referencias. Un formato desconocido, una tabla incompleta o una entrada nula devuelven cero. Cada arquitectura reconocida activa un bit, incluidos los ejecutables universales que declaran varias familias. La comprobación criptográfica corresponde al adaptador de plataforma. Las estructuras binarias se contrastaron con los encabezados del SDK de macOS y la especificación pública de Apple. [Formato universal de Mach-O](https://github.com/apple-oss-distributions/xnu/blob/main/EXTERNAL_HEADERS/mach-o/fat.h)

## Verificación local del 8 de diciembre de 2026

- Rust y Cargo 1.100.0. Formato y Clippy con advertencias tratadas como errores pasaron.
- Seis pruebas unitarias pasaron. Cubren ambas anchuras de cabecera, ambos órdenes de bytes, familias combinadas, tablas truncadas, límites, recuentos inválidos y el contrato de punteros de la ABI.
- Cargo produjo una biblioteca estática `arm64` en modo release con el lockfile existente y acceso a red desactivado.
- Una sonda independiente compilada con `swiftc` importó el módulo C y obtuvo la versión `0.0.1-dev`. Para el cliente Roblox instalado obtuvo `1` (`arm64`), confirmado con `lipo -archs`. Un ejecutable universal del sistema devolvió `3` (Intel y Apple Silicon), coincidente con las familias reportadas por `lipo`.
- La máscara distingue familias de CPU. Los subtipos como `arm64e` se agrupan con `arm64`.
