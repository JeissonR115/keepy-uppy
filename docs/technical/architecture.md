# Arquitectura técnica — Keepy Uppy

Este documento describe el estado verificable del proyecto Keepy Uppy y sirve
como índice para las referencias técnicas existentes. Las páginas de módulos
y el contrato del puente son fuentes de detalle; este documento no duplica sus
contratos completos.

**Fuentes principales:** [README técnico](../README.md),
[módulos](../modules/), [puente CPU](../cpu-ai-bridge.md),
[`project.godot`](../../project.godot), [`src/`](../../src/) y
[`tests/`](../../tests/).

## 1. Visión y alcance

Keepy Uppy es un juego competitivo local de dos jugadores para Godot. Los
jugadores mantienen un globo en juego, se turnan para golpearlo y acumulan
puntos y sets según las reglas implementadas por `MatchManager`.

El alcance verificable incluye:

- partidas locales de uno o dos jugadores;
- bot local, script, CPU remota y modo de depuración Test CPU;
- cuatro arenas: `primary-flat`, `classic`, `sky-towers` y `hazard-arena`;
- controles configurables y persistencia local;
- puente TCP opcional para automatización y políticas externas;
- herramientas Python independientes ubicadas en el repositorio hermano
  `../keepy-uppy-ai`.

No se describe como garantizada ninguna capacidad que dependa solo de ejemplos
o documentación no contrastada con código y pruebas.

## 2. Arquitectura general

La escena principal es `res://src/scenes/main/main.tscn`. Se registran
`ControlSettingsManager`, `Arena`, `PlayerCountMenu` y
`MainMatchPresentation` como composición de entrada. El autoload
`AudioManager` se declara en [`project.godot`](../../project.godot).

```mermaid
flowchart LR
    Input[Entradas de jugador] --> Main[Main]
    Main --> Menu[PlayerCountMenu]
    Main --> Arena[Arena]
    Arena --> P1[Player1]
    Arena --> P2[Player2]
    Arena --> Balloon[Balloon]
    Arena --> Match[MatchManager]
    Match --> Score[Scoreboard y UI]
    Balloon --> Match
    P1 --> Match
    P2 --> Match
    Arena --> Level[LevelManager]
    Level --> Geometry[Recursos y escenas de arena]
```

Dentro de `Main`, `ControlSettingsManager` carga y aplica asignaciones,
`LevelManager` selecciona y activa el recurso de arena y `MatchManager`
coordina el contacto, los turnos y la puntuación. `PlayerController` usa
`PlayerInputReader` para entradas humanas y `CPUController` para decisiones de
bot. `BalloonController` detecta contactos y suelo y emite señales consumidas
por `MatchManager`.

## 3. Módulos principales

| Área | Implementación principal | Evidencia detallada |
|---|---|---|
| Jugadores | [`src/models/player/player_controller.gd`](../../src/models/player/player_controller.gd), técnicas de movimiento y presentación | [Jugador](../modules/player.md) |
| Globo | [`src/models/balloon/balloon_controller.gd`](../../src/models/balloon/balloon_controller.gd) | [Globo](../modules/balloon.md) |
| Partida | [`src/managers/match_manager.gd`](../../src/managers/match_manager.gd) | [Partida](../modules/match.md) |
| Niveles | [`src/managers/level_manager.gd`](../../src/managers/level_manager.gd), [`src/resources/arena_catalog.gd`](../../src/resources/arena_catalog.gd) | [Niveles](../modules/levels.md) |
| Controles | [`src/managers/control_settings_manager.gd`](../../src/managers/control_settings_manager.gd) | [Controles](../modules/controls.md) |
| UI | [`src/scenes/ui/`](../../src/scenes/ui/) | [UI](../modules/ui.md) |
| CPU | [`src/models/player/cpu_controller.gd`](../../src/models/player/cpu_controller.gd), [`src/managers/cpu_bridge_server.gd`](../../src/managers/cpu_bridge_server.gd) | [Puente CPU](../cpu-ai-bridge.md) |

