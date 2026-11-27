# Tasks

## 1. Seguimiento del globo inmóvil

- [x] 1.1 En CPU local y Test CPU, contar más de 0,5 s continuos de velocidad cero antes de apuntar a la posición actual del globo; reiniciar el contador al moverse o cambiar el turno y conservar las compuertas de contacto. Añadir pruebas para el límite temporal, el objetivo real, reanudación de predicción, turno rival y falta descendente; documentar el comportamiento en `docs/modules/player.md` y verificar con `godot --headless --path . --script res://tests/test_cpu_stationary_balloon_response.gd`, `godot --headless --path . --script res://tests/test_cpu_test_brain.gd` y `godot --headless --path . --script res://tests/test_cpu_rule_compliance.gd`.

## 2. Límites escalables y navegación

- [x] 2.1 Hacer escalables las paredes laterales de todas las arenas sin cambiar valores de movimiento; probar escalada y salto de pared en ambos límites y confirmar que el otro jugador no sirve de pared. Actualizar `docs/modules/player.md` y verificar con `godot --headless --path . --script res://tests/test_climbable_walls.gd`.
- [x] 2.2 Añadir la intención CPU `up` y la acción de arista `CLIMB`; sondear escalada real, versionar el grafo manteniendo lectura de formatos anteriores y regenerar los cuatro grafos desde geometría. Probar nodos límite, transiciones sin cruces de pared, caída de plataforma, alcanzabilidad y rutas ejecutadas; actualizar `docs/cpu-ai-bridge.md` y `data/nav_graphs/README.md`. Verificar con `godot --headless --path . --script res://tests/test_cpu_nav_graph_generation.gd`, `godot --headless --path . --script res://tests/test_cpu_nav_graph_edges.gd`, `godot --headless --path . --script res://tests/test_cpu_nav_graph_validation.gd` y `godot --headless --path . --script res://tests/test_cpu_nav_graph_movement.gd`.
- [x] 2.3 Exponer en el dashboard por arena cantidades de nodos/aristas, tipos de movimiento y nodos aislados o inalcanzables; comparar conteos con el generador y revisar visualmente rutas de las cuatro arenas. Añadir/actualizar `tests/test_cpu_nav_dashboard.gd` y documentar el diagnóstico; verificarlo con `godot --headless --path . --script res://tests/test_cpu_nav_dashboard.gd` y una revisión visual de cada arena.

## 3. Limpieza de arenas y miniaturas

- [x] 3.1 Retirar trampolines, ventiladores y pinchos de todas las escenas jugables; mantener sus interacciones solo en fixtures aislados, actualizar metadatos de Hazard Arena y documentar las superficies restantes en `docs/modules/levels.md`. Añadir una comprobación recursiva de las arenas del catálogo y verificar con `godot --headless --path . --script res://tests/test_arena_surface_roles.gd`, `godot --headless --path . --script res://tests/test_level_selection.gd`, `godot --headless --path . --script res://tests/test_arena_surface_interactions.gd` y `godot --headless --path . --script res://tests/test_balloon_burst.gd`.
- [x] 3.2 Generar y asignar una captura pixel-art fiel de cada arena al recurso `ArenaData`, sin HUD ni personajes dinámicos; comprobar nitidez, bounds y coincidencia con la geometría limpia. Añadir una prueba de recursos y actualizar `docs/modules/levels.md`; verificar con `godot --headless --path . --script res://tests/test_arena_preview_capture.gd` y una revisión visual de las cuatro miniaturas en el selector.

## 4. Guía “HOW TO PLAY”

- [x] 4.1 Renombrar la opción y el panel existentes; mostrar reglas actuales, acciones de ambos jugadores y teclas activas obtenidas del Input Map, conservando scroll, retorno y estado de partida. Probar reglas, bindings remapeados, navegación y selección intacta; actualizar `docs/modules/ui.md` y `docs/modules/controls.md`. Verificar con `godot --headless --path . --script res://tests/test_player_count_menu_rules.gd`, `godot --headless --path . --script res://tests/test_cpu_test_mode_menu.gd` y `godot --headless --path . --script res://tests/test_control_settings_ui.gd`.

## 5. Verificación de integración

- [x] 5.1 Ejecutar las pruebas focalizadas de CPU, escalada, grafos, arenas, miniaturas y menú; validar arranque headless, línea máxima de GDScript y artefactos OpenSpec. Verificar con `godot --headless --path . --quit-after 3`, `scripts/check_source_line_limits.sh` y `openspec validate fix-cpu-stationary-balloon-response --strict`.
