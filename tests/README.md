# Pruebas

Con Godot 4.7.2, desde la raíz y en Bash (Git Bash en Windows):

```sh
tests/run.sh /ruta/a/godot
```

El script importa los recursos, ejecuta en paralelo cada `tests/*_test.gd` y sale con código 1 si algo falla. También comprueba el propio arnés: `tests/selftest/pass*.gd` debe salir con 0 y `tests/selftest/fail_*.gd` con 1.

Una prueba suelta: `godot --headless --script tests/race_test.gd`.

## Añadir una prueba

Crea `tests/<nombre>_test.gd`, hereda de `res://tests/harness.gd` e implementa `run()`. Usa `check(condición, mensaje)`, que registra el fallo y continúa. Un `assert`, un error de script o del motor, o superar `time_limit` (45 s) también terminan con código 1. Los avisos no cuentan como fallo. Un bucle infinito que no ceda fotogramas lo corta `run.sh` a los 60 s.

## Repetición de entradas

`tests/replay/replay.gd` graba una carrera con la parrilla, el nivel, la semilla y las órdenes externas de cada paso de 1/60 s. La IA no se graba, se recalcula. `replay()` devuelve por separado:

- `truncated`: faltan órdenes o huellas respecto a los pasos grabados.
- `order_tick`: primer paso cuya orden no es la grabada, aunque no tenga efecto.
- `state_tick`: primer paso cuyo estado difiere. Compara la huella exacta de todos los campos de los corredores, incluidos `block_cd` e `incoming`, además de objetos, eventos y tiempo.
- `snapshot`: campos distintos en la primera instantánea que no coincide. Hay una cada 300 pasos.

`tests/replay_test.gd` repite una carrera completa por nivel con dos puestos externos que usan `block`. También altera bloqueos, giro, semilla, nivel y parrilla para comprobar que se detectan. No hay grabaciones guardadas en el repositorio: cada prueba graba y repite con la misma versión y en el mismo equipo. La igualdad entre plataformas o versiones no está comprobada.

## Pisadas por superficie

`tests/steps_test.gd` comprueba que las cuatro pisadas se distinguen, tienen un volumen parecido, quedan por debajo de los avisos y respetan salto, aturdimiento, pausa y silencio. También mide la mezcla en el bus. Para escucharlas, guarda en build/ un WAV por zona a velocidad de carrera:

```sh
mkdir -p build
godot --headless --script tests/steps_test.gd -- --wav
```

## Sonidos de vuelo, túnel, surf y cable

`tests/travel_sound_test.gd` mide que los cuatro bucles se distinguen, no chasquean al repetirse y quedan por debajo de los avisos. Comprueba el fundido, la pausa, el silencio y que solo suena la modalidad activa. Con `-- --wav` guarda uno de cada en build/, igual que `steps_test.gd`.

## Comprobación gráfica opcional

Con una pantalla disponible, ejecuta desde la raíz en Bash

```sh
mkdir -p build
godot --resolution 1280x720 --script tests/camera_test.gd -- --captures
```

La prueba coloca a Cala en forma final en seis posiciones y guarda capturas PNG en build/. Sin el argumento de capturas, también comprueba en modo headless el encuadre y la visibilidad al adelantar.

## Autoridad y estados

`tests/authority_test.gd` prueba la base sin transporte para el prototipo de red:

- `race.tick` numera los pasos de 1/60 s. `advance_tick(órdenes)` avanza uno y deja a la IA los puestos sin orden.
- `authority.gd` asigna cada par a un puesto. `submit()` rechaza pares sin puesto, órdenes mal formadas o con valores no finitos, ticks pasados, repetidos o con más de 30 de adelanto. Si falta una orden mantiene giro y acelerador 15 ticks, sin repetir acciones.
- `snapshot()` y `restore()` guardan y recuperan el estado. Una instantánea con forma, tipos o valores no válidos se rechaza sin cambiar la carrera. Ocupa unos 6,3 kB con `var_to_bytes`, más que un paquete habitual de red, así que conviene reducirla o fragmentarla antes de enviarla a menudo.

La simulación admite al jugador local en cualquier puesto con `step(dt, orden, otras, puesto)`. La vista (`main.gd`, `hud.gd` y `effects.gd`) sigue usando el 0. El cambio para usar otro puesto está preparado y probado en `8ed1dc0`, fuera de esta entrega para no pisar T032.

## Reproductor de carreras

