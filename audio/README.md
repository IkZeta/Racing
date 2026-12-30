# Sonido de la velocidad (T051)

`speed_mix.gd` añade cuatro capas a los sonidos de `effects.gd`, sin modificarlo.

| Capa | Cuándo se oye |
|---|---|
| Aire | Crece entre 14 y 36 m/s y sube con el impulso. Más en vuelo y cable, casi nada bajo tierra |
| Espuma | Sobre el agua, según la velocidad. Más discreta con surf, que ya tiene su propia ola |
| Rivales | Al acercarse a menos de 12 m, contando también la distancia lateral |
| Arranque | Un soplo de 0,55 s al empezar cada impulso, como mucho uno cada 0,4 s |

El aire sube del todo en 0,22 s y tarda 0,9 s en irse, para acompañar la apertura y el retorno de la cámara.

## Escucharlo

```sh
godot --path .
godot --headless --path . --script tests/speed_audio_test.gd -- --wav # guarda las cuatro ondas en build/
```

## Integración

La escena principal añade una sola instancia de SpeedMix en main.gd. Comparte la zona y el silencio con effects.gd. Al pausar, reiniciar, reanudar una partida LAN o saltar en una repetición, se detienen los dos módulos. El juego incluye estas capas también en el entrenamiento.

- `update` espera a quien escucha en el puesto 0, igual que la cámara. `replay/` y `net/` ya giran la carrera así.
- Fuera de `racing` se calla. También si nadie la llama durante 0,2 s, así que una pausa sin `stop()` no la deja sonando.
- El viento de `effects.gd` se mantiene como fondo.

## Mezcla

Hay cuatro voces como máximo, sin importar cuántos corredores haya cerca. Con todas al máximo a la vez el pico es de 0,108, por debajo del aviso más bajo del juego (0,132). Las ondas se generan al cargar en unos 60 ms en el equipo de prueba.

## Límites

- Queda pendiente escuchar la mezcla con altavoces y auriculares. Hasta ahora solo se han medido los niveles y los timbres.
- El pico se mide por capas. No incluye la suma con el viento, las pisadas, la modalidad y los avisos sonando a la vez.
- Un rival suena igual por la izquierda que por la derecha. Quedan fuera el panorama estéreo y el efecto Doppler.

`tests/speed_audio_test.gd` comprueba las ondas, los niveles, la pausa, el silencio y una carrera de doce en la escena principal.

## Isla

`audio/isla/` contiene tres pistas de música sincronizadas y 21 efectos originales. Se generan con `node audio/isla/compose.js`, sin muestras de terceros. `world/score.gd` los reproduce y mezcla. El volumen se cambia en Ajustes > Sonido > Música. Falta escucharlos: solo se han medido picos y nivel medio.
