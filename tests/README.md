# Pruebas

Con Godot 4.7.2, desde la raíz y en Bash (Git Bash en Windows):

```sh
tests/run.sh /ruta/a/godot
```

El script importa los recursos, ejecuta en paralelo cada `tests/*_test.gd` y sale con código 1 si algo falla. También comprueba el propio arnés: `tests/selftest/pass*.gd` debe salir con 0 y `tests/selftest/fail_*.gd` con 1.

Una prueba suelta: `godot --headless --script tests/race_test.gd`.

## Añadir una prueba

Crea `tests/<nombre>_test.gd`, hereda de `res://tests/harness.gd` e implementa `run()`. Usa `check(condición, mensaje)`, que registra el fallo y continúa. Un `assert`, un error de script o del motor, o superar `time_limit` (45 s) también terminan con código 1. Los avisos no cuentan como fallo. Un bucle infinito que no ceda fotogramas lo corta `run.sh` a los 60 s.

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
- `authority.gd` asigna cada par a un puesto. `submit()` rechaza pares sin puesto, ticks pasados, repetidos o con más de 30 de adelanto. Si falta una orden mantiene giro y acelerador 15 ticks, sin repetir acciones.
- `snapshot()` y `restore()` guardan y recuperan el estado. Una instantánea con forma, tipos o valores no válidos se rechaza sin cambiar la carrera. Ocupa unos 6,3 kB con `var_to_bytes`, más que un paquete habitual de red, así que conviene reducirla o fragmentarla antes de enviarla a menudo.

`tests/local_slot_test.gd` corre con el jugador en el puesto 4. Para usar otro puesto, asigna `local_slot` antes de `restart("count")`. El título siempre vuelve al 0.
