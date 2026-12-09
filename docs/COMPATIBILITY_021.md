# FerruBlox 0.2.1 Alpha · Compatibilidad de configuración

Revisión del 8 de diciembre de 2026 en Roblox Player **0.748.0.7481526**, macOS 27.0 ARM64. La firma y el sello de Roblox Corporation pasaron la verificación estricta. Elegibilidad, lectura desde disco, reconocimiento y efecto son requisitos independientes. En este build, **la prueba de concepto de FastFlags queda bloqueada por falta de una ruta externa verificada para Player**. El editor local conserva sus funciones de preparar, validar, comparar, respaldar y exportar.

[Comparativa de AppleBlox, MacStrap, Bloxstrap, Fishstrap, Corestrap y MacBlox](FASTFLAGS_UPSTREAM_021.md)

## Evidencia que decide el alcance

1. El anuncio oficial enumera 18 identificadores. La lista enviada por el servidor para `MacDesktopClient` y la lista de `PCDesktopClient` contienen exactamente esos mismos 18 nombres en la consulta de la fase. La huella SHA-256 de los identificadores ordenados, uno por línea con salto final, fue `87c0961f999faf0085e30e615bac253da3004df76e2c91c7e087a327d3a1cefe` en ambos endpoints. Esta es una huella del conjunto distribuido por HTTPS, independiente de la comprobación de la firma del Player. El JSON del CDN carece de evidencia local de que un archivo de usuario se leyera. [Anuncio](https://devforum.roblox.com/t/allowlist-for-local-client-configuration-via-fast-flags/3966569/1) · [MacDesktopClient](https://clientsettingscdn.roblox.com/v2/settings/application/MacDesktopClient)
2. Las implementaciones inspeccionadas de AppleBlox y MacStrap dirigen la aplicación de FastFlags al interior de un bundle. El sello v2 protege los recursos y el requisito de Roblox comprueba la identidad del editor. Un arranque después de cambiar o volver a firmar un paquete sería insuficiente para satisfacer ese requisito. [Mecanismos y firma](FASTFLAGS_MECHANISMS_021.md) · [Auditoría de seguridad](agents/phase021-security.md)
3. El equipo de Roblox documentó la migración del almacén externo para Studio y describió Player como una migración posterior. En el Mac existe `~/Library/Roblox/ClientSettings`, sin el JSON. En la segunda ruta externa publicada por la documentación de AppleBlox, bajo Preferences, faltaban el directorio y el archivo. Su propio flujo inspeccionado de escritura apunta al bundle. Son candidatos sin evidencia de ingesta por el Player instalado. [Roblox Creator Hub, 737](https://create.roblox.com/docs/release-notes/release-notes-737) · [Discusión del equipo](https://devforum.roblox.com/t/studio-changed-its-fast-flag-look-up-to-legacy/4847844) · [AppleBlox, ubicaciones](https://github.com/AppleBlox/docs/blob/e8672f8fd6f798a95b753ecf95b305dcf4585862/reference/file-locations.md)
4. El servicio de versiones ofrecía `0.750.0.7502041` mientras el Mac tenía `0.748.0.7481526`. La investigación preservó el build solicitado y dejó el lanzamiento del Player fuera del ensayo de esta fase. La apertura normal de FerruBlox tiene cobertura de regresión y se verificó físicamente en Phase 02. [Versiones](https://clientsettingscdn.roblox.com/v2/client-version/MacPlayer) · [QA de Phase 02](QA-02.md)

## Matriz de decisión

| Mecanismo | Evidencia | Estado en 0.748 ARM64 |
| --- | --- | --- |
| `ClientAppSettings.json` y lista publicada | Política de reconocimiento por nombre para Player. | **DOCUMENTADO** como mecanismo general. Falta especificar y acreditar un destino externo en este Mac. |
| Ajuste escrito en el interior de `Roblox.app` | Las implementaciones de terceros lo usan. La modificación cambia el contenido controlado por el sello. | **DESCARTADO** por el requisito de integridad. |
| Destino externo en `~/Library/Roblox` | Carpeta presente. Migración publicada para Studio. | **BLOCKED** para Player, sin evidencia concluyente de lectura. |
| Otros destinos externos citados o explorados | Paths en documentación de terceros o por convención. | **NO CONFIRMADO** en Player. |
| Ajustes del menú oficial de Roblox | Roblox Support documenta el control de calidad gráfica. | **DOCUMENTADO** como configuración oficial interactiva. Medición comparativa de efecto pendiente. |
| Editor local de FerruBlox | Almacén propio, importación/exportación e historial, verificados mediante pruebas. | **PASS** para persistencia local y preparación. |

Para reconsiderar un ensayo se requiere evidencia que identifique el archivo externo del Player exacto y que lo vincule a la lectura de overrides. La siguiente etapa requeriría autorización del usuario para una clave allowlisted con efecto visual distinguible y el ciclo de control, respaldo, aplicación, medición y restauración. En esta revisión las etapas que requieren aplicar una clave permanecieron sin ejecutar.

**Dirección propuesta**. Priorizar diagnóstico externo y comparación de sesiones. CPU y memoria del proceso verificado, térmica del sistema y conectividad local ofrecen una primera base medible. Los FPS y tiempos de fotograma requieren una fuente oficial comprobada antes de entrar en el producto. [Alternativas y metodología](PERFORMANCE_RESEARCH_021.md)
