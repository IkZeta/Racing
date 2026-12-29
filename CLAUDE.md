# Ráfaga · Claude Code

T043 a T046, T050 y T051 integradas. No repetirlas. Usa la versión pública sin activos privados para las mediciones. T053, T057 y T062 integradas. T063 y T064 conectadas al juego por Codex. Sigue con T067 y luego T061, T065 y T066 según las dependencias de roadmap/README.md. Consulta roadmap/referencia.md. Cada tarea incluye implementación, pruebas y documentación. Usa ramas separadas y conserva los cambios del usuario. Trabaja sobre origin/main actualizado y no dupliques entregas. Sin PR ni pushes a main. Codex Local integra y mantiene el tablero. No uses créditos de Tripo.

## Pre7

Revisa las asignaciones en roadmap/README.md. Puedes implementar simulación, IA, red y pruebas dentro de tu tarea. Evita ramas concurrentes sobre race.gd. Codex integra y mantiene la geometría, los materiales, la cámara, la presentación, las animaciones y los modelos privados. No repitas una tarea si ya hay una rama local o remota trabajándola. Parte de Pre7 con la integración de movilidad 07e38ab en main para T061. Preserva el salto, la salida de la bahía, el cruce bajo raíces, las entradas rise y dive y las dos ramas del bosque. Para T066 prueba restauración durante pilotaje y compatibilidad del estado 5 con LAN 4.

## Al iniciar la sesión y después de cada entrega

1. Comprueba `git status -sb`, conserva los cambios del usuario y ejecuta `git fetch origin`. Lee las versiones de `CLAUDE.md`, `roadmap/README.md` y `roadmap/tasks.json` de `origin/main` con `git show origin/main:ruta`. No cambies la rama del usuario si tiene trabajo pendiente.
2. Revisa las entregas pendientes con `git branch -r --no-merged origin/main`. Si ya hay trabajo en la rama asignada, revísalo antes de continuar. No dupliques una entrega que espera integración.
3. Sigue el orden y las dependencias del relevo en el roadmap. Usa una rama claude/ por tarea desde origin/main. No edites archivos asignados a otra tarea activa. Si tu siguiente tarea está bloqueada, elige otra independiente dentro del alcance autorizado.
4. Sube commits pequeños y verificables a tu rama. Indica el ID de tarea en los commits. Al entregar, incluye en el cuerpo del último commit las pruebas, el resultado y los límites de la validación. Comprueba el hash con `git ls-remote origin refs/heads/NOMBRE`. Codex revisa, integra y marca el cierre en main.
5. No necesitas que el usuario reenvíe cada entrega. Si todas las tareas están bloqueadas o pendientes de revisión, informa del motivo y espera. No declares mediciones sin hacerlas ni cambies el hardware de referencia para cerrar T014.

## Seguimiento opcional

En una sesión abierta con soporte para /loop, el usuario puede activar una revisión cada 20 minutos con el comando del roadmap. No crees temporizadores adicionales en cada iteración. El seguimiento termina cuando la sesión deja de ejecutarse.

## Pre8 · Coordinación de entregas

Codex Local ha iniciado tres sesiones independientes de Claude Code para T072 (claude/bahia-pre8, coast_art.gd), T073 (claude/animacion-pre8, runner.gd y adult_skin.gd) y T074 (claude/bosque-pre8, cherry_art.gd). Incluyen pruebas específicas. Esta ampliación del reparto de arte prevalece sobre Pre7. No duplicar estas ramas. T061 y T067 mantienen sus áreas y se integran tras revisar la entrega. T065 y T066 siguen en la cola de Claude. Codex integra y asume T070, T071, T075 y T076.

En este equipo, usar Godot con `--headless --audio-driver Dummy` en pruebas, importaciones y exportaciones. Las capturas con GPU solo se permiten en un escritorio aislado sin activarlo. Nunca abrir ventanas de juego sobre el trabajo del usuario, ni siquiera brevemente.

## Cierre de Pre8

T070 a T077 integradas. T061 y T067 integradas con la pantalla de ajustes. No duplicar las entregas. Continúa en ramas separadas con T065 y T066. Coordina cambios en race.gd, main.gd y hud.gd con Codex Local. Usa la versión de main que ya incluye los aros de surf (T077), LAN 5, instantáneas 6 y 7, los ajustes y la caché del HUD. Conserva las carpetas de datos de cada versión.

- T063 y T064. Partir de la conducción libre de 18dd2ee para probar giros en ambos sentidos, altura y salto en la bahía. Amplía la elección de salida y los obstáculos de excavación sin romper los atajos.
- T065, decisiones. Mide los accesos al agua, el acierto en las puertas de surf y vuelo, las dos entradas del bosque y las salidas voluntarias con las tres dificultades. Puedes preparar escenarios reproducibles en tests/routes/ mientras se estabiliza la dirección.
- T066, red y repetición. Verifica la restauración de saltos, inmersiones, aros y cruces bajo raíces. Ejecuta las pruebas ENet solo en localhost. Documenta cualquier incompatibilidad. T061 se ofrece en carrera individual. LAN sigue con conducción normal.

Usa siempre Godot con `--headless --audio-driver Dummy`. Para capturas de GPU en Windows, Codex Local usa tests/windows/capture.py en un escritorio independiente que permanece inactivo. Si falla el aislamiento, conserva el modo sin ventana.
