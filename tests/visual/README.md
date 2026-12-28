# Comparador de escenas (T050)

Captura siete escenas fijas en dos versiones del juego y mide en qué se diferencian: carrera, curva, impulso, vuelo, surf, túnel y cable. No cambia el juego ni las ramas.

```sh
GODOT=/ruta/a/godot tests/visual/compare.sh a255c2d origin/main     # dos revisiones
GODOT=/ruta/a/godot tests/visual/compare.sh origin/main .           # los archivos actuales
GODOT=/ruta/a/godot tests/visual/compare.sh a255c2d . impulso surf  # solo algunas escenas
```

Necesita pantalla y controlador gráfico, y Git Bash en Windows. Tarda unos 20 s. Los resultados quedan en `build/visual/run.*`:

- `informe.md`: tabla de cambios.
- `impulso.png` y las demás: antes, después y mapa de diferencias en rojo, de arriba abajo.
- `antes/` y `despues/`: capturas originales y `escenas.json`, con posición, giro y FOV de la cámara, posición del corredor, su rectángulo en pantalla, semilla, resolución, rivales visibles y llamadas de dibujo.

## Por qué son comparables

- `shots.gd` coloca a los doce corredores en los mismos metros y carriles y reproduce el último segundo a pasos fijos. No usa la simulación, así que un cambio de reglas no mueve a nadie.
- Semilla 0, 1280 × 720 y reloj fijo (`--fixed-fps 60`), también para el agua y las nubes. Dos capturas de la misma versión salen idénticas, con 0 píxeles distintos, en el equipo de prueba.
- Si una escena no está en la modalidad que le toca, la captura falla. Si difieren semilla, resolución, personaje o posición, no se comparan.

El surf es la única escena con otro carril según la versión. Hasta Pre5 el agua cruzaba la pista. Desde T054 está en la bahía, a 14 m a la derecha.

## Pre5 (`a255c2d`) frente a `f3c786d`, 29-12-2026

| Escena | FOV (°) | Cámara sobre el corredor (m) | Distancia al corredor (m) | Alto del corredor | Rivales en pantalla | Llamadas de dibujo | Píxeles distintos | Diferencia media (0–255) |
|---|---|---|---|---|---|---|---|---|
| carrera | 67.9 → 67.9 | 3.07 → 3.01 | 5.49 → 5.45 | 174 → 175 px (24 → 24 %) | 8 → 8 | 578 → 579 | 62.3 % | 24.4 |
| curva | 67.9 → 67.9 | 0.98 → 0.92 | 4.46 → 4.45 | 219 → 219 px (30 → 30 %) | 8 → 8 | 572 → 573 | 63.6 % | 34.7 |
| impulso | 75.0 → 81.8 | 1.45 → 1.31 | 4.83 → 5.33 | 177 → 139 px (25 → 19 %) | 8 → 8 | 602 → 638 | 80.3 % | 38.9 |
| vuelo | 81.0 → 75.0 | 1.27 → 1.21 | 5.35 → 5.34 | 176 → 196 px (24 → 27 %) | 8 → 8 | 614 → 614 | 67.9 % | 31.5 |
| surf | 68.6 → 68.6 | 2.37 → 1.91 | 5.22 → 5.62 | 218 → 184 px (30 → 26 %) | 8 → 8 | 619 → 625 | 82.0 % | 44.8 |
| tunel | 68.6 → 68.6 | 4.52 → 4.46 | 6.48 → 6.44 | 188 → 188 px (26 → 26 %) | 8 → 8 | 598 → 598 | 24.5 % | 8.4 |
| cable | 81.0 → 75.0 | 1.98 → 1.92 | 5.56 → 5.54 | 143 → 159 px (20 → 22 %) | 8 → 8 | 633 → 617 | 89.4 % | 47.6 |

- El impulso abre más el campo y aleja la cámara: el corredor pasa del 25 al 19 % de la altura de la pantalla.
- En vuelo y cable el campo se cierra de 81 a 75° y el corredor se ve algo mayor.
- El túnel casi no cambia.

## Límites

- El porcentaje de píxeles dice cuánto cambia la imagen, no si mejora. El HUD y el cielo también cuentan.
- El tamaño del corredor sale de los vértices de sus mallas. Con un modelo con esqueleto mediría la pose de reposo.
- No mide rendimiento. Para eso está `tests/bench/`.
- Con otra tarjeta gráfica pueden variar algunos píxeles. Compara siempre dos capturas del mismo equipo.

`tests/visual_test.gd` comprueba sin pantalla las escenas y la medida de diferencias, y forma parte de `tests/run.sh`.
