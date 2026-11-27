# Spec Delta

## MODIFIED Requirements

### Requirement: Autonomous CPU navigation
In Test CPU mode, the CPU SHALL autonomously select and follow a reachable navigation-graph route toward an interception target without Python or externally supplied route commands.

#### Scenario: Pursue a predicted interception
- **WHEN** la CPU tiene el turno, hay un grafo válido y el predictor encuentra una intercepción
- **THEN** selecciona un destino alcanzable próximo a esa posición, sigue la ruta correspondiente y actualiza el destino cuando la intercepción pase a otro nodo objetivo

#### Scenario: No reachable target or no graph
- **WHEN** no existe un grafo válido o ningún nodo con ruta desde la posición actual ofrece un destino razonable
- **THEN** la partida continúa sin error fatal y la CPU usa el comportamiento local de respaldo

#### Scenario: CPU turn FSM
- **WHEN** la CPU decide en un tick del modo de prueba
- **THEN** expone uno de los estados SERVE, POSITION, HIT o AVOID y ejecuta la acción correspondiente al saque, navegación, contacto o evasión

#### Scenario: Respect turn and downward-hit rules
- **WHEN** el turno esperado pertenece al rival o una acción pudiera contactar el globo con impulso descendente
- **THEN** la CPU no golpea fuera de turno ni ejecuta el golpe descendente

#### Scenario: Deterministic test behavior
- **WHEN** la CPU juega en Test CPU mode con el mismo estado inicial
- **THEN** la selección de destino no añade errores de predicción ni decisiones de obstrucción aleatorias

#### Scenario: Follow a stationary balloon on the CPU's turn
- **WHEN** terminó el saque inicial, el turno pertenece al CPU y el globo está inmóvil o no ofrece una intercepción descendente segura
- **THEN** continúa avanzando hacia una posición alcanzable y acotada cercana al globo, sin quedarse detenido en su propia posición ni ejecutar un golpe descendente

#### Scenario: Resume predicted interception after balloon motion
- **WHEN** el globo vuelve a moverse y existe una intercepción descendente segura
- **THEN** la CPU actualiza su objetivo y reanuda la navegación hacia la intercepción predicha, conservando el bloqueo de contacto fuera de turno

#### Scenario: Preserve safe positioning during the rival's turn
- **WHEN** el turno esperado pertenece al rival mientras el globo está inmóvil
- **THEN** la CPU conserva su posicionamiento seguro fuera del margen de contacto y no persigue el globo para tocarlo
