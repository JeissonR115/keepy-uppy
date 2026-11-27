# Propuesta

## Por qué

La CPU puede dejar de acercarse cuando la predicción no encuentra una intercepción, especialmente si el globo queda inmóvil. Además, las rutas no representan la escalada de los límites, las arenas contienen objetos de prueba que ya no se quieren, y sus miniaturas no son capturas fieles de los niveles. El selector inicial también necesita explicar cómo jugar, no solo enumerar las reglas.

## Qué cambia

- Si el globo permanece con velocidad cero por más de 0,5 segundos durante el turno de la CPU, dirigir el objetivo a su posición actual en vez de a una intercepción calculada; conservar la seguridad de contacto y el comportamiento del turno rival.
- Hacer transitables mediante escalada y salto de pared los límites laterales; incluir sus nodos y movimientos en grafos derivados de geometría y validados con la física vigente. Cada arista tendrá un tipo ejecutable y los diagnósticos identificarán nodos aislados o inalcanzables.
- Retirar de todas las arenas jugables los objetos de prueba: trampolines, ventiladores y pinchos. Mantener sus mecanismos reutilizables solo donde sigan cubiertos por pruebas aisladas.
- Reemplazar las miniaturas del selector por capturas pixel-art de la geometría real de cada nivel.
- Renombrar `GAME RULES` a `HOW TO PLAY` y mostrar ahí las reglas vigentes, las acciones de ambos jugadores y sus teclas configuradas.

No se cambian las reglas de puntuación ni los valores de la física. Se asume que “chusos” se refiere a pinchos, que se retiran los objetos de todas las arenas del catálogo sin eliminar sus entradas, y que el contenido de la interfaz sigue en inglés como el menú actual.

## Capacidades

### Nuevas capacidades

- `arena-content`: define qué objetos de prueba pueden aparecer en las arenas jugables.
- `arena-navigation`: define nodos y transiciones derivados de geometría, incluidas las paredes escalables y los diagnósticos del grafo.
- `gameplay-guide`: define el acceso desde el selector y el contenido de reglas, acciones y controles configurados.

### Capacidades modificadas

- `cpu-ai-bridge`: seguimiento de la posición actual del globo inmóvil después de 0,5 segundos, sin abandonar las reglas de contacto.
- `cpu-test-mode`: navegación y respuesta al globo inmóvil coherentes con el cerebro local.
- `player-control`: los límites laterales válidos permiten salto de pared y escalada.
- `pixel-art-presentation`: las miniaturas representan fielmente la geometría de cada arena.

## Impacto

Se afectan `LocalBrain`, `TestCPUBrain`, el generador y las sondas de movimiento del grafo, las escenas y recursos del catálogo de arenas, las miniaturas, `PlayerCountMenu`, pruebas y documentación de CPU, niveles, controles e interfaz. No se requieren dependencias nuevas. Las pruebas deben conservar cobertura de las mecánicas retiradas de las arenas mediante fixtures aislados, no mediante objetos activos en mapas jugables.
