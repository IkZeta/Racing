# Ráfaga — Copa del Alba

[Roadmap compartido y reparto de tareas](roadmap/README.md) · Abre `roadmap/index.html` en el navegador para ver el tablero interactivo.

Abre project.godot con Godot 4.7.2 y pulsa F5. La escena genera el circuito y las criaturas con GDScript. La versión editable recuperada está en ab945d4. Conserva intacto recovery/Rafaga.pck.

Selecciona con A/D y pulsa Enter. W acelera, S frena y A/D giran. Espacio salta, Shift impulsa, F ataca y E evoluciona al reunir energía. Esc pausa, R reinicia y M silencia.

## Pruebas y compilación

Desde la raíz, con las plantillas oficiales de Godot 4.7.2 instaladas, ejecuta en Bash

```sh
godot --headless --import
timeout 45 godot --headless --script tests/race_test.gd
timeout 45 godot --headless --script tests/game_test.gd
mkdir -p build
godot --headless --export-release "Windows Desktop" build/Rafaga.exe
godot --headless --main-pack build/Rafaga.pck --quit-after 10
```

Comprueba que los 12 corredores terminen en etapa 2 y que la segunda prueba muestre PASS sin errores. Distribuye juntos Rafaga.exe y Rafaga.pck. La validación en Windows y la medición de FPS requieren una prueba gráfica.

## Colaboración

Trabaja desde main actualizado y usa una rama por tarea. Separa los cambios en race.gd (simulación), runner.gd (criaturas), track.gd (circuito) y main.gd (integración). Race.step admite comandos externos por índice de corredor. La red y la sincronización aún están pendientes.
