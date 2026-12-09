# FerruBlox Fluent

FerruBlox usa **Pliegue** y el Inspector en todas las ventanas. El empaquetado genera el ICNS nativo a partir del [isotipo maestro](../assets/branding/pliegue.svg). La barra conserva el nombre y el símbolo en su cabecera y agrupa seis destinos en Inicio, Configuración, Herramientas y FerruBlox.

## Apariencia y composición

| Elemento | Modo oscuro | Modo claro |
| --- | --- | --- |
| Fondo | Grafito `#121419` | Marfil `#F5F2EE` |
| Barra lateral | `#191B20` | `#EAE5DF` |
| Tarjetas | `#202229` | `#FFFCF8` |
| Texto principal | `#F5F1EE` | `#25201D` |
| Texto secundario | `#BAB8C0` | `#615851` |
| Acento e indicador de foco | `#FFA470` | `#943711` |
| Acción principal | `#FF9961` | `#9E3C17` |

La app usa tipografía del sistema, símbolos de 16 puntos en la barra, radios de 6 y 8 puntos, separaciones de 12 puntos y bordes de un punto. La jerarquía se apoya en superficies y separadores, sin sombras personalizadas. El alto de la lista y el editor se adapta a la ventana. General prioriza el lanzamiento y mantiene versión, arquitectura e integridad en una franja. Rendimiento usa el espacio de desplazamiento para las gráficas y resultados. Los diálogos del sistema para abrir y guardar archivos conservan sus controles nativos.

## Componentes y estados

`Fluent.swift` reúne los colores, la tipografía y las piezas de páginas, tarjetas, filas, botones, etiquetas de estado, avisos, búsqueda, selecciones, indicadores de progreso, métricas, diálogos y confirmaciones breves. `FluentSidebar.swift` usa `NavigationSplitView` con la navegación nativa y amplía la lectura de la selección con etiqueta y marca de color. `PerformancePlot.swift` mantiene Swift Charts, el color de serie y un trazo discontinuo para la segunda sesión.

Los botones oscurecen o aclaran su superficie al pasar el puntero, refuerzan la respuesta al presionar y respetan los estados de foco y deshabilitado. La transición de sección se limita a una entrada breve de opacidad y posición y respeta Reducir movimiento. El contraste aumentado refuerza los bordes. ⌘1–⌘6 selecciona cada destino y las flechas recorren la barra cuando tiene el foco. Las confirmaciones mantienen botones con función de cancelar y las etiquetas de estado incluyen texto y símbolo.

## Referencias

Se consultó la navegación Fluent y el diálogo de lanzamiento de Bloxstrap, los temas de Fishstrap, la barra persistente de AppleBlox y la organización SwiftUI de MacStrap. FerruBlox usa recursos propios y símbolos del sistema. [Bloxstrap, menú XAML](https://github.com/selvoxel/corestrap/blob/9b92a0193f536c41f03a43613c31fbe56012b186/Bloxstrap/UI/Elements/Settings/MainWindow.xaml#L54) · [Fishstrap, temas](https://www.fishstrap.app/) · [AppleBlox, barra lateral](https://docs.appleblox.com/guide/getting-started) · [MacStrap, vistas SwiftUI](https://github.com/CheeseCards/MacStrap/tree/26bdf86d8b3e56884fd82d69cb5ce938915902fc/Sources/MacStrap/Views)