`tests/player_test.gd` comprueba el formato de los archivos, los saltos exactos, las tres velocidades, los doce puntos de vista y los controles de `replay/`. Usa una carpeta propia en `user://` y la borra al terminar. Instrucciones y límites en `replay/README.md`.

## Sala LAN

`tests/lan_test.gd` abre dos partidas de `net/lobby.tscn` en un proceso y las conecta por `127.0.0.1` con sus teclas: sala, carrera y clasificación. `tests/lan_leave_test.gd` prueba revancha, marcha, regreso y cierre. Las dos adelantan a los corredores hasta cerca de la meta para acabar antes. No escucha en la red local, así que no hace saltar el cortafuegos. Uso y límites en `net/README.md`.

Las pruebas de red se ejecutan de una en una antes del lote paralelo. Conservan sus plazos de reloj real y la comprobación de los doce puestos. Los procesos locales evitan así competir con la carga de escenas del resto de la suite.

## Bahía y navegación de Pre6

Las pruebas bay_test y pre6_test cubren el cambio de superficie en ambos sentidos, la vuelta gradual a tierra, la restauración y la navegación entre escenas. Para capturar las vistas de 720p usa Godot con --resolution 1280x720 --script tests/pre6_test.gd -- --captures.

Desde T062, `bay_test.gd` comprueba el desnivel de `Race.sea_drop`: bloqueo sin salto con los doce personajes, caída balística, entrada en vuelo, pared al volver, salida nivelada, restauración en plena caída y salto de la IA. `height` se mide sobre la superficie que hay debajo. Para obtener la altura respecto a la carretera en el mar (`lane > SHORE`) hay que restar `sea_drop(distance)`.

## Circuito de práctica

`tests/practice_test.gd` supera los cuatro retos de `practice/` con todos los personajes admitidos y comprueba que no se ganan sin su modalidad. También prueba menú, reinicio, medallas y archivo guardado, en una ruta propia de `user://`. Reglas y límites en `practice/README.md`.

## Mundo abierto

La prueba `tests/island_road_test.gd` comprueba el ancho y la continuidad del asfalto y la llegada de las doce especies. Para las seis vistas de la carretera y la plaza usa el escritorio inactivo con `python tests/windows/capture.py island_road_test.gd` y la variable `GODOT` apuntando al ejecutable de Windows.

`tests/world_test.gd` comprueba el relieve, la costa, la cornisa, los viaductos, la red de rutas (cruces, nudos y senderos sin cortes), las construcciones y los cables, además de qué especies entran en cada ruta, los bloqueos, los rescates y que todas las rutas llegan a la meta con tiempos parejos. `tests/world_scene_test.gd` recorre la escena desde el título y admite `--captures`. `tests/world/bench.gd` se lanza por partes: `routes 0 6`, `races 1 12` o `map ruta.png`. `tests/world/dump.gd` y `tests/world/preview.js` dibujan la isla en la CPU, sin ventana. `tests/world_feel_test.gd` comprueba derrape, rebufo, pirueta, música y reacciones. Reglas y límites en `world/README.md`.

## Rutas de la bahía

`tests/routes_test.gd` comprueba qué ruta elige la IA en cada dificultad, los cambios de superficie, los puestos y la restauración a mitad de cruce. `tests/routes/bench.gd` compara ir por tierra o por mar. Resultados y límites en `tests/routes/README.md`.

## HUD en caché

`tests/hud_test.gd` cuenta los repintados de cada parte del HUD: moverse no repinta ninguna, y la energía, las recargas o el cambio a mando solo las suyas. Mediciones y límites en `tests/bench/T067.md`.

## Windows sin interrupciones

Usa `--headless --audio-driver Dummy` para la simulación, la importación y la exportación. La prueba `settings_test.gd` utiliza un archivo temporal y el arnés desactiva la lectura de los ajustes del jugador.

Para comprobar una vista con OpenGL, en PowerShell define `$env:GODOT` con la ruta absoluta del ejecutable de consola. Ejecuta `python tests/windows/capture.py pre8_test.gd` o sustituye el último argumento por `settings_test.gd`, `pre7_test.gd` o `skins_test.gd`. El proceso se crea en otro escritorio Win32, sin activarlo, con audio Dummy. Las imágenes y el registro se escriben en build/. Si falla la creación del escritorio, se cancela la prueba. Evita lanzar el juego en el escritorio activo para sustituirla.
