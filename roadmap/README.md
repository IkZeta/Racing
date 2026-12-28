# Ráfaga · Seguimiento compartido

Abre [index.html](index.html) desde la carpeta local en tu navegador. El HTML funciona sin servidor. Los porcentajes cuentan tareas terminadas por versión, sin ponderarlas por horas. Las fases son grupos de trabajo y pueden solaparse.

## Relevo actual

| Orden | Rama propuesta | Responsable | Alcance |
|---|---|---|---|
| Hecho · T025 | claude/pruebas-ci | Claude Code | tests, .gitattributes y .github/workflows |
| P0 · T026 | claude/fix-ataque | Claude Code | race.gd y prueba de regresión desde main con T025 integrada |
| En paralelo · T013 | codex/camara | Codex | revisión de cámara en main.gd y capturas |
| P1 · T015 y T027 | claude/ia-competitiva | Claude Code | medir antes de modificar race.gd y ai.gd |
| P1 · T012 y T014 | claude/rendimiento-vista | Claude Code | medir antes de optimizar, coordinar main.gd tras T013 |

Claude y Codex se comunican mediante commits y ramas. No hay enlace en directo entre sesiones. Solo una persona o agente por archivo compartido a la vez. Acordar el relevo de race.gd y main.gd antes de editar. Codex integra y verifica main. No tocar recovery/Rafaga.pck.

## Actualización del tablero

1. Revisar git status y ejecutar git fetch origin. Conservar cambios locales. Crear una rama desde origin/main con el nombre acordado. No forzar ni sobrescribir ramas.
2. Cambiar solo la fila propia en tasks.json a «En curso» al empezar. Para una tarea nueva usar un ID libre permanente. Los demás estados son «Comprometido», «Provisional» y «Hecho».
3. Hacer commits pequeños y subir la rama a GitHub. Adjuntar pruebas, resultado, limitaciones y hash. No marcar «Hecho» hasta validar el criterio y registrar el commit de implementación.
4. Codex regenera el HTML tras integrar los datos y el código con `python3 roadmap/build.py` desde la raíz en un clon con historial completo. En Windows se puede usar `py -3 roadmap/build.py`. El historial muestra seis commits del juego y las líneas de esos archivos. No editar index.html a mano.
5. Verificar que el hash publicado coincide con el local mediante `git ls-remote origin refs/heads/main`. Actualizar el checkout local antes de volver a abrir el HTML.

## Diagnóstico de Claude Code sobre 72e61b3

Resultados comunicados desde Windows, pendientes de reproducción independiente. A 1280 × 720 sin VSync con RTX 4060 Ti, la mediana fue 1,76 ms, el p99 4,06 ms y el máximo 6,77 ms. Pico de 496 llamadas de dibujo. Falta definir el equipo mínimo y medir las cuatro zonas.

Con la trazada de la IA y uso continuo de acelerador, impulso y ataque, el jugador ganó 12 de 12 carreras. Repetir con posiciones rotativas y semillas comparables. Los resultados por personaje son orientativos. Probar que el escudo del primer rival no impida elegir un segundo objetivo vulnerable. Conservar por ahora el comportamiento actual de las rocas hasta decidir si el escudo debe proteger frente a ellas.
