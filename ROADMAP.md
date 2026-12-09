# Roadmap

1. **Phase 00 · Project Genesis.** Validar el inspector, las preferencias, la interfaz bilingüe y la compilación ARM64. Presentar tres identidades y tres direcciones de interfaz para revisión.
2. **Phase 01 · Native Launcher Core.** Identidad Pliegue aprobada. Lanzador y diagnósticos nativos. Consultar las pruebas físicas y límites en [QA-01](docs/QA-01.md).
3. **Phase 02 · Configuration Engine.** Gestor nativo de borradores y respaldos. La aplicación en Player depende de verificar una ubicación externa compatible. [Matriz de macOS](docs/FASTFLAGS_COMPATIBILITY.md)
4. **Siguientes fases de macOS, sujetas a aprobación.** Definir la política de respaldo y restauración antes de diseñar cualquier cambio de configuración. Verificar los mecanismos permitidos por el cliente vigente.
5. **Windows, después de estabilizar macOS.** Un agente en una PC Windows clonará este repositorio, validará ahí el contrato e implementará su adaptador nativo.
