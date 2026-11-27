# Diseño

## Contexto

Ver la motivación en `proposal.md` y los contratos en `specs/cpu-ai-bridge/spec.md` y `specs/cpu-test-mode/spec.md`. `LocalBrain` ya trata el saque inicial por separado. En su turno, si no hay una intercepción descendente, actualmente fija el objetivo en la X y la Y actuales del jugador. `TestCPUBrain` usa este mismo cerebro local cuando no puede navegar a una intercepción. El predictor simula la trayectoria real y debe seguir declarando que no hay intercepción si el globo no cruza el nivel de contacto.

## Objetivos / No objetivos

**Objetivos:**

- Convertir el estado sin intercepción en una aproximación persistente y determinista a una posición segura relativa al globo.
- Compartir el fallback entre el cerebro normal y Test CPU.
- Recuperar la navegación predictiva en cuanto el globo vuelva a ofrecer una intercepción segura.
- Mantener separado el comportamiento del turno rival, que prioriza staging seguro y no tocar el globo.

**No objetivos:**

- Fabricar predicciones o modificar la simulación de trayectoria, la física, los límites de arena, la puntuación o el protocolo remoto.
- Cambiar la conducta del saque inicial, del modo local de dos jugadores ni los objetivos de intercepción que sí son válidos.

## Decisiones

### Separar aproximación sin predicción de la predicción física

Cuando no exista una intercepción válida durante el turno propio, usar la posición actual del globo para calcular un punto de aproximación acotado y reevaluarlo en cada decisión. La intención debe avanzar hacia ese punto aun si el globo permanece quieto; no se debe reemplazar la predicción con una trayectoria inventada.

Alternativa considerada: hacer que el predictor devuelva una intercepción artificial para un globo inmóvil. Se descarta porque confundiría una aproximación con un contacto físicamente previsto y ocultaría el estado real de la trayectoria.

### Compartir el fallback y conservar la seguridad de contacto

Mantener la conducta común en `LocalBrain`, que ya es el fallback de `TestCPUBrain`. En el estado sin intercepción, priorizar caminar hacia la aproximación y no iniciar dash o salto sólo para forzar un contacto. Recalcular la compuerta de contacto normal y dash usando la predicción de resultado del contacto: si pudiera lanzar el globo hacia abajo, suprimir el contacto mientras el CPU sigue reposicionándose. Cuando el predictor vuelva a encontrar una intercepción segura, volver a la ruta/intercepción normal y su compuerta vigente.

Alternativa considerada: duplicar el seguimiento en `TestCPUBrain`. Se descarta porque produciría diferencias entre modos y dejaría intacto el fallo del cerebro local normal.

### Mantener la prioridad por turno

Aplicar el nuevo objetivo sólo cuando el CPU tenga el turno. Durante el turno rival, conservar staging, evasión y supresión de contacto existentes. El saque inicial mantiene su rama actual de acercamiento directo.

Alternativa considerada: hacer que el CPU persiga el globo en todos los turnos. Se descarta porque acercaría el bot al contacto durante el turno rival y contradiría las reglas vigentes.

## Riesgos / Compensaciones

- [La posición del globo conduce al CPU contra un límite o una pared] → Limitar el objetivo a los límites transitables y mantener un fallback sin dash cuando no se encuentre una aproximación segura.
- [El globo empieza a moverse mientras el CPU se aproxima] → Reevaluar cada tick y dar prioridad inmediata a una intercepción descendente válida.
- [El seguimiento induce un toque ilegal] → Mantener la compuerta de contacto normal y dash activa durante el fallback y probar un contacto cuyo impulso previsto sea descendente.
- [Test CPU diverge del CPU normal] → Reutilizar `LocalBrain` como único responsable del fallback y probar los dos modos.
