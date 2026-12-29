# Ráfaga · Claude Code

T043 a T046, T050 y T051 integradas. No repetirlas. Usa la versión pública sin activos privados para las mediciones. Continúa por T053 y después T057 según las dependencias de roadmap/README.md. Consulta roadmap/referencia.md. Cada tarea incluye implementación, pruebas y documentación. Usa ramas separadas y conserva los cambios del usuario. Trabaja sobre origin/main actualizado y no dupliques entregas. Sin PR ni pushes a main. Codex Local integra y mantiene el tablero. No uses créditos de Tripo.

## Al iniciar la sesión y después de cada entrega

1. Comprueba `git status -sb`, conserva los cambios del usuario y ejecuta `git fetch origin`. Lee las versiones de `CLAUDE.md`, `roadmap/README.md` y `roadmap/tasks.json` de `origin/main` con `git show origin/main:ruta`. No cambies la rama del usuario si tiene trabajo pendiente.
2. Revisa las entregas pendientes con `git branch -r --no-merged origin/main`. Si ya hay trabajo en la rama asignada, revísalo antes de continuar. No dupliques una entrega que espera integración.
3. Sigue el orden y las dependencias del relevo en el roadmap. Usa una rama claude/ por tarea desde origin/main. No edites archivos asignados a otra tarea activa. Si tu siguiente tarea está bloqueada, elige otra independiente dentro del alcance autorizado.
4. Sube commits pequeños y verificables a tu rama. Indica el ID de tarea en los commits. Al entregar, incluye en el cuerpo del último commit las pruebas, el resultado y los límites de la validación. Comprueba el hash con `git ls-remote origin refs/heads/NOMBRE`. Codex revisa, integra y marca el cierre en main.
5. No necesitas que el usuario reenvíe cada entrega. Si todas las tareas están bloqueadas o pendientes de revisión, informa del motivo y espera. No declares mediciones sin hacerlas ni cambies el hardware de referencia para cerrar T014.

## Seguimiento opcional

En una sesión abierta con soporte para /loop, el usuario puede activar una revisión cada 20 minutos con el comando del roadmap. No crees temporizadores adicionales en cada iteración. El seguimiento termina cuando la sesión deja de ejecutarse.
