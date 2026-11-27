# Spec Delta

## MODIFIED Requirements

### Requirement: User can toggle the Test CPU debug panel
While Test CPU mode is active, the user SHALL be able to show or hide the debug options panel without ending the test or changing simulation state. The visibility control SHALL remain available at the upper-right edge of the viewport.

#### Scenario: Hide debug options
- **WHEN** el usuario activa el botón de alternancia mientras el panel está visible
- **THEN** el panel de opciones se oculta y el botón sigue disponible para volver a mostrarlo en el borde derecho de la pantalla

#### Scenario: Show debug options
- **WHEN** el usuario activa el botón de alternancia mientras el panel está oculto
- **THEN** el panel de opciones vuelve a mostrarse con sus controles de pausa, paso, cámara lenta y capas

#### Scenario: Toggle while simulation is running
- **WHEN** el usuario oculta o muestra el panel durante una prueba
- **THEN** la simulación conserva su estado de pausa, escala temporal y opciones de capas

#### Scenario: Keep the visibility control at the right edge
- **WHEN** the viewport changes to another supported size during Test CPU mode
- **THEN** el botón permanece visible, dentro del viewport y alineado a su borde superior derecho
