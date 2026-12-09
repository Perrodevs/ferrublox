# Discord Rich Presence en FerruBlox 0.5.0 Alpha

Investigación verificada el 9 de diciembre de 2026.

## Compatibilidad

Discord documenta Rich Presence básica mediante RPC local con su cliente de escritorio en ejecución y un Application ID propio. La guía del Social SDK recomienda ese SDK para integraciones sociales nuevas. FerruBlox usa directamente el protocolo IPC publicado para macOS y los frameworks de Apple, sin incorporar dependencias de Discord ni reutilizar el SDK C++ histórico archivado. [RPC por IPC](https://docs.discord.com/developers/topics/rpc#rpc-over-ipc) · [Rich Presence sin autenticación](https://docs.discord.com/developers/discord-social-sdk/development-guides/setting-rich-presence#rich-presence-without-authentication) · [Biblioteca histórica archivada](https://github.com/discord/discord-rpc)

Discord distribuye un cliente para Apple Silicon. Una revisión estática del cliente estable instalado, versión `0.0.425`, confirmó arquitecturas `arm64` y `x86_64` y firma válida de Discord Inc. con identificador `com.hnc.Discord` y equipo `53Q6R32WPB`. Se usaron `lipo -archs`, `plutil` y `codesign --verify --strict`. El transporte de FerruBlox acepta ese canal estable. PTB, Canary y clientes de terceros quedan fuera del alcance probado. [Descargas de Discord](https://discord.com/download) · [Servicios de firma de Apple](https://developer.apple.com/documentation/security/code-signing-services)

| Capacidad | Evidencia en esta fase |
|---|---|
| Detectar Discord Desktop | Se consulta el identificador de aplicación en ejecución mediante AppKit, sin abrir el socket. Es una señal local de disponibilidad. |
| Abrir IPC y enviar actividad | Contrato de Discord implementado para macOS ARM64 con verificación del proceso. El intercambio y sus transiciones se validaron con fixtures. |
| Estado genérico de Roblox | Disponible con el proceso oficial verificado. Dice «Roblox Player detectado». |
| Duración | Opcional. El reloj parte de la primera observación válida del Player. El campo usa segundos Unix. [Ejemplo RPC](https://docs.discord.com/developers/topics/rpc#set_activity) · [Timestamps del Social SDK](https://docs.discord.com/developers/discord-social-sdk/development-guides/setting-rich-presence#setting-timestamps) |
| Nombre de la experiencia | El payload admite un nombre únicamente si recibe evidencia explícita de experiencia confirmada. FerruBlox 0.5.0 no obtiene esa evidencia, de modo que su flujo habitual usa el estado genérico. |
| Imagen y botón | El payload los admite bajo controles independientes, con metadatos públicos de una experiencia confirmada. La compatibilidad de presentación en el cliente real queda pendiente. [Recursos externos](https://docs.discord.com/developers/rich-presence/using-with-the-embedded-app-sdk) · [Botones](https://docs.discord.com/developers/discord-social-sdk/development-guides/setting-rich-presence#setting-buttons) |
| Estado personalizado | Texto voluntario de hasta 96 bytes. El filtro rechaza caracteres de control, dominios, direcciones y cadenas largas con forma de token o identificador. Se trata de texto visible para la audiencia de Rich Presence. |
| Reconectar y ocultar | El controlador hace reintentos con espera creciente hasta 30 s. Al ocultar o desactivar, dejar de verificar al Player o cambiar de Application ID, intenta retirar la actividad anterior y cierra su conexión local. |

### Referencias de implementación

- La documentación de Discord describe el handshake, la respuesta `READY`, las operaciones de mantenimiento `PING`/`PONG` y las tramas binarias de ocho bytes de cabecera. La orden `SET_ACTIVITY` recibe el PID de la aplicación emisora. FerruBlox envía exclusivamente su propio PID al IPC local. [Encuadre y conexión](https://docs.discord.com/developers/topics/rpc#connecting-to-ipc) · [SET_ACTIVITY](https://docs.discord.com/developers/topics/rpc#set_activity)
- En `v1.6.1`, `PresenceCommand.PreparePayload` de la biblioteca de terceros de Lachee envía `SET_ACTIVITY` y admite actividad nula. La entidad `RichPresence` codifica el campo `buttons` como arreglo. Un hilo del repositorio de documentación de Discord aporta evidencia comunitaria adicional sobre la URL externa como valor de `large_image` en IPC. El código de FerruBlox es propio. [PresenceCommand.cs](https://github.com/Lachee/discord-rpc-csharp/blob/v1.6.1/DiscordRPC/RPC/Commands/PresenceCommand.cs#L9-L31) · [RichPresence.cs](https://github.com/Lachee/discord-rpc-csharp/blob/v1.6.1/DiscordRPC/Entities/RichPresence.cs) · [Discusión sobre imágenes externas](https://github.com/discord/discord-api-docs/discussions/6592)
- Los bootstrappers de Roblox que se evaluaron en el proyecto y sus rutas de código están en el [informe de integraciones](INTEGRATIONS_RESEARCH.md).

## Configuración voluntaria

1. Entra al [Discord Developer Portal](https://discord.com/developers/applications) y crea una aplicación propia con **New Application**. Usa **FerruBlox** como nombre de la integración para identificarla en Discord.
2. En **General Information**, copia solamente **Application ID**. Ese identificador distingue a la integración. [Ayuda de Discord para encontrar el Application ID](https://support-dev.discord.com/hc/en-us/articles/360028717192-Where-can-I-find-my-Application-Team-Server-ID)
3. Pega el identificador en **Integraciones → Discord Rich Presence** de FerruBlox. Activa la integración y los campos que quieras compartir cuando decidas hacerlo. El estado personal se configura en FerruBlox y no requiere habilitar un bot, dar un token personal ni pegar un secreto de cliente.

La configuración se guarda en las preferencias locales de macOS. La integración inicia desactivada y con los campos detallados apagados. Con la integración habilitada y sin experiencia confirmada, solamente se puede publicar el estado genérico junto con los campos de texto y duración que el usuario active explícitamente.

## Identidad del proceso, estado y privacidad

El transporte busca `discord-ipc-0` a `discord-ipc-9` en las carpetas temporales que documenta Discord y considera el directorio temporal nativo de macOS como respaldo. Comprueba el tipo y propietario de la entrada con `lstat` y comprueba el UID del peer conectado. Usa el token de auditoría del socket para identificar el proceso de ese peer y validar su firma con los servicios de Apple. El identificador de aplicación se transmite únicamente tras validar al peer. Los marcos tienen un máximo de 64 KiB y la búsqueda, escritura y lectura usan plazos acotados. [Ubicaciones IPC](https://docs.discord.com/developers/topics/rpc#rpc-over-ipc) · [Identificación del proceso mediante Security](https://developer.apple.com/documentation/security/guest-attribute-dictionary-keys) · [Verificación de código en ejecución](https://developer.apple.com/documentation/security/seccodecheckvalidity(_:_:_:))

El controlador distingue **Conectado**, que exige un `READY` de Discord, de **Publicando**, que exige la confirmación de `SET_ACTIVITY` con el nonce correspondiente. Esa confirmación pertenece al cliente local. La configuración de privacidad de Discord determina quién puede ver la presencia. Si se pidió retirar una presencia, FerruBlox deja de emitir actividad y solicita `SET_ACTIVITY` con actividad nula antes de cerrar la conexión. El cierre local también se realiza si el cliente ya se desconectó o la confirmación vence.

El parser conserva únicamente los campos de control de la respuesta. FerruBlox no guarda datos de cuenta de la respuesta `READY` ni registra texto de errores del peer. El payload no tiene campos para datos de cuenta, grupos de juego, canales, tickets, enlaces privados o secretos de invitación. El botón se construye con la ruta oficial pública y un Place ID positivo confirmado. La imagen se limita a URLs HTTPS de `rbxcdn.com` sin credenciales, puertos explícitos, consultas o fragmentos. Un favorito, un Place ID solicitado y la existencia de metadatos públicos no constituyen evidencia de que el Player haya entrado a esa experiencia.

## Verificación y alcance pendiente

Se compilaron las fuentes del transporte con destino `arm64-apple-macos13.0` y comprobación estricta de concurrencia. Diez pruebas automatizadas con fixtures cubrieron el encuadre y sus límites, los acuses, el payload genérico, la privacidad independiente, la persistencia filtrada, el descarte de campos sensibles, el retiro con actividad nula, la cancelación previa a publicación y el reintento controlado. Ninguna prueba abrió Discord, Roblox Player o un juego. No se registró una aplicación de Discord ni se publicó una presencia. Quedan pendientes el Application ID de FerruBlox suministrado por su propietario y una verificación del intercambio IPC real y del resultado en un perfil de Discord, si el usuario autoriza esa prueba.
