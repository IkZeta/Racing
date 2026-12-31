# Ráfaga · Seguimiento compartido

Abre [index.html](index.html) desde la carpeta local en tu navegador. El HTML funciona sin servidor. Los porcentajes cuentan tareas terminadas por versión, sin ponderarlas por horas. Las fases son grupos de trabajo y pueden solaparse.

## Oficina del equipo

Abre **Ráfaga Oficina** en el escritorio para usar la pizarra privada. En Windows también puedes ejecutar `python -B roadmap/oficina.pyw` con Python 3.11 o posterior desde el repositorio de integración con rama local `main`. El lanzador abre el navegador y escucha solo en 127.0.0.1. Se cierra tras diez minutos sin consultas ni encargos en curso. El HTML independiente permite recorrer la oficina, filtrar tareas y copiar prompts sin arrancar el servicio.

- Haz clic en la oficina para capturar el ratón: el cursor desaparece y la cámara lo sigue. Esc lo libera y abre Opciones, con sensibilidad, eje vertical invertido y accesos. Continuar vuelve a capturarlo. Tras pulsar Esc, el navegador puede tardar algo más de un segundo en permitirlo. Si no admite la captura, se mira arrastrando.
- Camina con WASD, corre con Mayús y mira con el ratón o las flechas. El aviso bajo el punto central dice qué abre E o el clic. G cambia las luces y la elección se recuerda, H vuelve al inicio y M abre el directorio. El plano de la izquierda lleva a cualquier puesto o pantalla.
- Las teclas 1 a 4 cambian entre Oficina, Tareas, Pizarra y Novedades. Ctrl+K o / abre el buscador de tareas, puestos y vistas. Ctrl+Intro envía el encargo. En móvil usa el control táctil. Si WebGL no está disponible aparece el directorio.
- Cada responsable tiene un puesto con color, objetos y persona propios, definidos en `crew` (`office_art.js`). Su monitor principal enseña el encargo en marcha o sus tareas. Si te acercas a alguien que no está ocupado, gira la silla y saluda.
- Los dos depósitos junto a la pantalla central muestran la cuota más baja de Codex y Claude, y abren Cuotas. La pizarra 3D enseña los seis últimos encargos.
- Opciones incluye la calidad de imagen. Automática baja la resolución si el equipo no llega a unas 40 imágenes por segundo. Ligera quita además el polvo y los haces de sol. Con movimiento reducido en el sistema no hay animaciones.
- La pantalla central abre Tareas. La pizarra de la derecha abre el formulario. La pantalla de la izquierda, frente a la pizarra, abre Novedades. Los puestos muestran asignaciones por versión. Solo la indicación «Pizarra en curso» identifica un encargo iniciado desde la oficina.
- Automático, la opción inicial, envía el encargo al agente libre con más cuota. Cuenta su ventana más baja, trata la falta de lectura como un 20 % y descarta a quien tenga un 5 % o menos. Con Ambos, quien tiene más cuota implementa y el otro revisa y propone pruebas. Cada agente recibe las cuotas y su papel en el encargo. Actividad muestra el reparto. Esto no reasigna las tareas del roadmap, que sigue coordinando Codex Local.
- Elige Automático, Codex, Claude o Ambos y pulsa Enviar. Cada destinatario recibe una sesión nueva de su CLI ya autenticada, con el texto del encargo y las instrucciones del proyecto. Los envíos consumen cuota y pueden editar archivos. Cada sesión trabaja en una copia de la rama local main con una rama propia. El plazo por sesión es de 45 minutos.
- Codex puede editar y probar el juego en su copia con `workspace-write`. En Windows, si falta el ajuste `windows.sandbox`, la pizarra usa `unelevated` solo para ese encargo. No modifica la configuración global. El lanzador indica la ruta de Godot y dirige el registro a `build/godot.log` dentro de la copia. Los cambios quedan para revisión local.
- Los encargos de Claude pueden ejecutar sin preguntar python, node, git add, git commit y Godot con `--headless --audio-driver Dummy`. Tienen bloqueado `git push`. Python y Node pueden ejecutar cualquier programa con tu usuario, así que estas reglas no son un aislamiento: envía solo encargos en los que confíes. La lista está en `CLAUDE_ALLOWED`, en `agents.py`.
- Consulta Actividad para ver la respuesta y la rama. Revisa los cambios con `git worktree list` y `git -C RUTA status`. El lanzador deja las copias para revisión. No integra cambios automáticamente. Conserva el historial y las copias en `%LOCALAPPDATA%\RafagaOffice`, fuera de los archivos publicados. El historial local es texto sin cifrar. Evita incluir secretos.
- Novedades reúne la última respuesta de Codex y de Claude y los commits recientes, integrados o en ramas pendientes. La pantalla de la oficina muestra un resumen. El contador de la pestaña y del título avisa de lo que no has leído y se conserva en `%LOCALAPPDATA%\RafagaOffice\seen.json`. Lee solo el repositorio de este equipo, sin descargar de GitHub. Una rama remota aparece después de un `git fetch`. Todos los commits usan el mismo autor de Git. Se atribuyen a Claude los que llevan su coautoría o están en una rama `claude/` y el resto a Codex. Una entrega integrada con otro hash puede seguir apareciendo como pendiente. El HTML independiente no contiene respuestas y muestra solo los últimos cambios del juego.
- Cuotas muestra la última lectura válida por ventana y su renovación. Se destaca el menor porcentaje restante en amarillo al 20 % y rojo al 5 %. Codex toma los últimos registros de uso locales. Claude informa al terminar encargos de la pizarra. Los consumos de otras sesiones pueden tardar en reflejarse. Una lectura caducada desaparece hasta la próxima actualización.

