# T057 · IA y rutas de la bahía

> Medidas de antes de T065. La IA ya no elige solo por especie: ver [T065](../bench/T065.md).

Reglas de `2acef61`, sin cambios en el juego. La IA lleva al mar a quien surfea y deja en tierra al resto. Esta medida compara esa decisión con la contraria.

## Conclusión

- **Quien no surfea acierta al quedarse en tierra.** Ir por mar le cuesta hasta 1,5 s por carrera en difícil. En fácil los voladores no lo notan y los de túnel pierden hasta 0,6 s.
- **A quien surfea el mar no le da ventaja.** De doce comparaciones, solo Coral en fácil gana algo que supera el margen (0,27 ± 0,21 s). Loto en difícil pierde 0,57 ± 0,42 s y baja de la posición media 6,3 a la 8,7. El 10 % de velocidad en el agua apenas compensa el desvío y el turbo de la carretera que se pierde.
- Hoy la IA elige solo por especie. No mira rivales, energía ni remontada. Eso corresponde a T065.

Para que el mar sea una elección real haría falta más velocidad al surfear o un premio propio en la ruta. T062 cambia la entrada al agua, así que conviene repetir la medida cuando se integre.

## Tiempos

Doce carreras por fila, con doce corredores y las mismas parrillas y semillas en las dos rutas. Segundos de carrera. «Mar gana» es tierra menos mar, con intervalo del 95 %. La última columna es la posición media por tierra → por mar.

| Nivel | Corredor | Modalidad | Tierra | Mar | Mar gana | Posición |
|---|---|---|---|---|---|---|
| Fácil | Nilo | vuelo | 93,61 | 93,66 | -0,05 ± 0,17 | 8,5 → 8,4 |
| Fácil | Brasa | vuelo | 93,36 | 93,40 | -0,04 ± 0,12 | 7,3 → 8,3 |
| Fácil | Cala | surf | 93,27 | 93,07 | +0,20 ± 0,39 | 6,2 → 5,3 |
| Fácil | Ocaso | surf | 93,14 | 93,16 | -0,02 ± 0,23 | 6,5 → 5,6 |
| Fácil | Brote | túnel | 93,02 | 93,31 | -0,29 ± 0,20 | 5,3 → 6,1 |
| Fácil | Chispa | túnel | 93,39 | 93,75 | -0,37 ± 0,24 | 7,0 → 9,6 |
| Fácil | Coral | surf | 93,58 | 93,31 | +0,27 ± 0,21 | 8,5 → 7,2 |
| Fácil | Nube | vuelo | 93,58 | 93,54 | +0,04 ± 0,16 | 9,0 → 9,3 |
| Fácil | Risco | túnel | 93,10 | 93,35 | -0,25 ± 0,25 | 5,8 → 7,3 |
| Fácil | Sombra | vuelo | 93,27 | 93,35 | -0,09 ± 0,20 | 6,3 → 6,6 |
| Fácil | Loto | surf | 93,11 | 93,20 | -0,09 ± 0,29 | 5,3 → 6,3 |
| Fácil | Cobre | túnel | 92,88 | 93,46 | -0,58 ± 0,37 | 4,4 → 6,3 |
| Normal | Nilo | vuelo | 86,52 | 86,65 | -0,13 ± 0,19 | 6,8 → 8,4 |
| Normal | Brasa | vuelo | 86,92 | 87,03 | -0,12 ± 0,29 | 9,3 → 10,3 |
| Normal | Cala | surf | 86,41 | 86,42 | -0,01 ± 0,30 | 5,9 → 6,2 |
| Normal | Ocaso | surf | 86,71 | 86,40 | +0,31 ± 0,35 | 7,6 → 6,3 |
| Normal | Brote | túnel | 85,77 | 86,30 | -0,53 ± 0,33 | 3,0 → 5,3 |
| Normal | Chispa | túnel | 86,38 | 86,51 | -0,12 ± 0,31 | 5,9 → 7,4 |
| Normal | Coral | surf | 86,20 | 86,19 | +0,01 ± 0,41 | 5,3 → 5,4 |
| Normal | Nube | vuelo | 87,19 | 87,24 | -0,04 ± 0,29 | 11,2 → 11,0 |
| Normal | Risco | túnel | 86,42 | 86,70 | -0,28 ± 0,34 | 6,5 → 7,8 |
| Normal | Sombra | vuelo | 86,51 | 86,95 | -0,44 ± 0,33 | 7,3 → 9,6 |
| Normal | Loto | surf | 86,39 | 86,50 | -0,11 ± 0,30 | 6,3 → 7,9 |
| Normal | Cobre | túnel | 85,47 | 86,01 | -0,53 ± 0,40 | 2,2 → 2,8 |
| Difícil | Nilo | vuelo | 82,49 | 82,84 | -0,35 ± 0,56 | 6,8 → 7,3 |
| Difícil | Brasa | vuelo | 82,97 | 84,00 | -1,03 ± 0,51 | 8,3 → 10,5 |
| Difícil | Cala | surf | 81,80 | 81,69 | +0,12 ± 0,44 | 4,3 → 3,9 |
| Difícil | Ocaso | surf | 82,21 | 82,13 | +0,08 ± 0,60 | 5,8 → 5,4 |
| Difícil | Brote | túnel | 80,47 | 81,92 | -1,45 ± 0,41 | 1,6 → 4,2 |
| Difícil | Chispa | túnel | 82,39 | 83,44 | -1,05 ± 0,33 | 6,8 → 9,3 |
| Difícil | Coral | surf | 82,14 | 82,34 | -0,20 ± 0,39 | 6,0 → 5,7 |
| Difícil | Nube | vuelo | 84,18 | 84,48 | -0,30 ± 0,24 | 11,8 → 11,8 |
| Difícil | Risco | túnel | 82,73 | 83,60 | -0,86 ± 0,38 | 7,7 → 9,3 |
| Difícil | Sombra | vuelo | 83,17 | 83,61 | -0,44 ± 0,45 | 8,4 → 10,0 |
| Difícil | Loto | surf | 82,40 | 82,97 | -0,57 ± 0,42 | 6,3 → 8,7 |
| Difícil | Cobre | túnel | 81,23 | 82,12 | -0,89 ± 0,27 | 2,6 → 5,3 |

## Qué comprueba `tests/routes_test.gd`

- Los doce personajes, en tres etapas, tres dificultades y tres semillas: quien surfea prefiere el mar y entra y sale una vez, algún volador adulto pasa por los aros y nadie más se moja. Sin saltos de carril ni retrocesos.
- Cuatro o más cambios de superficie en una misma bahía, con vuelta a tierra.
- Tres carreras completas: puestos sin repetir y ordenados por metros, y una restauración en cada cruce de la orilla que debe seguir idéntica durante 90 pasos.
- Un estado con un corredor fuera de la orilla se rechaza.

## Límites

- Todo son pilotos automáticos y solo se impone la ruta a un corredor por carrera.
- Al imponer el mar a un volador, la IA deja de calcular el aterrizaje mientras está en la bahía. Parte de lo que pierde viene de ahí.
- El intervalo supone una distribución normal con doce muestras. Con 36 comparaciones, alguna puede superar el margen por azar.

## Repetir

```sh
godot --headless --script tests/routes_test.gd
godot --headless --script tests/routes/bench.gd -- 2 12 4,10   # nivel, carreras y personajes
```

Cada personaje tarda alrededor de un minuto con doce carreras. Conviene repartirlos en varios procesos.
