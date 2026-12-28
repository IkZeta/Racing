# Ráfaga · Seguimiento compartido

Abre [index.html](index.html) desde la carpeta local en tu navegador. El HTML funciona sin servidor. Los porcentajes cuentan tareas terminadas por versión, sin ponderarlas por horas. Las fases son grupos de trabajo y pueden solaparse.

## Relevo de las versiones 0.1 y 0.2

Usamos solo ramas, sin pull requests. El estado de cierre lo indica tasks.json en main. La tabla fija las dependencias y qué archivos puede tocar cada agente. Cada participante revisa las novedades al iniciar una sesión y tras cada entrega.

| Tarea | Rama | Responsable | Dependencia y alcance |
|---|---|---|---|
| T025 | claude/pruebas-ci | Claude Code | Pruebas y automatización integradas |
| T026 | claude/fix-ataque | Claude Code | Selección vulnerable integrada. El escudo sigue sin proteger de las rocas |
| T015 | claude/comparar-corredores | Claude Code | [Medición base](../tests/bench/T015.md) tras T026. Simulación en tests/ |
| T012 | claude/perfil-windows | Claude Code | [Perfil medido en RTX 4060 Ti](../tests/bench/T012.md) con Godot 4.7.2 |
| T027 | claude/ia-competitiva | Claude Code | [Tres dificultades comparadas](../tests/bench/T027.md) e integradas con [selector](capturas/dificultad.png) |
| T014 | claude/rendimiento-vista | Claude Code | [Optimización integrada](../tests/bench/T014.md). Aceptada sin prueba en GTX 1050 Ti |
| T013 | codex/camara | Codex | Visibilidad, pruebas y capturas |
| T016 | codex/defensas | Codex | Pruebas elementales en tests/element_test.gd |
| T017 | codex/objetivo | Codex | Consulta compartida de objetivo en race.gd y lectura en hud.gd |
| T028 | codex/controles | Codex | Foco, mando y entradas en main.gd tras T013 |
| T018 | codex/validacion-windows | Pruebas y Codex | [Candidata probada en Windows](../tests/windows/README.md) |
| T021, T031 | codex/jugabilidad-02 | Codex | Escenarios, esquivas y bloqueo en la 0.2 |
| T023 | claude/repeticion-entradas | Claude Code | Pruebas de repetición integradas |
| T030 | claude/autoridad-estados | Claude Code | Autoridad de la simulación y restauración en memoria tras T023 |
| T032 | codex/crecimiento | Codex | Modelos, menú y pruebas de las tres etapas |

### Trabajo transferido de Codex a Claude Code

- Tras subir T030, sin esperar revisión, implementar T022 en `claude/pisadas-superficies` desde origin/main. Cambiar effects.gd y pruebas de audio en tests/. Diferenciar las pisadas de los cuatro sectores con síntesis propia, conservar silenciamiento y pausa y comprobar la mezcla. Evitar tocar menú o personajes.
- Cuando T030 esté integrada, implementar T024 en `claude/prototipo-enet` desde origin/main. Prototipo aislado en net/ y tests/, servidor local y dos clientes, latencia simulada, tres vueltas y clasificación coherente. Sin conexiones públicas ni cambios del menú. Documentar ejecución y límites.
- No esperar entre entregas independientes. Codex integra y publica versiones de Windows.

### Entregas y próximos pasos