El generador incorpora Three.js 0.160.1 (MIT, licencia en `vendor/three.LICENSE`) y miniaturas de capturas propias de `capturas/`. El código de los monitores secundarios es ilustrativo. No hay vídeo en directo. Ejecuta `python -B roadmap/test_office.py` para comprobar los controles de acceso, el historial, las novedades y el reparto de encargos con agentes simulados y un repositorio temporal. `node roadmap/test_vista.mjs escena` y `node roadmap/test_vista.mjs uso` recorren la oficina en Edge o Chrome sin ventana y con datos simulados. Se pueden lanzar a la vez y aceptan una carpeta de capturas como segundo argumento.

La escena está en `office.js` (sala, luz, cámara) y `office_art.js` (materiales, personas y puestos). Todo se genera con código. `bake` une lo fijo en una malla por material y las sombras solo se recalculan cuando alguien gira en su silla. No ejecutes `build.py` desde una carpeta hermana del repositorio de integración: sustituye el tablero del escritorio.

## Entrega actual

[Pre8 y controles](../README.md) · [Perfil público de Pre6](../tests/bench/T053.md) · [Comparativa de IA anterior al desnivel](../tests/routes/README.md)

[Pre6, pruebas, límites y continuidad](continuidad.md) · [Referencia visual](referencia.md) · [Asfalto y bahía](capturas/pre6/orilla.png) · [Surf](capturas/pre6/surf.png)

Codex Local dirige e integra. Actualiza tasks.json y ejecuta python roadmap/build.py al empezar, avanzar y terminar cada tarea. En el equipo de integración el generador sustituye el HTML local de forma atómica. El sincronizador de Windows mantiene la consulta de main cada 60 segundos. Tras publicar, comprobar el hash de main y que git hash-object --no-filters del HTML del escritorio coincide con git rev-parse HEAD:roadmap/index.html.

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

### Cola de Claude Code tras Pre5

T036 a T046 integradas. T046 verificada en localhost. Codex Local conecta las escenas de T043 y T044 y dirige T047 a T049 y el arte. [Dirección visual](referencia.md). Usa worktrees separados desde origin/main. Incluye pruebas y documentación. Verifica cada push y continúa con la siguiente tarea independiente. T045 requiere Pre5 integrada. Codex conecta las escenas al menú. Evita main.gd, hud.gd y runner.gd.

| ID | Rama | Alcance |
|---|---|---|
| T043 | claude/repeticiones | replay/ y tests/. Escena independiente con pausa, avance por fotograma, velocidades 0,5×, 1× y 2× y cambio de corredor. |
| T044 | claude/entrenamiento | practice/ y tests/. Escena independiente con obstáculos y retos reiniciables de vuelo, surf, túnel y cable. |
| T045 | claude/rendimiento-pre5 | tests/bench/ y tests/. Medir tiempos de cuadro y optimizar cuellos de botella tras integrar Pre5. Documentar equipo, antes y después y aislar optimizaciones. |
| T046 | claude/sesion-lan | net/ y tests/. Crear y unir partida, correr con dos jugadores y gestionar desconexiones. Sin servidores públicos ni cambios de red del equipo. |
| T050 | claude/comparador-visual | Integrada. Comparador de siete vistas de Pre5 y Pre6. |
| T051 | claude/audio-velocidad | Integrada en 29ae7ad. Prueba de mezcla y silencio en tests/speed_audio_test.gd. |
| T053 | claude/perfil-pre6 | Tras T045 y Pre6 publicada. Solo tests/bench/ y tests/. Usar la misma RTX, configuración y vistas para comparar. Informar antes de tocar el renderizado. |
| T057 | claude/rutas-abiertas | Tras T054. Solo tests/routes/ y tests/routes_test.gd. Comparar IA, cambios de superficie y restauración. |

