# Sonido de la velocidad (T051)

`speed_mix.gd` añade cuatro capas a los sonidos de `effects.gd`, sin modificarlo:

| Capa | Cuándo se oye |
|---|---|
| Aire | Crece entre 14 y 36 m/s y sube con el impulso. Más en vuelo y cable, casi nada bajo tierra |
| Espuma | Sobre el agua, según la velocidad. Más discreta con surf, que ya tiene su propia ola |
| Rivales | Al acercarse a menos de 12 m, contando también la distancia lateral |
| Arranque | Un soplo de 0,55 s al empezar cada impulso, como mucho uno cada 0,4 s |

El aire sube del todo en 0,22 s y tarda 0,9 s en irse, para acompañar la apertura y el retorno de la cámara.

## Escucharlo

```sh
godot --path . res://audio/demo.tscn                                  # el juego con las capas puestas
godot --headless --path . --script tests/speed_audio_test.gd -- --wav # guarda las cuatro ondas en build/
```

## Conectarlo

`demo.gd` es el ejemplo completo. En `main.gd` hacen falta estas líneas:

```gdscript
const SpeedMix = preload("res://audio/speed_mix.gd")
var speed_mix = SpeedMix.new()

# En _ready
add_child(speed_mix)

# Al principio de restart y en _pause
speed_mix.stop()

# Al final de update_view, junto a effects.ambience
speed_mix.muted = effects.muted
speed_mix.update(race.racers, Track.zone_at(hero.distance), dt, phase)
```

- `update` espera a quien escucha en el puesto 0, igual que la cámara. `replay/` y `net/` ya giran la carrera así.
- Fuera de `racing` se calla. También si nadie la llama durante 0,2 s, así que una pausa sin `stop()` no la deja sonando.
- El viento de `effects.gd` se mantiene como fondo.

## Mezcla

Hay cuatro voces como máximo, sin importar cuántos corredores haya cerca. Con todas al máximo a la vez el pico es de 0,108, por debajo del aviso más bajo del juego (0,132). Las ondas se generan al cargar, en unos 60 ms en el equipo de prueba.

## Límites

- **Nadie lo ha escuchado todavía.** Los niveles y timbres solo se han medido; conviene probarlos con altavoces y auriculares antes de conectarlo.
- El pico se mide por capas. No incluye la suma con el viento, las pisadas, la modalidad y los avisos sonando a la vez.
- Sin panorama estéreo ni efecto Doppler: un rival suena igual por la izquierda que por la derecha.

`tests/speed_audio_test.gd` comprueba todo lo anterior y una carrera de doce con la escena de ejemplo.
