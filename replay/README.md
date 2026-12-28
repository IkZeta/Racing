# Repeticiones

Reproductor de carreras en una escena independiente. Hereda de `main.gd` la pista, la cámara y los efectos, sin modificarlo.

```sh
godot --path . res://replay/recorder.tscn   # el juego normal, que guarda cada carrera terminada
godot --path . res://replay/replay.tscn     # ver la más reciente
godot --path . res://replay/replay.tscn -- --repeticion=/ruta/carrera.rafaga
```

En `recorder.tscn`, pulsa V en la clasificación para ver la carrera que acabas de terminar. Las repeticiones se guardan en `user://repeticiones` (en Windows, `%APPDATA%\Godot\app_userdata\Ráfaga — Copa del Alba\repeticiones`). También se puede arrastrar un archivo a la ventana. Si no hay ninguna, el reproductor simula una carrera de muestra solo con IA.

| Acción | Teclado | Mando | Ratón |
|---|---|---|---|
| Pausa y reproducir | Espacio | A o Start | Botón |
| Retroceder o avanzar 5 s | ← → | Cruceta ← → | Línea de tiempo |
| Un paso atrás o adelante | , . | | |
| Inicio y final | Inicio, Fin | | Línea de tiempo |
| Velocidad 0,5×, 1×, 2× | 1 2 3 | LB / RB | Botones |
| Cambiar de corredor | A / D o ↑ ↓ | Cruceta ↑ ↓ | Clasificación |
| Otra repetición | Re Pág, Av Pág | | |
| Carrera de muestra, silencio, salir | N, M, Esc | | |

Las marcas de color de la línea de tiempo son las llegadas a meta.

## Archivos

- `tape.gd`: graba el estado inicial y las órdenes externas de cada tick, y lee y escribe archivos `.rafaga`.
- `playback.gd`: recorre la grabación una vez, guarda una instantánea cada 2 s y salta a cualquier tick con estado exacto.
- `perspective.gd`: presenta la carrera desde cualquier puesto como si fuera el 0.
- `replay.gd` y `overlay.gd`: escena y panel. `recorder.gd`: partida normal con grabación.

## Integrarlo en el juego

`recorder.gd` contiene todo lo necesario: crear la cinta con `Tape.begin(race)` antes del primer tick, llamar a `tape.add(race, {0: orden})` después de cada uno y a `tape.save()` en la meta. Al llevarlo a `main.gd` basta con mover esas líneas a `advance()`.

## Límites

- La IA no se guarda, se recalcula. Si cambian las reglas o la IA, la repetición puede ser otra carrera: se comprueba una huella cada 5 s y se avisa del momento en que deja de coincidir. Si cambian los campos de los corredores, el archivo se rechaza.
- Por lo mismo, no está comprobado que una repetición grabada en Windows coincida en Linux.
- La carrera del jugador se guarda al llegar a meta. Una carrera abandonada se pierde. Lo que ocurre después de su llegada lo completa la IA.
- La contrarreloj y la práctica no se graban.
- Los archivos no se borran solos. Una carrera ocupa menos de 100 kB.

`tests/player_test.gd` comprueba el formato, los saltos exactos, las velocidades, los doce puntos de vista y los controles. Con pantalla, `-- --captures` guarda imágenes en `build/`.