### Reparto Pre7

T053, T057 y T062 integradas. T063 y T064 conectadas al juego. Continuar con T067 y T061 desde Pre7. Antes de trabajar en race.gd hay que partir de la última entrega integrada que lo modifica. Las tareas de vuelo y excavación comparten una interfaz de movimiento. Acordar los campos de entrada antes de cambiar el protocolo.

| Tarea | Rama | Alcance |
|---|---|---|
| T062 | claude/desnivel-pre7 | Salto obligatorio para entrar desde tierra. Race.sea_drop(distance) devuelve el desnivel positivo. Altura relativa a la superficie. Ajustar pruebas y la decisión de salto de la IA. |
| T063 y T064 | claude/movilidad-pre7 | Control de movimiento por modo. Módulo independiente y pruebas antes de conectarlo. |
| T061 | claude/navegacion-pre7 | Tras T062, navegación en dos dimensiones, progreso y puertas. Codex conserva la geometría de T055. |
| T065 | claude/ia-pre7 | Tras T057 y las interfaces de movimiento. Decisiones de IA. |
| T066 | claude/red-pre7 | Comprobar entradas, restauración y repetición con el protocolo actualizado. |
| T067 | claude/hud-pre7 | Medir y optimizar el coste del HUD. Mantener el diseño y los avisos de ruta. |
| T056, T068 y T069 | codex-local/costa-pre7 | Terreno, dirección visual, cámara, pruebas y versión Windows. T020 y T052 para los tres modelos privados. |

T024 validada en local con ENet sobre UDP. El prototipo se ejecuta en tests/net_local.sh y está separado de la carrera offline. T029 espera a T020. Codex mantiene la integración del arte y las versiones de Windows.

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

## Pre8 · Coordinación de entregas

Codex Local ha iniciado tres sesiones independientes de Claude Code para T072 (claude/bahia-pre8, coast_art.gd), T073 (claude/animacion-pre8, runner.gd y adult_skin.gd) y T074 (claude/bosque-pre8, cherry_art.gd). Incluyen pruebas específicas. Esta ampliación del reparto de arte prevalece sobre Pre7. No duplicar estas ramas. T061 y T067 mantienen sus áreas y se integran tras revisar la entrega. T065 y T066 siguen en la cola de Claude. Codex integra y asume T070, T071, T075 y T076.

En este equipo, usar Godot con `--headless --audio-driver Dummy` en pruebas, importaciones y exportaciones. Las capturas con GPU solo se permiten en un escritorio aislado sin activarlo. Nunca abrir ventanas de juego sobre el trabajo del usuario, ni siquiera brevemente.

## Cierre de Pre8

T070 a T077 integradas. T061 y T067 integradas con la pantalla de ajustes. No duplicar las entregas. Continúa en ramas separadas con T065 y T066. Coordina cambios en race.gd, main.gd y hud.gd con Codex Local. Usa la versión de main que ya incluye los aros de surf (T077), LAN 5, instantáneas 6 y 7, los ajustes y la caché del HUD. Conserva las carpetas de datos de cada versión.

- T063 y T064. Partir de la conducción libre de 18dd2ee para probar giros en ambos sentidos, altura y salto en la bahía. Amplía la elección de salida y los obstáculos de excavación sin romper los atajos.
- T065, decisiones. Mide los accesos al agua, el acierto en las puertas de surf y vuelo, las dos entradas del bosque y las salidas voluntarias con las tres dificultades. Puedes preparar escenarios reproducibles en tests/routes/ mientras se estabiliza la dirección.
- T066, red y repetición. Verifica la restauración de saltos, inmersiones, aros y cruces bajo raíces. Ejecuta las pruebas ENet solo en localhost. Documenta cualquier incompatibilidad. T061 se ofrece en carrera individual. LAN sigue con conducción normal.

Usa siempre Godot con `--headless --audio-driver Dummy`. Para capturas de GPU en Windows, Codex Local usa tests/windows/capture.py en un escritorio independiente que permanece inactivo. Si falla el aislamiento, conserva el modo sin ventana.