Las dependencias principales son:

- jugador → entradas, controles, físico de arena y globo;
- globo → jugadores, colisiones y señales de suelo/púas;
- partida → globo y jugadores;
- niveles → catálogo, escenas y límites seguros;
- UI → señales de partida, controles y estado de menú;
- CPU → observaciones, grafo, geometría y decisiones.

## 4. Física y movimiento

El proyecto usa nodos 2D de Godot. `PlayerController` extiende
`CharacterBody2D` y tiene estados `NORMAL`, `DASH` y `CLIMB`. La resolución
de movimiento se ejecuta en `_physics_process()`, con separadores de técnicas
para salto, dash y escalada. El globo extiende `RigidBody2D`.

El movimiento acepta entradas horizontales, salto, dash, abajo y agarre.
Las constantes comunes se mantienen en
[`src/models/player/player_movement_constants.gd`](../../src/models/player/player_movement_constants.gd).
Los límites máximos de velocidad y la configuración del globo se encuentran
en el código y no deben duplicarse manualmente en este documento.

Las capas 2D, la gravedad y los nodos físicos se configuran por escenas y
recursos de cada arena. `LevelManager` puede insertar límites físicos seguros
cuando el nivel requiere contención además de su geometría visible.
La comprobación o la reproducción de movimiento deben usar las pruebas
headless existentes antes de asumir un cambio de física.

## 5. Estados de partida y turnos

`MatchManager` define `SETTING_UP`, `ACTIVE`, `ROUND_OVER` y `COMPLETE`.
El flujo observado por el código es:

```mermaid
stateDiagram-v2
    [*] --> SETTING_UP
    SETTING_UP --> ACTIVE: completar presentación / saque
    ACTIVE --> ROUND_OVER: falta, suelo, púas o golpe descendente
    ROUND_OVER --> SETTING_UP: repetir punto
    ROUND_OVER --> ACTIVE: iniciar siguiente punto
    ROUND_OVER --> COMPLETE: ganador de sets
```

El saque inicial se selecciona con un lanzamiento de moneda; el cliente puede
controlar la semilla de prueba mediante `match_seed_override` y
`coin_toss_override`. Cada contacto válido cambia el turno al rival.
Tocar fuera de turno produce una falta; tocar el suelo con un primer contacto
válido termina el punto normalmente; la activación de púas termina el punto con
motivo `spikes`.

Un golpe descendente usa una advertencia y puede repetir el punto. Si el mismo
jugador acumula dos faltas descendentes consecutivas, se descuenta un punto,
con límites definidos por `MatchManager`. La composición exacta de sets y
puntuación se mantiene en [`match_manager.gd`](../../src/managers/match_manager.gd)
y se ejercita en `tests/test_full_match.gd`,
`tests/test_round_scoring.gd` y `tests/test_balloon_turns.gd`.

## 6. Flujo de interfaz

La entrada comienza en `PlayerCountMenu`. La selección puede iniciar dos
jugadores locales, un bot local o el modo Test CPU. `MainMatchPresentation`
muestra la presentación inicial y `MatchManager` la libera mediante
`opening_presentation_released`.

Durante el juego, `Scoreboard` presenta marcadores y el menú de pausa mantiene
estado de pausa separado del estado competitivo. El panel Test CPU permanece
operativo en modo headless de menú y puede ocultar sus opciones sin terminar
la prueba ni mover el panel de opciones.

## 7. Navegación, bridge y determinismo

El simulador headless inicia el servidor TCP únicamente desde la escena
`src/scenes/simulation/cpu_simulation.tscn` o desde el flujo de partida
compatible. El puerto escucha exclusivamente en `127.0.0.1`.

