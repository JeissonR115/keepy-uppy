# Tareas

## 1. Aproximación segura sin intercepción

- [ ] 1.1 En el turno propio, reemplazar el objetivo inmóvil del fallback local por una aproximación acotada basada en la posición actual del globo; reevaluarla en cada decisión y mantener suprimidos los contactos normales o de dash que pudieran producir un golpe descendente. Añadir `tests/test_cpu_stationary_balloon_response.gd` para globo inmóvil, globo que vuelve a moverse y contacto inseguro, y verificar con `godot --headless --path . --script res://tests/test_cpu_stationary_balloon_response.gd`.
- [ ] 1.2 Confirmar que Test CPU obtiene la misma respuesta mediante su fallback local, sin alterar el saque inicial ni el staging del turno rival; documentar el comportamiento en `docs/modules/player.md` y verificar con `godot --headless --path . --script res://tests/test_cpu_test_brain.gd` y `godot --headless --path . --script res://tests/test_cpu_opponent_turn_positioning.gd`.

## 2. Verificación de integración

- [ ] 2.1 Ejecutar las regresiones de predicción, seguridad de reglas, modo de dos jugadores y arranque headless; verificar que los cambios no modifican la física, las reglas de puntuación ni el modo local, y que los GDScript afectados respetan el límite de líneas con `godot --headless --path . --script res://tests/test_cpu_prediction.gd`, `godot --headless --path . --script res://tests/test_cpu_rule_compliance.gd`, `godot --headless --path . --script res://tests/test_full_match.gd`, `godot --headless --path . --quit-after 3` y `scripts/check_source_line_limits.sh`.
