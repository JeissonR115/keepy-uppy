# Spec Delta

## MODIFIED Requirements

### Requirement: Intercambio de cerebros de CPU
En las partidas jugables, la CPU SHALL obtener sus intenciones de un cerebro GDScript y aplicarlas mediante el movimiento normal del jugador.

#### Scenario: Usar el cerebro local
- **WHEN** una partida normal o Test CPU está activa
- **THEN** la CPU conserva su comportamiento GDScript y sus acciones pasan por la misma interfaz de intenciones

#### Scenario: Usar intenciones remotas
- **WHEN** un cliente remoto entrega una acción válida a una sesión headless iniciada explícitamente
- **THEN** el entorno headless aplica todas sus intenciones, incluidas abajo y agarre, sin habilitar el cerebro remoto en partidas jugables

#### Scenario: Mantener el control local
- **WHEN** dos jugadores humanos juegan sin un cerebro de CPU activo
- **THEN** sus controles y movimiento conservan el comportamiento actual

#### Scenario: Ejecutar una herramienta headless
- **WHEN** se inicia explícitamente el entorno headless para una herramienta de desarrollo
- **THEN** sus interfaces de simulación no cambian la fuente de control de las partidas jugables

### Requirement: Grafo de navegación por nivel
Godot SHALL cargar y exponer por arena un grafo derivado de geometría real, con transiciones dirigidas que hayan sido verificadas con el movimiento actual del jugador.

#### Scenario: Generar nodos a partir de superficies
- **WHEN** se genera o valida el grafo de una arena del catálogo
- **THEN** sus nodos corresponden a posiciones transitables derivadas de la geometría y dimensiones del jugador, sin posiciones colocadas manualmente

#### Scenario: Rechazar transiciones bloqueadas
- **WHEN** una transición candidata cruza una pared, colisiona con una superficie o no puede completarse con la física vigente
- **THEN** no aparece como arista ejecutable en el grafo

#### Scenario: Tipar movimientos ejecutables
- **WHEN** una transición puede ejecutarse físicamente entre dos nodos
- **THEN** la arista dirigida identifica caminar, saltar, caer, caer atravesando plataforma unidireccional, dash o, cuando corresponda, salto de pared

#### Scenario: Caer atravesando una plataforma unidireccional
- **WHEN** el jugador puede descender desde una plataforma de un solo sentido usando abajo más salto
- **THEN** el grafo incluye una transición de caída atravesando plataforma, validada con esa acción

#### Scenario: Cargar y dibujar un grafo
- **WHEN** se carga un grafo válido para la arena activa
- **THEN** Godot dibuja sus nodos y aristas en el overlay y permite mostrar la ruta activa

#### Scenario: Recorrer una ruta
- **WHEN** la CPU GDScript recibe un destino alcanzable en un grafo cargado
- **THEN** sigue la ruta y ejecuta la acción tipada de cada arista

#### Scenario: Informar nodos aislados e inalcanzables
- **WHEN** se valida el grafo de una arena
- **THEN** el diagnóstico identifica nodos aislados y componentes no alcanzables desde las zonas transitables restantes

#### Scenario: Cargar y recorrer el grafo de la arena
- **WHEN** se carga un grafo válido para una arena seleccionada y la CPU tiene un destino alcanzable
- **THEN** se usa únicamente ese grafo y la CPU ejecuta cada transición según su tipo

#### Scenario: Cambiar de nivel
- **WHEN** se selecciona otra arena
- **THEN** se usa únicamente el grafo asociado a esa arena y sus dimensiones

## ADDED Requirements

### Requirement: Aislar la IA Python de las partidas
Las partidas jugables SHALL ejecutarse sin iniciar procesos Python, intercambiar decisiones con una política Python ni mostrar controles o indicadores de conexión Python.

#### Scenario: Iniciar una partida normal contra CPU
- **WHEN** el usuario inicia una partida de uno contra CPU
- **THEN** la CPU toma decisiones en GDScript sin iniciar ni contactar un proceso Python

#### Scenario: Iniciar Test CPU o una partida local de dos jugadores
- **WHEN** el usuario inicia Test CPU o una partida de dos jugadores locales
- **THEN** no se inicia un proceso Python ni aparece un indicador de política Python

#### Scenario: Usar herramientas de entrenamiento
- **WHEN** una herramienta de entrenamiento necesita conservar el puente headless
- **THEN** solo está disponible mediante su entrada de desarrollo explícita y documentada, sin arranque automático desde menús o partidas