```mermaid
sequenceDiagram
    participant C as Cliente Python
    participant B as CPUBridgeServer
    participant S as Simulación Godot
    C->>B: JSONL command
    B->>S: comando / reset / step
    S->>B: estado o resultado
    B-->>C: command_result / observation / event
    C-->>B: action con secuencia
    B-->>S: CPUIntent
```

La versión de protocolo es `1`, las líneas tienen como límite 1 MiB y el
contrato completo es [`docs/cpu-ai-bridge.md`](../cpu-ai-bridge.md). Este
documento no reemplaza esa fuente.

Las operaciones relevantes son:

- `reset`, `step` y `set_speed`;
- `get_level_geometry`;
- `probe_movement`;
- `load_nav_graph`;
- `set_nav_route`;
- `close`.

La geometría proviene de colisiones reales exportadas por
`cpu_level_geometry_exporter.gd`. Los grafos se generan desde
`cpu_nav_graph_node_generator.gd` y se verifican con sondeos físicos en
`cpu_movement_probe.gd`. Los resultados positivos se agregan como aristas
dirigidas, no se usa una arista bidirecional como sustituto de pruebas de
ambas direcciones.

Los datos incluidos en `data/nav_graphs/*.json` usan el esquema versionado
actual y se generan con
`tests/test_cpu_nav_graph_validation.gd -- --write`. La prueba sin `--write`
valida JSON, tipos de aristas, orden y diagnósticos de alcance.

## 8. Sistema Python hermano

`../keepy-uppy-ai` es una herramienta independiente para controlar el juego
mediante el puente. No importa código Godot y no modifica el repositorio
principal. Su documentación y configuración verificable incluye:

- [`../keepy-uppy-ai/README.md`](../../../keepy-uppy-ai/README.md): instalación
  y comandos;
- [`../keepy-uppy-ai/docs/training-environment.md`](../../../keepy-uppy-ai/docs/training-environment.md):
  entorno y latencia;
- [`../keepy-uppy-ai/docs/graph-generation.md`](../../../keepy-uppy-ai/docs/graph-generation.md):
  geometría y grafos;
- [`../keepy-uppy-ai/pyproject.toml`](../../../keepy-uppy-ai/pyproject.toml):
  Python mínimo y comandos;
- [`../keepy-uppy-ai/keepy-ai.toml`](../../../keepy-uppy-ai/keepy-ai.toml):
  configuración local actual.

### Componentes

- `bridge/client.py`: cliente TCP y helpers tipados;
- `bridge/models.py`: observaciones, acciones y eventos;
- `godot/launcher.py`: arranque, puerto, espera del hello y cierre;
- `graph/geometry.py` y `graph/navigation.py`: geometría y rutas;
- `graph/generator.py` y `graph/workflow.py`: sondeos y artefactos;
- `env/environment.py`: envoltura de entorno sin dependencia Gymnasium;
- `policy/brain.py` y `policy/config.py`: predicción y decisión;
- `live.py`, `cli.py` y `dashboard/`: ejecución live, episodios y visualización.

La generación V1 transforma rectángulos y polígonos exportados, conserva
constantes de movimiento recibidas de Godot y escribe grafos validados.
Las aristas se comprueban con sondeos; V1 no emite `WALL_JUMP`, que se declara
como límite por no validar esa acción.

El entorno recibe una observación durante un tick y consume la acción en el
siguiente; el estado devuelto en `step(action)` no refleja todavía la acción
recién enviada. En V1 la recompensa es provisionalmente `0.0` y `truncated`
siempre es `False`. Estas cifras se consideran límites, no objetivos de
entrenamiento confirmados.

## 9. Tecnologías y decisiones

