# Preparación para beta · FerruBlox 0.6.0 Alpha

**NOT READY para distribuir una beta pública fuera de la Mac App Store.** Los paquetes son aptos para evaluar la Alpha localmente. Su firma ad hoc verifica la integridad interna del bundle. La distribución pública prevista requiere una identidad Developer ID, notarización, ticket y una primera apertura desde una descarga legítima con Gatekeeper activo.

| Área | Evidencia o condición |
| --- | --- |
| Seguridad de paquetes | DMG y ZIP ARM64 comparten el mismo bundle firmado, mismo contenido y versión 0.6.0. Se revisan sus SHA-256, versión mínima, icono y avisos con `./scripts/verify-package`. Los contenedores de la Alpha son locales. |
| Gatekeeper e identidad del editor | La firma ad hoc carece de identidad Developer ID y el bundle carece del ticket de Apple. Una descarga normal puede mostrar una advertencia o ser bloqueada. Se comprobó la evaluación de distribución sin cambiar la política del sistema. |
| Prueba de escritorio | La herramienta sigue informando bloqueo después de que el usuario desbloqueó la Mac. Quedan pendientes el recorrido interactivo completo, capturas y comprobación visual de las ventanas, modos y estilos indicados en el informe de QA. Es una condición de validación pendiente de la beta pública. |
| Compatibilidad | El binario apunta a macOS 13.0 ARM64. CI prueba en su runner macOS 15. La evidencia física de esta fase corresponde a macOS 27.0 en Apple Silicon. El resultado de compilación no amplía la lista de versiones físicas comprobadas. |
| Licencia y privacidad | El repositorio sigue privado. El historial, paquetes y evidencias se revisaron por separado. Existe inventario de dependencias y avisos. El DMG requiere un perfil de Privacy Guard admitido para una publicación que lo incluya. Si el titular decide publicar el código como open source, queda pendiente su elección y el archivo LICENSE correspondiente. Esto no impide la evaluación privada del binario. |
| Funciones experimentales | Discord real requiere autorización y Application ID propio. La experiencia activa, FPS, frametime y aplicación de FastFlags o recursos dentro de Roblox no cuentan como prestaciones verificadas de la beta. Sus límites están descritos en la matriz. |

## Condiciones para cambiar la clasificación

- Obtener autorización para usar Developer ID y el servicio de notarización de Apple, firmar y notarizar el candidato destinado al público, adjuntar el ticket y reejecutar la comprobación del archivo final y Privacy Guard.
- Abrir la descarga notarizada bajo Gatekeeper en otra Mac Apple Silicon. Completar el recorrido visual pendiente y comprobar la compatibilidad física en las versiones que se anuncien.
- Acordar la licencia antes de anunciar o abrir el repositorio como código abierto. Mantener las prestaciones sin evidencia con la clasificación correspondiente, incluida la prueba real de Discord.

[Distribución y Apple Developer ID](INSTALLATION.md) · [QA de Phase 06](QA_06.md) · [Auditoría de privacidad](PRIVACY_AUDIT_06.md) · [Compatibilidad](../COMPATIBILITY.md) · [Matriz de funcionalidades](FEATURE_MATRIX_06.md)
