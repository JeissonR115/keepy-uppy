# Spec Delta

## REMOVED Requirements

### Requirement: Autonomous CPU navigation
**Reason**: El modo de prueba y su oponente autónomo son exclusivos de la implementación que se retira.
**Migration**: No hay modo de reemplazo; seleccionar una partida local para dos jugadores.

### Requirement: Bundled arena navigation graphs
**Reason**: Los grafos empaquetados solo alimentan rutas de CPU.
**Migration**: Eliminar los grafos; las arenas normales siguen definiendo sus propias colisiones y límites.

### Requirement: Per-tick CPU decision telemetry
**Reason**: La telemetría solo expone decisiones de la CPU.
**Migration**: Ninguna; HUD y marcador existentes siguen mostrando el estado normal de la partida.

### Requirement: CPU debugging visualization
**Reason**: El overlay y la visualización existen únicamente para analizar decisiones y rutas de CPU.
**Migration**: Eliminar el overlay; no se introduce otra interfaz de depuración.

### Requirement: Simulation controls in Test CPU mode
**Reason**: Pausa por tick y cámara lenta pertenecen al modo Test CPU.
**Migration**: Usar los controles normales de pausa y reinicio; no se añade control de pasos de física.

### Requirement: Test CPU menu flow isolation
**Reason**: El menú y el flujo de Test CPU se eliminan por completo.
**Migration**: El flujo restante inicia una partida local de dos jugadores y conserva los menús normales.
