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

#### Scenario: Safe staging during the opponent's turn
- **WHEN** la CPU no tiene el turno y existe una posición de navegación alcanzable cerca de la trayectoria prevista del globo
- **THEN** se desplaza a una posición de espera útil que permanece fuera del margen seguro de contacto y mantiene su contacto con el globo suprimido

#### Scenario: No safe staging position is reachable
- **WHEN** la CPU no tiene el turno y el grafo no ofrece una posición de espera segura alcanzable
- **THEN** conserva la evasión segura existente o usa el respaldo local, sin acercarse lo suficiente para tocar o empujar el globo

#### Scenario: Wall-jump route execution
- **WHEN** una ruta alcanzable contiene una transición de salto de pared validada
- **THEN** la CPU ejecuta el salto desde el contacto con la pared y alcanza el destino indicado por la arista

### Requirement: Bundled arena navigation graphs
Test CPU mode SHALL load a versioned navigation graph for the selected arena from the game project when one is available.

#### Scenario: Graph matches selected arena
- **WHEN** se inicia una arena cuyo archivo de grafo existe y es válido
- **THEN** el modo carga el grafo correspondiente a esa arena y la CPU puede usarlo para navegar

#### Scenario: Graph is missing or invalid
- **WHEN** el archivo de grafo de la arena falta o no supera la validación
- **THEN** el modo conserva la partida y activa el comportamiento CPU de respaldo

#### Scenario: Graph includes wall-jump anchors
- **WHEN** la geometría de una arena contiene una pared desde la que el jugador puede iniciar un salto de pared
- **THEN** el grafo generado expone anclas de pared derivadas de esa geometría y solo incluye transiciones de salto de pared que superan la validación física

#### Scenario: Wall-jump geometry is not traversable
- **WHEN** una pared no permite que el jugador contacte y complete el salto hasta el destino candidato
- **THEN** el grafo no expone una transición de salto de pared ejecutable a ese destino
