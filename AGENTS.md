# Ráfaga

Consulta roadmap/README.md y roadmap/tasks.json al coordinar tareas. Respeta las asignaciones y conserva el PCK original. Tras integrar cambios del juego o del tablero, regenera roadmap/index.html con python3 roadmap/build.py y comprueba el resultado. Verifica los pushes comparando el hash remoto.

Al iniciar una sesión de Ráfaga y antes de cerrar una integración, consulta main y las ramas claude/ con git ls-remote. Trae las ramas nuevas con refspec explícito si el clon solo sigue main. Revisa alcance, diferencias y resultados de pruebas de cada entrega antes de integrarla. Publica el progreso en el tablero. Trabajamos solo con ramas, sin pull requests. No des por activa una sesión de Claude por el mero hecho de haberle asignado una tarea.
