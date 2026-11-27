# Spec Delta

## ADDED Requirements

### Requirement: Mostrar métricas y conectividad del grafo
Durante Test CPU, el dashboard SHALL mostrar métricas del grafo cargado y señalar nodos aislados o regiones inalcanzables.

#### Scenario: Consultar las métricas de un grafo
- **WHEN** se carga el grafo de una arena en Test CPU
- **THEN** el dashboard muestra la arena, cantidad de nodos, cantidad de aristas y cantidad de aristas por tipo

#### Scenario: Detectar nodos aislados y regiones inalcanzables
- **WHEN** el grafo contiene nodos sin conexiones o componentes fuera de la zona transitable conectada
- **THEN** el dashboard informa esos nodos y componentes sin presentarlos como rutas válidas

#### Scenario: Inspeccionar cada arena
- **WHEN** se selecciona cada arena del catálogo en Test CPU
- **THEN** el overlay y las métricas corresponden a su propio grafo y geometría, sin mostrar datos de otra arena

#### Scenario: Confirmar transiciones frente a la geometría
- **WHEN** se inspecciona el grafo sobre una arena en el dashboard
- **THEN** se pueden distinguir nodos y aristas del fondo y comprobar visualmente que las aristas no atraviesan paredes y que las caídas atraviesan las plataformas unidireccionales correctas
