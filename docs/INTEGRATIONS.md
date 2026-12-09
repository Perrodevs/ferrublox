# Biblioteca e integraciones

FerruBlox 0.5.0 Alpha para macOS ARM64.

## Biblioteca

Acepta un número decimal positivo de hasta 63 bits y una URL HTTPS de `roblox.com/games/<Place ID>` o `www.roblox.com/games/<Place ID>`. Se conserva el número canónico. El sufijo del enlace, los parámetros y el fragmento se descartan. Al añadir, FerruBlox guarda el favorito y consulta su ficha. Para corregir o actualizar una ficha abres el favorito y eliges **Actualizar ficha**. El nombre y creador describen el universo asociado al lugar. El icono aparece al abrir los detalles cuando Roblox proporciona una referencia válida.

El catálogo admite búsqueda por nombre, creador e ID y orden por fecha, nombre o ID. Las colecciones son listas locales. Quitar un favorito retira sus referencias de las colecciones. **Abrir página oficial** entrega una URL HTTPS canónica al navegador. **Solicitar lanzamiento** usa el flujo existente de FerruBlox, incluida la verificación del Player y la comprobación del borrador FastFlags.

## Estado local

- El motor Rust conserva hasta 200 favoritos, 24 colecciones y 100 solicitudes en el índice de esquema 1. Escribe con permisos privados, bloqueo y reemplazo atómico bajo el directorio de FerruBlox. El motor de biblioteca no depende de macOS para interpretar o validar datos.
- El adaptador HTTP de macOS guarda hasta 72 fichas de texto. Marca como antiguas las que tienen más de seis horas y las mantiene visibles sin conexión. Una portada se obtiene al abrir su ficha, se limita a 160 píxeles una vez decodificada y se conserva temporalmente en una caché de hasta 12 imágenes en RAM. Al salir de Biblioteca, la app cancela consultas de ficha y libera el caché de imágenes.
- Las consultas usan HTTPS con sesión efímera y dominios fijos. Algunos fallos dejan disponible la ficha guardada. Se limitan bytes, tiempo, conexiones y frecuencia. HTTP 429 abre un intervalo de espera de 5 a 900 segundos a partir de la indicación del servidor o de un valor de respaldo.
- La API de Roblox recibe solo los IDs necesarios para resolver la ficha. Favoritos, colecciones, consultas de búsqueda y actividad de FerruBlox se conservan localmente. Todas las operaciones de biblioteca funcionan con el ID aunque se pierda la conexión. [Rutas y evidencia](INTEGRATIONS_RESEARCH.md)

## Actividad y Rendimiento

El historial comienza apagado. **Biblioteca → Actividad** permite activarlo, borrar registros individuales y vaciarlo. Desactivar detiene nuevas escrituras de actividad y conserva las entradas previas hasta su eliminación. Cada registro almacena la fecha, la operación, el resultado, el Place ID solicitado cuando existe y la versión si se verificó el Player. Un proceso verificado acredita que FerruBlox detectó al Player, aunque la experiencia solicitada siga sin confirmar.

El enlace con Rendimiento se obtiene cuando FerruBlox inició o reutilizó el Player verificado y la grabación observó la misma instancia del proceso. La coincidencia de PID y tiempo de creación se usa en memoria. Al guardar la grabación se conservan su UUID local y duración en el índice de actividad. Al borrar la sesión de Rendimiento se quita su referencia del historial. Borrar actividad no borra la grabación correspondiente.

## Integraciones opcionales

- **Barra de menús** conserva el proceso de FerruBlox al cerrar sus ventanas mientras el icono siga activo. Permite mostrar la ventana, consultar el estado del Player o de Discord, ir a Rendimiento y abrir fichas de favoritos. La acción **Salir de FerruBlox** termina la app. La opción no instala un servicio ni un ítem de inicio de sesión.
- **Notificaciones** requieren el permiso nativo de macOS y la preferencia de FerruBlox. Se usan mensajes generales para errores de lanzamiento, fin de grabación, exportaciones, cambios de versión durante una inspección y errores de integración. Un mismo tipo de evento se limita a un aviso por cada 30 segundos.
- **Discord Rich Presence** usa una identidad configurada por el usuario y la señal del Player firmado. Los campos detallados se ofrecen con controles independientes y requieren una experiencia confirmada. Solo el modo genérico dispone de evidencia en esta Alpha. El estado de actividad aceptada requiere confirmación del IPC local. [Configuración, alcance y evidencia](DISCORD_05.md)

| Mecanismo | Evidencia |
| --- | --- |
| Biblioteca, colecciones e historial | Motor y puentes nativos comprobados con fixtures y almacenamiento aislado. |
| Ficha e icono públicos de Roblox | El adaptador de FerruBlox obtuvo y decodificó una portada pública de 150 × 150 para el Place ID 1818. Los fallos de API, la caché y la desconexión se verificaron con fixtures. |
| Player y actividad de la experiencia | Firma del bundle local e identidad de procesos mediante adaptador. La experiencia activa requiere una señal corroborada que esta Alpha aún no tiene. |
| Discord de escritorio | Protocolo local documentado y pruebas simuladas. Falta una prueba con presencia real autorizada y Application ID propio. |
| Barra de menús y notificaciones | Implementación con APIs nativas de macOS. Las pruebas de permisos y entrega de notificaciones usan un transporte simulado. |
