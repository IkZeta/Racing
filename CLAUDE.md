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
