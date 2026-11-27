# Design

## Context

Ver `proposal.md` para la motivación y las especificaciones de esta propuesta
para los comportamientos requeridos. Actualmente `PlayerCountMenu` intenta
cambiar el modo antes de iniciar una arena, pero `MatchManager` rechaza cambiar
el modo mientras una ronda está activa. `PauseMenu` emite la señal para abrir el
selector al confirmar una acción titulada reinicio, sin cerrar explícitamente el
estado de pausa ni abandonar la partida activa. Eso deja el selector visible
pero sin capacidad de cambiar de modo.

La IA recibe `expected_balloon_player_id` desde el estado autoritativo. La
utilidad ya filtra contactos fuera de turno y busca una recuperación futura,
pero esa relación necesita verificarse desde una escena real y usar un objetivo
que siga siendo útil cuando el globo o el rival se alejan.

## Goals / Non-Goals

**Goals:**

- Ofrecer una salida inequívoca de una partida activa al selector y restablecer
  pausa, foco, overlays e input antes de elegir otra partida.
- Mantener una única fuente de verdad para el turno de la CPU: el jugador
  esperado por `MatchManager`.
- Elegir reposicionamiento fuera de turno con rutas válidas y con progreso
  observable hacia una recuperación futura.

**Non-Goals:**

- Rediseñar las reglas de punto, falta, saque, prioridad o colisiones.
- Dar a la CPU permiso para tocar el globo fuera de turno.
- Cambiar la física, añadir aprendizaje automático o convertir la CPU en un
  oponente competitivo mediante ajuste de semillas.

## Decisions

### Separar abandonar la partida de reiniciarla

El menú de pausa tendrá una acción explícita para volver al selector, distinta
del reinicio de la misma partida. La transición cerrará el menú de pausa y sus
pantallas hijas antes de abrir `PlayerCountMenu`; el selector podrá establecer
el modo elegido porque el estado activo se habrá terminado o reiniciado de
forma controlada antes de ese cambio. Esto evita reutilizar una señal de
"reinicio" para dos operaciones incompatibles.

Alternativa considerada: permitir `set_match_mode()` durante una partida
activa. Se descarta porque cambiar proveedores de entrada y la IA a mitad de
una ronda puede dejar comandos, contactos pendientes o puntuación parcial.

### Confirmar el turno en los límites de decisión

La comprobación de elegibilidad usará el identificador de jugador esperado de
la observación autoritativa y el identificador del jugador controlado, sin
inferir el turno desde la posición, prioridad, saque o último toque. Al recibir
un cambio de turno, el controlador limpiará cualquier borde de acción/contacto
que ya no sea compatible y calculará una nueva decisión.

Alternativa considerada: invertir heurísticas de dirección o intercambiar P1 y
P2 dentro del evaluador. Se descarta porque oculta errores de identidad y rompe
la misma política para episodios offline.

### Reposicionamiento fuera de turno por objetivo futuro alcanzable

Mientras el rival es el jugador esperado, la IA puntuará posiciones de soporte
alcanzables próximas a muestras futuras de la trayectoria. La distancia del
rival y las estimaciones locales solo ajustarán el coste. Si la trayectoria no
ofrece una ruta útil, la IA conservará una recuperación segura; nunca emitirá
una acción de contacto fuera de turno. El rastreador de progreso e invalidación
temporal existente evitarán repetir una ruta estancada.

Alternativa considerada: seguir directamente al rival o al globo. Se descarta
porque puede cruzar zonas imposibles, generar contactos ilegales o ignorar la
geometría del mapa.

### Pruebas por transición y por regla autoritativa

Las pruebas de escena cubrirán volver desde pausa y desde ganador, iniciar de
nuevo ambos modos y comprobar overlays, pausa e input. Las pruebas de utilidad
y escena de IA fijarán los dos sentidos del turno, un objetivo lejano alcanzable
fuera de turno, cambios de turno y ausencia de acción de contacto fuera de
turno. Las pruebas conservarán `MatchManager` como dueño de contactos, faltas y
puntuación.

## Risks / Trade-offs

- [Una salida deja la partida aún activa] → Encapsular la transición en una
  operación de salida que limpie pausa y fuentes de entrada antes de mostrar el
  selector, y probar cambios de modo consecutivos.
- [Una ruta futura se vuelve obsoleta por un toque real] → Recalcular tras cada
  decisión y cada cambio de turno; invalidar progreso estancado mediante el
  rastreador existente.
- [La CPU se acerca demasiado y provoca una falta] → Mantener la elegibilidad de
  contacto como filtro duro y dejar la validación final a las reglas existentes.

## Migration Plan

No requiere migración de datos. Durante el desarrollo, probar primero el flujo
de salida/reinicio con ambos modos; después ejecutar pruebas de IA, contacto,
turnos, puntuación y los partidos tácticos existentes. Si la nueva salida
presenta una regresión, se puede restaurar el menú de pausa previo sin tocar
estado guardado ni recursos de arenas.
