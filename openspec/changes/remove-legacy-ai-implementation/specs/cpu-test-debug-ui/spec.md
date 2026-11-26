# Spec Delta

## REMOVED Requirements

### Requirement: Test CPU debug UI is mode-scoped
**Reason**: Ya no habrá sesiones Test CPU ni componentes de depuración de CPU que mostrar u ocultar.
**Migration**: El HUD, marcador y menús normales permanecen; no se añade una interfaz sustituta.

### Requirement: User can toggle the Test CPU debug panel
**Reason**: El panel de opciones solo controla la visualización y el avance del modo Test CPU.
**Migration**: Ninguna; se eliminan el panel y sus controles de capas, pausa por tick y cámara lenta.
