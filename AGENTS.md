# Ráfaga

Consulta roadmap/README.md y roadmap/tasks.json al coordinar tareas. Respeta las asignaciones y conserva el PCK original. Codex Local actualiza roadmap/tasks.json al empezar, avanzar y terminar cada tarea, incluidas las entregas de Claude. Ejecuta python roadmap/build.py en cada cambio y tras integrar código. Verifica el HTML del escritorio frente al blob publicado de roadmap/index.html. Conserva los activos privados fuera de Git. Verifica los pushes comparando el hash remoto.

Al iniciar una sesión de Ráfaga y antes de cerrar una integración, consulta main y las ramas claude/ con git ls-remote. Trae las ramas nuevas con refspec explícito si el clon solo sigue main. Revisa alcance, diferencias y resultados de pruebas de cada entrega antes de integrarla. Publica el progreso en el tablero. Trabajamos solo con ramas, sin pull requests. No des por activa una sesión de Claude por el mero hecho de haberle asignado una tarea.

En este equipo, usar Godot con `--headless --audio-driver Dummy` en pruebas, importaciones y exportaciones. Las capturas con GPU solo se permiten en un escritorio aislado sin activarlo. Nunca abrir ventanas de juego sobre el trabajo del usuario, ni siquiera brevemente.
