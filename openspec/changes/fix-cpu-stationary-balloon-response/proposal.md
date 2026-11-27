# Propuesta

## Por qué

Cuando el CPU tiene el turno y el predictor no encuentra una intercepción descendente, `LocalBrain` usa la posición horizontal actual del propio jugador como objetivo. Si el globo está inmóvil o no tiene una trayectoria interceptable, el CPU deja de acercarse; Test CPU hereda el mismo comportamiento al recurrir a `LocalBrain`.

## Qué cambia

- Hacer que el respaldo sin intercepción mantenga un objetivo útil derivado de la posición actual del globo, limitado a la arena y reevaluado mientras el globo permanezca quieto o cambie de trayectoria.
- Mantener la navegación y el fallback del CPU compatibles con el contacto seguro: no golpear fuera de turno ni producir un impulso descendente.
- Conservar el acercamiento actual al saque inicial, el posicionamiento seguro durante el turno rival, las reglas de puntuación, la física y el modo local de dos jugadores.
- Añadir pruebas focalizadas para la respuesta al globo inmóvil en LocalBrain y Test CPU.

## Capacidades

### Nuevas capacidades

Ninguna.

### Capacidades modificadas

- `cpu-ai-bridge`: el cerebro local debe continuar acercándose al globo durante su turno aunque no haya una intercepción predicha, sin infringir las reglas de contacto.
- `cpu-test-mode`: el CPU autónomo debe conservar ese comportamiento en Test CPU, incluso cuando recurre al cerebro local.

## Impacto

El cambio afecta a `LocalBrain`, el fallback de `TestCPUBrain`, las pruebas de CPU y la documentación del módulo de jugador. No requiere dependencias nuevas ni cambios en la física, el protocolo remoto, la puntuación o los controles de dos jugadores. Se asume que el problema descrito ocurre durante el turno propio del CPU; durante el turno rival se conserva el posicionamiento seguro existente.
