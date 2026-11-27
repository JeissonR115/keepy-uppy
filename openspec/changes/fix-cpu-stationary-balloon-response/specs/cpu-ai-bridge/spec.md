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

#### Scenario: Seguir un globo inmóvil en su turno
- **WHEN** una CPU local tiene el turno y la velocidad del globo permanece en cero continuamente durante más de 0,5 segundos
- **THEN** usa la posición actual del globo como objetivo en lugar de la posición de intercepción calculada, sin golpear fuera de turno ni eludir las restricciones de contacto
