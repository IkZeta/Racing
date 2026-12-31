# Pruebas

Con Godot 4.7.2, desde la raíz y en Bash (Git Bash en Windows):

```sh
tests/run.sh /ruta/a/godot
```

El script importa los recursos, ejecuta en paralelo cada `tests/*_test.gd` y sale con código 1 si algo falla. También comprueba el propio arnés: `tests/selftest/pass*.gd` debe salir con 0 y `tests/selftest/fail_*.gd` con 1.

Una prueba suelta: `godot --headless --script tests/world_test.gd`.

## Añadir una prueba

Crea `tests/<nombre>_test.gd`, hereda de `res://tests/harness.gd` e implementa `run()`. Usa `check(condición, mensaje)`, que registra el fallo y continúa. Un `assert`, un error de script o del motor, o superar `time_limit` (45 s) también terminan con código 1. Los avisos no cuentan como fallo. Un bucle infinito que no ceda fotogramas lo corta `run.sh` a los 60 s.

## Pisadas por superficie

`tests/steps_test.gd` comprueba que las cuatro pisadas se distinguen, tienen un volumen parecido, quedan por debajo de los avisos y respetan salto, aturdimiento, pausa y silencio. También mide la mezcla en el bus. Para escucharlas, guarda en build/ un WAV por zona a velocidad de carrera:

```sh
mkdir -p build
godot --headless --script tests/steps_test.gd -- --wav
```

## Sonidos de vuelo, túnel, surf y cable

`tests/travel_sound_test.gd` mide que los cuatro bucles se distinguen, no chasquean al repetirse y quedan por debajo de los avisos. Comprueba el fundido, la pausa, el silencio y que solo suena la modalidad activa. Con `-- --wav` guarda uno de cada en build/, igual que `steps_test.gd`.

## La isla

La prueba `tests/island_road_test.gd` comprueba el ancho y la continuidad del asfalto y la llegada de las doce especies. Para las seis vistas de la carretera y la plaza usa el escritorio inactivo con `python tests/windows/capture.py island_road_test.gd` y la variable `GODOT` apuntando al ejecutable de Windows.

`tests/world_test.gd` comprueba el relieve, la costa, la cornisa, los viaductos, la red de rutas (cruces, nudos y senderos sin cortes), las construcciones y los cables, además de qué especies entran en cada ruta, los bloqueos, los rescates y que todas las rutas llegan a la meta con tiempos parejos. `tests/world_scene_test.gd` recorre la escena desde el título y admite `--captures`. `tests/world/bench.gd` se lanza por partes: `routes 0 6`, `races 1 12` o `map ruta.png`. `tests/world/dump.gd` y `tests/world/preview.js` dibujan la isla en la CPU, sin ventana. `tests/world_feel_test.gd` comprueba derrape, rebufo, pirueta, música y reacciones. Reglas y límites en `world/README.md`.

## Copas, combate y carrera completa

`world_canopy_test.gd` completa las tres arboledas con cinco especies. `world_combat_test.gd` cubre aviso, bloqueo, esquiva y ventajas. `world_tour_test.gd` sigue dos carreras completas y comprueba que la cámara no pierde al corredor ni entra en el suelo. `world_perf_test.gd` mide el coste por fotograma: solo es válido con GPU, mediante `capture.py`.

## Modos de la isla

`world_state_test.gd` restaura carreras a medias y rechaza estados imposibles. `trial_test.gd` cubre marcas, fantasma y archivos dañados. `tape_test.gd` y `replay_scene_test.gd` cubren las repeticiones. `world_practice_test.gd` supera las once lecciones con órdenes y comprueba que acelerar sin más no basta. `lan_test.gd` y `lan_leave_test.gd` abren dos copias del juego en un proceso, solo por 127.0.0.1, con retraso y pérdidas simuladas. `lan_guard_test.gd` envía datos rotos y atrasados. `modes_test.gd`, `mode_scenes_test.gd` y `mode_switch_test.gd` recorren los modos desde el título.

Lanza las capturas de una en una. Dos procesos con la misma caché de sombreadores pueden dejar el suelo en gris.

## Windows sin interrupciones

Usa `--headless --audio-driver Dummy` para la simulación, la importación y la exportación. La prueba `settings_test.gd` utiliza un archivo temporal y el arnés desactiva la lectura de los ajustes del jugador.

Para comprobar una vista con OpenGL, en PowerShell define `$env:GODOT` con la ruta absoluta del ejecutable de consola. Ejecuta `python tests/windows/capture.py world_scene_test.gd` o sustituye el último argumento por `settings_test.gd`, `world_tour_test.gd` o `skins_test.gd`. El proceso se crea en otro escritorio Win32, sin activarlo, con audio Dummy. Las imágenes y el registro se escriben en build/. Si falla la creación del escritorio, se cancela la prueba. Evita lanzar el juego en el escritorio activo para sustituirla.