| Tecnología | Uso observado | Alternativa considerada como comparación |
|---|---|---|
| Godot 4.7 | Motor, física 2D, escenas, pruebas headless | Unity/Godot 3 no están confirmados como decisiones históricas |
| GDScript | Runtime, reglas y herramientas editoriales | C# no aparece como implementación paralela |
| Python 3.11+ | Herramientas y política del proyecto hermano | Ejecutar la política dentro de GDScript no fue adoptado |
| TCP/JSONL | Integración local entre Godot y Python | IPC o red externa no son el diseño actual |
| JSON versionado | Geometría, grafos y artefactos | Estado binario interno no es usado en estos flujos |
| pytest / uv | Herramientas Python y pruebas | Otros runners no están definidos por el proyecto |

### ADR-01: mantener Godot como fuente de verdad física

Las decisiones usan datos exportados y sondeos reales de Godot. El proyecto
Python mantiene algunas aproximaciones de política, pero no copia la física
como fuente única. Esta decisión evita que grafos o predicciones se basen en
modelos distintos del runtime.

### ADR-02: mantener el contrato de bridge externo

El TCP JSONL se mantiene opt-in y limitado a loopback. El contrato detallado
vive en el repositorio principal. El cliente Python conserva esta fuente como
autoridad si sus helpers difieren de ella.

### ADR-03: separar entrenamiento y juego

El proyecto Python vive fuera del repositorio de juego y no importa sus
clases. Se comunican por protocolo y archivos exportados; no se comparte un
directorio de código o de dependencias.

## 10. Estrategia de pruebas

Las pruebas se ejecutan como scripts GDScript headless. Ejemplos principales:

| Área | Comandos |
|---|---|
| Movimiento y colisiones | `godot --headless --path . --script res://tests/test_player_controller.gd` |
| Puntuación y turnos | `godot --headless --path . --script res://tests/test_round_scoring.gd` |
| Globo | `godot --headless --path . --script res://tests/test_balloon_physics.gd` |
| Controles | `godot --headless --path . --script res://tests/test_control_settings_validation.gd` |
| Bridge | `godot --headless --path . --script res://tests/test_cpu_bridge_server.gd` |
| Grafos | `godot --headless --path . --script res://tests/test_cpu_nav_graph_validation.gd` |
| Movimiento de grafos | `godot --headless --path . --script res://tests/test_cpu_nav_graph_movement.gd` |

La suite no se presenta como cobertura exhaustiva. Cada script cubre el área
nombrada por su archivo. Las pruebas Python del proyecto hermano se ejecutan
desde `../keepy-uppy-ai` con `uv run pytest`; las integraciones reales marcadas
`godot_integration` requieren `GODOT_BIN` y `GODOT_PROJECT_PATH`.

```mermaid
flowchart TD
    Code[Cambio de código] --> Unit[Prueba headless específica]
    Unit --> Related[Pruebas relacionadas]
    Related --> Startup[Inicio headless]
    Startup --> Graph[Validación de grafos si aplica]
    Graph --> Review[Revisión de diff y documentación]
```

## 11. Instalación, ejecución y controles

### Requisitos confirmados

- Godot 4.7 y el proyecto configurado en `project.godot`;
- Python 3.11 o superior y `uv` para `../keepy-uppy-ai`;
- Linux, Windows o macOS pueden ser compatibles con Godot, pero no se afirma
  una matriz completa sin ejecutar pruebas documentadas en cada plataforma.

### Instalación y ejecución principal

```sh
godot --path .
godot --headless --path . --quit-after 3
```

La escena principal configurada es
`res://src/scenes/main/main.tscn`.

### Controles por defecto

| Acción | Jugador 1 | Jugador 2 |
|---|---|---|
| Izquierda | A | Flecha izquierda |
| Derecha | D | Flecha derecha |
| Salto | F | `1` |
| Dash | G | `2` |
| Subir | W | Flecha arriba |
| Bajar | S | Flecha abajo |
| Agarrar | R | `4` |

Las asignaciones son configurables y se validan mediante
`ControlSettingsManager`.

### Modos

