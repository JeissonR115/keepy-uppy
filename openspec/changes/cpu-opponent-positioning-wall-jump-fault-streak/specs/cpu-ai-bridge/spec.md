# Spec Delta

## MODIFIED Requirements

### Requirement: Intercambio de cerebros de CPU
El bot SHALL obtener del cerebro activo las intenciones horizontal, salto, dash, dirección del dash, abajo y agarre, y SHALL aplicar esas intenciones mediante el movimiento normal del jugador.

#### Scenario: Usar el cerebro local
- **WHEN** una partida activa usa el cerebro local
- **THEN** la CPU conserva su comportamiento local y sus acciones pasan por la misma interfaz de intenciones

#### Scenario: Usar intenciones remotas
- **WHEN** el cerebro remoto entrega una acción válida
- **THEN** la CPU aplica todas sus intenciones, incluidas abajo y agarre, sin bloquearlas por ser un bot

#### Scenario: Mantener el control local
- **WHEN** dos jugadores humanos juegan sin un cerebro de CPU activo
- **THEN** sus controles y movimiento conservan el comportamiento actual

#### Scenario: Posicionamiento seguro durante el turno rival
- **WHEN** el cerebro local de la CPU decide mientras el turno pertenece al rival
- **THEN** limita sus intenciones a reposicionamiento seguro, mantiene su contacto normal y dash suprimido, y no empuja el globo

#### Scenario: No hay una posición segura alcanzable
- **WHEN** la CPU no tiene el turno y no puede alcanzar una posición de espera fuera del margen seguro de contacto
- **THEN** conserva la evasión segura existente y no produce un contacto normal o dash

### Requirement: Grafo de navegación por nivel
Godot SHALL cargar un grafo JSON con nodos, aristas dirigidas o bidireccionales, acción y costo, y SHALL exponer rutas mediante AStar2D.

#### Scenario: Cargar y dibujar un grafo
- **WHEN** Python entrega un grafo válido para el nivel activo
- **THEN** Godot lo carga, puede dibujar nodos y aristas en el overlay y permite mostrar la ruta activa

#### Scenario: Recorrer una ruta
- **WHEN** la CPU recibe un destino alcanzable en un grafo cargado
- **THEN** el cerebro activo sigue la ruta y emite la acción asociada a cada arista

#### Scenario: Cambiar de nivel
- **WHEN** se selecciona otra arena
- **THEN** se usa únicamente el grafo asociado a esa arena y sus dimensiones

#### Scenario: Generar anclas de salto de pared
- **WHEN** la geometría de una arena contiene una pared con espacio de contacto y un destino alcanzable mediante salto de pared
- **THEN** el grafo de esa arena contiene anclas derivadas de la colisión y una arista WALL_JUMP dirigida hacia el destino

#### Scenario: Rechazar un salto de pared imposible
- **WHEN** un candidato de salto de pared atraviesa otra colisión, carece de espacio para el jugador o no alcanza el nodo destino
- **THEN** el generador y el validador omiten o reportan la arista como no ejecutable y no la presentan como ruta válida

#### Scenario: Mantener independencia por arena
- **WHEN** se generan o consultan anclas de pared en varias arenas
- **THEN** cada grafo deriva posiciones y transiciones únicamente de la geometría y los límites de su arena
