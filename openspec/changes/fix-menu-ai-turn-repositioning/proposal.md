# Proposal

## Why

Después de iniciar una partida, volver al menú no deja seleccionar de forma fiable el modo y la arena para comenzar otra. Además, la CPU puede interpretar al revés la propiedad del turno del globo y queda demasiado pasiva mientras el rival tiene el turno, por lo que no se prepara para recuperar globos lejanos.

## What Changes

- Corregir el retorno desde una partida activa o finalizada al selector de modo/arena para que el usuario pueda iniciar otra partida sin que el menú conserve un estado de entrada, pausa o selección inválido.
- Verificar y corregir la correspondencia entre el turno autoritativo del globo y la identidad controlada por la CPU; las acciones de contacto de la CPU solo serán elegibles cuando P2 sea el jugador esperado.
- Mejorar el posicionamiento fuera de turno: la CPU seguirá una posición futura alcanzable relacionada con la trayectoria del globo y la posición del rival, sin buscar contacto deliberado mientras el rival conserva el turno.
- Añadir pruebas de flujo de menú, propiedad de turnos y reposicionamiento para evitar regresiones.

## Capabilities

### New Capabilities

- `match-menu-navigation`: apertura y retorno repetibles entre una partida y el selector de modo/arena.
- `ai-turn-aware-repositioning`: decisiones de la CPU que respetan el turno autoritativo y mantienen una posición útil cuando el rival tiene el turno.

### Modified Capabilities

- Ninguna.

## Impact

- Afecta a `PlayerCountMenu`, `Scoreboard` y al ciclo de pausa/fin de partida.
- Afecta a `AIController`, `AIUtilityEvaluator`, observaciones de partido y sus pruebas de escena y utilidad.
- No cambia las reglas autoritativas de contacto, faltas, puntuación ni la física del jugador o del globo.
