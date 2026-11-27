# Diseño

## Contexto

Ver `proposal.md` y los contratos en `specs/`. `LocalBrain` usa la posición actual del propio jugador cuando no encuentra una intercepción; `TestCPUBrain` comparte ese cerebro como fallback. El generador ya muestrea soportes y contactos con paredes y valida varias aristas mediante sondas físicas, pero el esquema actual no incluye una acción de escalada. La escalada del jugador requiere que la pared pertenezca al grupo de superficies escalables.

El catálogo contiene cuatro arenas: Sky Towers tiene un trampolín; Hazard Arena instancia Sky Towers y añade pinchos y un ventilador. Las miniaturas actuales son recursos gráficos separados, no capturas de la geometría. El panel `GAME RULES` existe y presenta texto estático; los controles son reasignables desde el Input Map.

## Objetivos / No objetivos

**Objetivos:**

- Reemplazar el objetivo de predicción únicamente después de más de 0,5 segundos continuos sin movimiento del globo durante el turno propio, y restaurar la predicción cuando se mueva.
- Hacer que las paredes laterales permitan escalada y salto de pared, y que la CPU pueda ejecutar rutas de escalada verificadas.
- Mantener los grafos deterministas, derivados de colisiones reales, tipados por acción e inspeccionables por arena.
- Retirar los objetos de prueba del contenido jugable, actualizar sus capturas y explicar reglas/controles desde el selector.

**No objetivos:**

- Cambiar velocidades, gravedad, puntuación, reglas, controles locales ni el protocolo remoto de desarrollo.
- Eliminar la implementación reutilizable de trampolines, corrientes de aire o pinchos si todavía tiene cobertura de prueba aislada.
- Añadir dependencias, introducir posiciones de nodos escritas a mano o rehacer el catálogo de arenas.

## Decisiones

### Distinguir el reposicionamiento de la predicción física

Contar el tiempo sin movimiento en el cerebro local durante el turno propio. Usar una tolerancia pequeña de velocidad para evitar ruido numérico; reiniciar el contador en cuanto el globo vuelva a moverse, cambie el turno o termine la partida. Al superar 0,5 segundos, dirigir el objetivo a la posición mundial actual del globo y resolver el destino con un nodo alcanzable cercano cuando exista un grafo. El fallback sin grafo usa el mismo objetivo. Las compuertas existentes de turno y contacto siguen vigentes. Al reanudarse el movimiento, volver a la predicción segura.

Alternativa considerada: forzar al predictor a devolver una intercepción para un globo quieto. Se descarta porque confunde un objetivo de movimiento con una intercepción física y puede inducir contactos no válidos.

### Tratar los límites laterales como superficies navegables

Marcar las paredes verticales de límites como escalables sin modificar sus colisiones ni los valores de movimiento. El generador ya puede muestrear contactos de pared; ampliar las sondas para mantener agarre y subir entre anclas. Añadir una intención interna `up` al CPU para acompañar `grab` durante una arista `CLIMB`; no añadir campos obligatorios al protocolo remoto. Las aristas de salto, caída, caída atravesando plataforma, dash y escalada solo se guardan tras alcanzar el nodo destino con la física vigente.

Como el esquema actual no reconoce `CLIMB`, incrementar su versión, mantener la carga compatible con los formatos anteriores y regenerar los cuatro grafos empaquetados. La validación informará nodos aislados/componentes inalcanzables y el dashboard permitirá revisar visualmente rutas y conteos.

Alternativa considerada: codificar escalada como una secuencia de salto o caminar. Se descarta porque no expresa la acción sostenida requerida por la mecánica y el ejecutor no podría reproducirla.

### Retirar instancias, no borrar mecánicas reutilizables

Quitar trampolines, ventiladores y pinchos de todas las escenas cargadas por el catálogo. Adaptar las pruebas que hoy dependen de esas instancias para usar fixtures aislados. Mantener los IDs del catálogo como se asumió en la propuesta; Hazard Arena actualmente hereda la geometría de Sky Towers, así que actualizar su nombre/descripción para no prometer los objetos retirados.

Alternativa considerada: borrar las clases y recursos de esos objetos. Se descarta porque su lógica todavía sirve para pruebas de interacción y no es necesario eliminarla para mantener las arenas limpias.

### Capturar miniaturas desde los niveles

Generar una imagen por arena desde su escena de geometría, sin HUD ni personajes dinámicos, al tamaño interno del juego y con filtrado nearest-neighbor. Enlazar cada captura desde `ArenaData` y revisar visualmente las cuatro imágenes junto con la vista del menú.

Alternativa considerada: seguir editando SVGs a mano. Se descarta porque permite que la miniatura vuelva a divergir del mapa y no cumple que sea una captura del nivel.

### Ampliar el panel existente como guía

Conservar el flujo del selector y el contenedor desplazable; cambiar la opción y el título a `HOW TO PLAY`. Organizar el contenido en reglas actuales y controles de ambos jugadores. Obtener las teclas activas desde los eventos de `InputMap` descritos por `PlayerActionCatalog`, no duplicar los valores predeterminados en texto; indicar “UNBOUND” si una acción no tiene tecla. Mantener el idioma inglés del menú actual y el scroll con teclado.

Alternativa considerada: crear una pantalla nueva separada. Se descarta porque duplica navegación y puede fragmentar las instrucciones y las reglas.

## Riesgos / Compensaciones

- [La velocidad del globo nunca compara como cero exacto] → Usar una tolerancia pequeña y probar duración continua, reinicio al moverse y el límite de 0,5 segundos.
- [Una pared límite no ofrece suficiente contacto o stamina para completar una arista] → Aceptarla solo después de una sonda física completa; omitirla y reportar nodos sin conexión.
- [Los grafos antiguos no conocen `CLIMB`] → Cargar formatos legados sin esa acción, versionar el esquema nuevo y regenerar todos los grafos empaquetados.
- [Las pruebas actuales esperan objetos de prueba dentro de Sky Towers o Hazard Arena] → Mantenerlas como fixtures aislados y añadir comprobaciones recursivas de que ninguna arena del catálogo los instancia.
- [Hazard Arena queda geométricamente igual a Sky Towers] → Mantener su ID por compatibilidad y actualizar nombre/descripción y miniatura para reflejar con claridad la geometría limpia compartida.
- [Una reasignación hace obsoletas las teclas escritas en la guía] → Leer Input Map al abrir/actualizar la pantalla y cubrir al menos una reasignación en pruebas.

## Plan de migración

1. Añadir soporte para la acción de escalada y el formato de grafo actualizado, conservando lectura de los formatos anteriores.
2. Activar escalada de límites, regenerar y validar todos los grafos, y revisar las rutas en el dashboard por arena.
3. Retirar instancias de prueba, actualizar el catálogo y generar las capturas correspondientes.
4. Ampliar la pantalla existente y su documentación; ejecutar las pruebas focalizadas y de integración.

No hay migración de partidas guardadas. Si un grafo nuevo falla su validación, Test CPU debe usar el fallback local existente e informar el motivo.