- local 1 jugador contra bot;
- local 2 jugadores;
- Test CPU;
- simulación headless mediante `cpu_simulation.tscn`;
- live bridge en la partida normal.

### Comandos headless principales

```sh
godot --headless --path . res://src/scenes/simulation/cpu_simulation.tscn -- \
  --port=8765 --level=classic --speed=1 --seed=42 --mode=cpu-vs-cpu

godot --headless --path . --script res://tests/test_cpu_nav_graph_validation.gd -- --write
godot --headless --path . --script res://tests/test_cpu_nav_graph_validation.gd
```

Los niveles disponibles son `primary-flat`, `classic`, `sky-towers` y
`hazard-arena`. Los modos confirmados son `cpu-vs-cpu` y `cpu-vs-scripted`.

Desde el proyecto hermano:

```sh
cd ../keepy-uppy-ai
uv sync
uv run pytest
uv run run-episode --level classic --seed 42 --episode-count 1
uv run generate-graph --all-levels --seed 42
```

## 12. Deuda técnica y límites conocidos

- Los artefactos de IA y grafos viven en dos repositorios; deben conservarse
  sincronizados manualmente mediante sus contratos y pruebas.
- V1 del proyecto Python no emite aristas `WALL_JUMP`.
- `CPUTrainingEnv.step()` tiene latencia de un tick y no se alinea con la
  semántica de transición Gymnasium.
- La recompensa de entrenamiento es provisionalmente `0.0`.
- Las páginas detalladas pueden evolucionar después de este índice; ante una
  discrepancia, prevalecen código y contrato del puente sobre resúmenes.
- Las pruebas headless existentes demuestran áreas específicas, no cobertura
  formal ni una medición de porcentaje.
- Las plataformas de empaquetado y distribución no tienen evidencia suficiente
  en este repositorio para fijar instrucciones de instalador por sistema
  operativo.

## Diagramas adicionales

### Contexto

```mermaid
flowchart LR
    Player[Jugador humano] -->|teclado| Godot[Keepy Uppy Godot]
    Bot[Bot local] --> Godot
    Python[keepy-uppy-ai] -->|TCP JSONL| Bridge[Bridge local]
    Bridge --> Godot
    Tests[Pruebas GDScript/Python] --> Godot
    Godot --> Audio[Audio]
    Godot --> UI[UI / Scoreboard]
```

### Componentes y dependencias

```mermaid
flowchart TD
    Main[Main.tscn] --> Arena[Arena]
    Main --> Menu[PlayerCountMenu]
    Main --> Settings[ControlSettingsManager]
    Arena --> Player[PlayerController]
    Arena --> Balloon[BalloonController]
    Arena --> Match[MatchManager]
    Arena --> Level[LevelManager]
    Player --> CPU[CPUController]
    CPU --> Local[LocalBrain]
    CPU --> Remote[RemoteBrain]
    CPU --> Scripted[ScriptedPlayerBrain]
    Bridge[CPUBridgeServer] --> Runner[CPUSimulationRunner]
```

### Flujo de turno

```mermaid
sequenceDiagram
    participant M as MatchManager
    participant B as Balloon
    participant P as Jugador esperado
    participant O as Oponente
    P->>B: golpe válido
    B->>M: player_hit
    M->>M: resolver pendientes
    M->>B: aplicar impulso
    M->>O: cambiar turno y prioridad
    O->>B: siguiente golpe válido
```

### Ciclo de simulación headless

```mermaid
flowchart TD
    Start[Iniciar escena headless] --> Listen[Escuchar 127.0.0.1]
    Listen --> Hello[Enviar hello]
    Hello --> Reset[Reset de nivel y semilla]
    Reset --> Step[Step de física]
    Step --> Observe[Enviar observación]
    Observe --> Action[Recibir acción]
    Action --> Apply[Aplicar en siguiente tick]
    Apply --> Step
    Observe --> Event[Evento terminal]
    Event --> Close[Cerrar sesión]
```
