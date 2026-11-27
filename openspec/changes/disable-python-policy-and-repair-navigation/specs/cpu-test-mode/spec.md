# Spec Delta

## MODIFIED Requirements

### Requirement: Autonomous CPU navigation
In Test CPU mode, the CPU SHALL autonomously select and follow a physically executable navigation-graph route toward an interception target using GDScript only.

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
- **WHEN** el turno esperado pertenece al rival o una acción pudiera producir un toque descendente que llegue al piso dentro de la ventana vigente
- **THEN** la CPU no golpea fuera de turno ni ejecuta una acción que cause la falta

#### Scenario: Apply the implemented downward-hit penalty
- **WHEN** la CPU evalúa un contacto descendente y el globo podría tocar el piso dentro de 1,5 segundos
- **THEN** evita ese contacto y no provoca una repetición que descuente un punto a su marcador

#### Scenario: Predict surface rebounds
- **WHEN** una trayectoria candidata del globo alcanza una pared u otra superficie sólida exportada de la arena
- **THEN** la predicción refleja el rebote antes de elegir una intercepción o ruta

#### Scenario: Deterministic test behavior
- **WHEN** la CPU juega en Test CPU mode con el mismo estado inicial
- **THEN** la selección de destino no añade errores de predicción ni decisiones de obstrucción aleatorias

### Requirement: Bundled arena navigation graphs
Test CPU mode SHALL load a geometry-validated navigation graph for the selected arena from the game project when one is available.

#### Scenario: Graph matches selected arena
- **WHEN** se inicia una arena cuyo archivo de grafo existe y todas sus transiciones son válidas
- **THEN** el modo carga el grafo correspondiente a esa arena y la CPU puede usarlo para navegar

#### Scenario: Graph is missing or invalid
- **WHEN** el archivo del grafo de la arena falta o no supera la validación geométrica y física
- **THEN** el modo informa el problema y la partida activa el comportamiento CPU de respaldo sin bloquearse

#### Scenario: Graph contains an unreachable region
- **WHEN** el grafo no permite alcanzar una región transitable desde los nodos de inicio válidos
- **THEN** el modo informa la región y la CPU usa el comportamiento local de respaldo si el destino no es alcanzable
