# Arenas y TileSet

## Estructura actual

- `src/scenes/main/main.tscn` mantiene la raíz de la partida y abre la selección inicial.
- `src/scenes/levels/arena.tscn` contiene jugadores, globo, cámara, marcador y gestores persistentes.
- `src/scenes/levels/arena_classic.tscn` es Classic Court (320 × 180); `src/scenes/levels/sky_towers.tscn` es Sky Towers (480 × 270).
- `src/scenes/levels/primary_flat_arena.tscn` aporta Flat Court; `hazard_arena.tscn` conserva el ID Hazard Arena y reutiliza la geometría limpia de Sky Towers.
- `src/managers/level_manager.gd` recibe `ArenaCatalog`, selecciona `ArenaData` tipado, carga mapas y aplica bounds, spawns y ajustes.
- `src/scenes/ui/menus/player_count_menu.gd` consume las mismas entradas `ArenaData` para construir dinámicamente nombre, descripción, clasificación y vista previa.
- `src/scenes/levels/arena_camera.gd` sigue la acción y limita la vista a los bounds seleccionados.
- `src/resources/arena_data.gd` describe una arena; `src/resources/arena_catalog.tres` define el orden de selección.
- `assets/sprites/arena/arena_tileset.tres` usa una cuadrícula de 8 × 8 px. El atlas de cemento comienza en `(2, 2)` y cubre `6 × 15` celdas con colisión sólida en la capa 1; el atlas de plataformas comienza en `(10, 2)`, cubre `6 × 15` celdas y usa la capa unidireccional 4. La capa de colisión del trampolín se conserva únicamente para fixtures de pruebas aislados; no se instancia en arenas jugables. Las celdas anteriores de 16 px se representan con cuatro celdas de 8 px para conservar las dimensiones de las arenas.
- `assets/sprites/arena/previews/` contiene capturas PNG pixel-art de las escenas de geometría, a la resolución nativa de cada arena; `ArenaData.preview_texture` las asigna al panel de selección.

## Mapas disponibles

| Arena | Tamaño | Tema | Características |
|---|---:|---|---|
| Flat Court | 320 × 180 | Minimal | Piso puntuable plano y límites escalables. |
| Classic Court | 320 × 180 | Stone | Piso puntuable, plataformas de una vía y muros escalables. |
| Sky Towers | 480 × 270 | Sky Stone | Piso puntuable, plataformas elevadas, muros escalables y límites ampliados. |
| Hazard Arena | 480 × 270 | Sky Stone | Geometría Sky Towers; se conserva el ID, sin pinchos, ventiladores ni trampolines de prueba. |

El menú obtiene sus opciones, dimensiones, tema y miniatura de `ArenaData`; al registrar otra escena, aparece sin añadir código de selección por mapa.

## Crear y registrar un mapa

1. Crea una escena `Node2D` en `src/scenes/levels/` para la geometría del mapa. Añade `TileMapLayer` y asígnale `arena_tileset.tres`.
2. Pinta el suelo puntuable con colisión sólida de la capa 1 y marca su `TileMapLayer` con `scoring_ground`. El globo solo puntúa al tocar esa superficie desde arriba; golpearla de lado, como si fuera un muro, no termina la ronda. Se informa como máximo un contacto puntuable por ronda.
3. Pinta plataformas de paso usando los tiles de una vía de la capa 4 y marca su `TileMapLayer` con `one_way_platform`. Los jugadores pueden saltar hacia arriba y bajar con Abajo + Salto; el globo ignora esta capa y la atraviesa.
4. Pinta muros con tiles sólidos de la capa 1 en una capa separada llamada, por ejemplo, `ClimbableWallTiles`, y añádele el grupo `climbable_wall`. Las paredes laterales y los límites válidos son escalables y permiten saltos de pared; los jugadores trepan al mantener su acción de agarre.
5. Añade los límites laterales y el techo como cuerpos de colisión de la escena. El `playable_bounds` del recurso debe describir el área completa que la cámara y las entidades pueden ocupar.
6. Crea un recurso de tipo `ArenaData` y establece `id` único, nombre, descripción, tema, clasificación de tamaño, jugadores recomendados, escena del mapa, bounds y spawns. Asigna una textura importada para la miniatura; si falta, la selección muestra una tarjeta neutral.
7. Añade el recurso al array `arenas` de `src/resources/arena_catalog.tres`. El orden del array es el orden del menú; no hace falta modificar `PlayerCountMenu`.
8. Ejecuta el proyecto y comprueba el encuadre, spawns, colisiones, plataformas de una vía, muros escalables y puntuación. Mantén multiplicadores en `1.0` salvo que el mapa necesite un ajuste probado.

## Convenciones

- Solo un contacto desde arriba con un cuerpo del grupo `scoring_ground` detona el globo y resuelve una ronda. Plataformas `one_way_platform` y muros ordinarios no deben pertenecer a ese grupo.
- Mantén cada rol jugable en su propio `TileMapLayer`: `scoring_ground`, `one_way_platform` o `climbable_wall`. Los tiles sólidos sin esos roles bloquean sin conceder puntos.
- Las arenas del catálogo no instancian trampolines, ventiladores ni pinchos de prueba. Sus interacciones reutilizables se cubren con fixtures aislados de pruebas.
- Usa el origen superior izquierdo para bounds en coordenadas de mundo. Los spawns y límites se expresan en los mismos píxeles del mundo.
- Las arenas no deben incluir jugadores, globo, HUD ni gestores; esos nodos pertenecen a la escena persistente `arena.tscn`.
- Para añadir mecánicas a tiles en el futuro, conserva el comportamiento neutral de los tiles sin propiedades de juego.

Más información: [Partida](match.md) · [Globo](balloon.md) · [Interfaz](ui.md).

Para regenerar las capturas después de modificar la geometría, ejecuta
`godot --path . --display-driver x11 --rendering-method gl_compatibility --script res://scripts/generate_arena_previews.gd`
con un renderer de pantalla disponible. El script captura solo `map_scene`, sin
jugadores ni HUD; `godot --headless --path . --script res://tests/test_arena_preview_capture.gd`
comprueba que cada imagen cargada coincide con los bounds de `ArenaData`.
