# Circuito de práctica

Cuatro retos cortos sobre la pista del juego, uno por modalidad. Es una escena independiente que hereda de `main.gd` sin modificarlo.

```sh
godot --path . res://practice/practice.tscn
```

| Reto | Tramo | Qué hay que hacer | Oro |
|---|---|---|---|
| Vuelo | 185–405 m | Dos campos de rocas más largos que un salto | 8,75 s |
| Surf | 50–192 m | 5 de 6 orbes en zigzag, con rocas en medio | 6,40 s |
| Túnel | 400–605 m | Un muro y después dos seguidos, solo por debajo | 8,90 s |
| Cable | 598–795 m | Pasar las rocas por el cable y recoger 2 orbes | 9,00 s |

Se corre siempre con la forma adulta y sin rivales. Oro: sin choques y a tiempo. Plata: un choque como mucho, a cualquier velocidad. Bronce: terminar. Si no se usa la modalidad o faltan orbes, el reto no cuenta.

En el menú: 1–4 o Q / E eligen reto, A / D cambia de corredor entre los que tienen esa modalidad, Intro empieza y O abre los controles. En carrera, R reinicia el reto y Esc pausa. Al terminar, Intro repite, N pasa al siguiente y Esc vuelve. Con mando: LB / RB, stick, A, Back, Start, X y B. Se usan las teclas que el jugador tenga asignadas. Las medallas y los tiempos se guardan en `user://practica.cfg`.

## Archivos

- `challenges.gd`: tramos, objetivos y medallas.
- `practice_race.gd`: reglas de `race.gd` con otros obstáculos. El muro solo existe aquí.
- `practice.gd` y `screen.gd`: escena, menú y marcador.

Para abrirla desde el menú del juego basta con `get_tree().change_scene_to_file("res://practice/practice.tscn")`. Esc en el menú de práctica cierra el programa. Al conectarla, cambia esa salida para volver al juego.

## Límites

- Los tiempos de oro están ajustados con un piloto automático, no con jugadores. Puede hacer falta retocarlos.
- Un cambio de velocidades o recargas en `race.gd` afecta a los retos. La prueba avisa si alguno deja de poder ganarse.
- No enseña los controles desde cero: para eso está la práctica guiada del menú (P).

`tests/practice_test.gd` supera cada reto con los personajes admitidos y varias antelaciones, y comprueba que correr recto o saltar no basta. Con pantalla, `-- --captures` guarda imágenes en `build/`.
