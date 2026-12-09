# Compatibilidad macOS · Phase 02.1

La comprobación estricta de firma de Player 0.748.0.7481526 pasó. Inspeccioné metadatos de cuatro destinos, contrasté la diferencia con la compilación 0.750.0.7502041 anunciada públicamente y extendí la revisión de notas de Roblox hasta la página 749. La migración explícita a un directorio persistente corresponde a Studio.

La hipótesis externa más concreta es `~/Library/Roblox/ClientSettings/ClientAppSettings.json`. En el equipo existe el directorio y falta el archivo. Sigue sin acreditarse una lectura por Player que permita proponer al usuario una prueba de escritura. La evidencia y el criterio de reapertura quedaron documentados en el informe. [Mecanismos 02.1](../FASTFLAGS_MECHANISMS_021.md)