- T014 aceptada por decisión del responsable. Integrada la entrega `13be358`. No hace falta esperar al equipo de referencia. El objetivo de 60 FPS en la GTX 1050 Ti queda sin verificar.
- T023 integrada en `291a24b`. Las 18 comprobaciones pasaron con Godot 4.7.2. La repetición se comprobó en la misma máquina y versión.
- **Claude Code puede empezar T030 ahora** en `claude/autoridad-estados` desde origin/main. Limitar los cambios a la simulación (`race.gd` si es necesario), un módulo de autoridad independiente y sus pruebas y documentación en tests/. Admitir un puesto local distinto de cero, órdenes por paso numerado a 60 Hz y entradas validadas. Rechazar puestos o pasos inválidos, valores no finitos y órdenes mal formadas. Restaurar una instantánea completa en memoria con una amenaza pendiente y con recarga y verificar la misma clasificación al continuar. Detectar también grabaciones truncadas. Mantener la compatibilidad de Race.step y los resultados de T023. Sin red, ENet, arte, menú, tablero ni cambios de equilibrio. T029 espera a T020.
- Codex desarrolla T032 en `runner.gd`, `main.gd`, `hud.gd` y pruebas de crecimiento y previsualización. El aspecto de cada etapa se puede probar sin modificar la simulación.
- T018 y T019 completadas. [0.1 RC1 y sus límites](../tests/windows/README.md). La primera prueba de 0.2 incluye [escenarios y defensa activa](capturas/README.md). En T020 se mantiene la escala de la primera versión con [materiales de fantasía para Brasa](arte/Brasa.md).
- [Capturas a 720p](capturas/README.md) de T013, T017, T027 y T028. La prueba de mando usa eventos sintéticos.

### Seguimiento en la sesión local de Claude

En Claude Code, si se desea comprobar novedades automáticamente, ejecutar una vez por sesión abierta y con conexión a GitHub:

```text
/loop 20m Ejecuta git fetch origin, lee git show origin/main:CLAUDE.md y el relevo de origin/main. Revisa tus ramas y continúa la siguiente tarea autorizada y desbloqueada sin duplicar trabajos ni abrir PR.
```

El comando consume recursos de la sesión local. Ni la descarga del HTML ni un push de Git arrancan agentes. Codex integra durante sus sesiones activas. No tocar recovery/Rafaga.pck.

### T014 · Objetivo de referencia pendiente de medición opcional

Windows 11, Intel Core i5-8400, GeForce GTX 1050 Ti de 4 GB y 8 GB de RAM. Objetivo de 60 FPS a 1280 × 720 con doce corredores y tres vueltas. Medir con la misma versión y configuración por sector, registrar mediana, p99 y proporción de fotogramas por encima de 16,67 ms. Adjuntar las condiciones y resultados. La aceptación de la entrega se basa en los resultados de la RTX 4060 Ti y en la dispensa acordada.

## Actualización del tablero

1. Revisar git status y ejecutar git fetch origin. Conservar cambios locales. Crear una rama desde origin/main con el nombre acordado. No forzar ni sobrescribir ramas.
2. Codex actualiza el estado «En curso» cuando hay trabajo confirmado. Las ramas de Claude se limitan a su alcance para evitar conflictos en el tablero. Para una tarea nueva usar un ID libre permanente. Los demás estados son «Comprometido», «Provisional» y «Hecho».
3. Hacer commits pequeños y subir la rama a GitHub. Adjuntar pruebas, resultado, limitaciones y hash. No marcar «Hecho» hasta validar el criterio y registrar el commit de implementación.
4. Codex regenera el HTML tras integrar los datos y el código con `python3 roadmap/build.py` desde la raíz en un clon con historial completo. En Windows se puede usar `py -3 roadmap/build.py`. El historial muestra seis commits del juego y las líneas de esos archivos. No editar index.html a mano.
5. Verificar que el hash publicado coincide con el local mediante `git ls-remote origin refs/heads/main`. Actualizar el checkout local antes de volver a abrir el HTML.

## Histórico · Diagnóstico de Claude Code sobre 72e61b3

Resultados comunicados desde Windows, pendientes de reproducción independiente. A 1280 × 720 sin VSync con RTX 4060 Ti, la mediana fue 1,76 ms, el p99 4,06 ms y el máximo 6,77 ms. Pico de 496 llamadas de dibujo. El perfil posterior por zona está en [T012](../tests/bench/T012.md).

Con la trazada de la IA y uso continuo de acelerador, impulso y ataque, el jugador ganó 12 de 12 carreras. T015 y T027 repitieron la comparación con posiciones rotativas y semillas reproducibles. T026 comprobó que un primer rival con escudo permite elegir un segundo objetivo vulnerable. El escudo sigue sin proteger contra las rocas.
