# Performance Lab · 0.3.0 Alpha

Rendimiento observa la sesión regular del Roblox Player oficial. El proveedor macOS busca el proceso en AppKit, verifica su identidad mediante el requisito de firma del lanzador y lee contadores del sistema. Usa la combinación PID y marca de inicio para evitar unir dos procesos que compartieron un PID. Los PID y las marcas de inicio permanecen únicamente en memoria. Los auxiliares sin sesión regular quedan fuera.

## Unidades y disponibilidad

| Dato | Definición |
| --- | --- |
| CPU del proceso | Diferencia de tiempo acumulado de usuario y kernel, dividida entre el tiempo monotónico real. 100 % equivale al uso de un núcleo en ese intervalo. Una aplicación multihilo puede superar 100 %. La primera muestra y los intervalos sin continuidad tienen CPU ausente. |
| Memoria residente | RSS en bytes en el archivo y MiB en pantalla. Puede contener páginas compartidas. |
| Memoria privada | No disponible con la medición instalada. RSS y huella física tienen definiciones distintas. |
| Duración | Diferencia en segundos entre la primera y la última muestra válida de la sesión guardada. Puede ser menor que el tiempo durante el cual estuvo activo el botón de grabación. |
| Térmica y presión de memoria | Categorías del sistema completo, obtenidas por Foundation y la señal de presión de macOS. El estado inicial es desconocido cuando la plataforma sólo entrega notificaciones futuras. |
| FerruBlox | CPU y RSS de su propio PID, contabilizados aparte de Roblox. |
| FPS y frametime | Sin integración en esta Alpha. Los diagnósticos de Roblox y Apple se documentan en el informe de investigación. |

El binario utiliza `proc_pidinfo` del SDK de macOS. Apple advierte que las interfaces de libproc pueden cambiar. El proveedor verifica tamaño y resultado de la lectura y marca el dato como ausente si la plataforma no lo entrega. [Investigación de APIs](PERFORMANCE_RESEARCH_03.md) · [Proveedor macOS](agents/phase03-macos.md)

## Sesiones y comparaciones

Desde v0.3.1, el historial se carga al abrir Historial o Comparar. Volver a En vivo o salir de Rendimiento libera las series del historial. Una grabación activa se conserva hasta detenerla o perder la fuente. [Medición del ciclo de vida](PERFORMANCE_031.md)

- **En vivo** muestrea sólo mientras la pestaña está visible. Una grabación iniciada explícitamente puede continuar al cambiar de panel. Se puede elegir un intervalo de 1, 2 o 5 segundos antes de grabar. La vista reciente conserva hasta 120 muestras.
- **Grabar** fija la versión, la identidad del proceso, el intervalo y la fecha. La pérdida del Player, su sustitución o el límite de 1,800 muestras detienen la captura. El borrador de sesión queda disponible para guardar o descartar.
- **Historial** conserva hasta 20 sesiones locales y admite nombre y notas. Usa notas para anotar calidad gráfica o condiciones relevantes. Mantén fuera de ellas nombres de cuenta, identificadores y datos de acceso. El JSON incluye las notas si se exporta manualmente. El CSV contiene sólo la serie, con celdas vacías para datos ausentes.
- **Comparar** usa A como referencia y muestra B menos A. El promedio es aritmético sobre muestras válidas, la mediana representa el centro ordenado y el pico es el mayor valor observado. La variación relativa aparece cuando A es distinta de cero. Los tiempos de muestreo se conservan para las gráficas.
- Para comparar una condición, repite escena, resolución, calidad oficial, calentamiento, duración y carga del equipo. Una diferencia numérica de CPU o RSS por sí sola carece de atribución causal.

## Conectividad

Diagnóstico hace una sola solicitud HEAD al distribuidor oficial de versiones de MacPlayer tras una acción explícita. Aplica espera máxima de 10 segundos y pausa de 20 segundos entre pruebas. Usa una sesión efímera sin cookies ni credenciales y rechaza redirecciones. El resultado muestra HTTP, duración total y fase DNS cuando el sistema la reporta. La ausencia de la fase DNS puede corresponder a caché o reutilización.

Una respuesta de ese servicio sólo confirma su propio alcance. El sitio de estado de Roblox se ofrece por separado. El ping de una experiencia se observa en el propio cliente. [Endpoint](https://clientsettingscdn.roblox.com/v2/client-version/MacPlayer) · [Estado](https://status.roblox.com/) · [Métricas del cliente](https://create.roblox.com/docs/performance-optimization/identify)
