# Spec Delta

## REMOVED Requirements

### Requirement: Intercambio de cerebros de CPU
**Reason**: El juego deja de ofrecer o ejecutar jugadores controlados automáticamente.
**Migration**: No hay reemplazo; cada partida se juega entre dos personas con los controles locales existentes.

### Requirement: Protocolo de observación y acción
**Reason**: El protocolo solo servía a clientes externos que tomaban decisiones de CPU.
**Migration**: Eliminar clientes y consumidores del protocolo; no se requiere migración para partidas locales.

### Requirement: Control del entorno por cliente
**Reason**: Los comandos de reinicio, avance, geometría y ruta pertenecen al entorno de simulación para agentes.
**Migration**: Usar el menú local para iniciar partidas; no hay API de simulación que sustituya esos comandos.

### Requirement: Fallback ante pérdida del puente
**Reason**: Sin cerebro remoto ni puente, no existe un control remoto del que recuperarse.
**Migration**: Ninguna; ambos jugadores controlan sus personajes localmente.

### Requirement: Simulación reproducible de episodios
**Reason**: La ejecución headless por episodios era exclusiva de pruebas de CPU y agentes.
**Migration**: Ejecutar las pruebas normales del juego; no se conserva un lanzador de episodios.

### Requirement: Resultados de episodio observables
**Reason**: Los eventos de episodio se emitían para los clientes de la simulación automatizada.
**Migration**: Las señales y el marcador normales de partida siguen siendo la fuente del resultado del juego.

### Requirement: Geometría y sondeo físico por arena
**Reason**: Exportar geometría y sondear movimiento solo servía al puente y a la navegación automatizada.
**Migration**: No hay consumidor en el juego local; no se añade una API sustituta.

### Requirement: Grafo de navegación por nivel
**Reason**: Los grafos solo se usaban para que la CPU eligiera rutas.
**Migration**: Eliminar los grafos y sus consumidores; el movimiento humano sigue usando la física normal de la arena.

### Requirement: Documentación del protocolo
**Reason**: Ya no habrá protocolo ni cliente que documentar.
**Migration**: La documentación vigente describe únicamente el juego local de dos jugadores.
