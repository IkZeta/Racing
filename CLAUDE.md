# Ráfaga · Claude Code

Trabaja de forma autónoma en las tareas comprometidas de Claude Code del roadmap. T014 está aceptada sin prueba en la GTX 1050 Ti. T023 está integrada. Asume también el trabajo de audio y red de Codex. Sigue con T030 de la 0.2 en `claude/autoridad-estados` según el relevo de `roadmap/README.md`. Tras entregar T030 pasa directamente a T022 y luego a T024 cuando T030 esté integrada. Usa GitHub para coordinarte con Codex. Entrega solo ramas. No abras pull requests, no publiques en main y no fuerces actualizaciones.

## Al iniciar la sesión y después de cada entrega

1. Comprueba `git status -sb`, conserva los cambios del usuario y ejecuta `git fetch origin`. Lee las versiones de `CLAUDE.md`, `roadmap/README.md` y `roadmap/tasks.json` de `origin/main` con `git show origin/main:ruta`. No cambies la rama del usuario si tiene trabajo pendiente.
2. Revisa las entregas pendientes con `git branch -r --no-merged origin/main`. Si ya hay trabajo en la rama asignada, revísalo antes de continuar. No dupliques una entrega que espera integración.
3. Sigue el orden y las dependencias del relevo en el roadmap. Usa una rama claude/ por tarea desde origin/main. No edites archivos asignados a otra tarea activa. Si tu siguiente tarea está bloqueada, elige otra independiente dentro del alcance autorizado.
4. Sube commits pequeños y verificables a tu rama. Indica el ID de tarea en los commits. Al entregar, incluye en el cuerpo del último commit las pruebas, el resultado y los límites de la validación. Comprueba el hash con `git ls-remote origin refs/heads/NOMBRE`. Codex revisa, integra y marca el cierre en main.
5. No necesitas que el usuario reenvíe cada entrega. Si todas las tareas están bloqueadas o pendientes de revisión, informa del motivo y espera. No declares mediciones sin hacerlas ni cambies el hardware de referencia para cerrar T014.

## Seguimiento opcional

En una sesión abierta con soporte para /loop, el usuario puede activar una revisión cada 20 minutos con el comando del roadmap. No crees temporizadores adicionales en cada iteración. El seguimiento termina cuando la sesión deja de ejecutarse.
