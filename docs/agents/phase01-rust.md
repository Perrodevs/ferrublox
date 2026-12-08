# Agente 02 · Rust Core · Phase 01

El motor `0.1.0-alpha` valida el ID público que introduce el usuario antes de entregar un lanzamiento a macOS. El parser portable acepta entre 1 y 19 dígitos ASCII cuyo valor numérico cae entre 1 y 9223372036854775807. Los ceros iniciales cuentan para el límite de longitud y se eliminan al devolver el número. Por ejemplo, `000125` produce `125`. La validación es local y comprueba la sintaxis del ID. La disponibilidad de ese lugar en Roblox se resuelve durante el lanzamiento.

El módulo C expone `uint64_t ferrublox_place_id(const uint8_t *bytes, size_t len)`. El llamador presta memoria de solo lectura durante la llamada. Puede usar un búfer sin terminador NUL. Un puntero nulo, una longitud fuera de rango o una entrada inválida devuelven cero. No se conserva el texto y el resultado numérico es el único dato necesario para formar el destino. [Contrato C](../../crates/ferrublox-ffi/include/ferrublox.h)

## Verificación

Pasaron las diez pruebas del workspace, seis en el núcleo y cuatro en la ABI. Incluyen valores límite, desbordamiento, ceros iniciales, signos, espacios, bytes NUL, UTF-8 inválido, dígitos Unicode y entradas con forma de enlace. Cargo fmt y Clippy con `-D warnings` pasaron. El build release se completó con el lockfile, sin acceso a la red.

Una sonda Swift compilada contra la biblioteca release comprobó la versión, el ID canónico, ambos lados del máximo de 64 bits, el rechazo de signos y la entrada vacía. No se añadieron dependencias.
