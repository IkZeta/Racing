# Mundo abierto

En el título, pulsa **K**, LT o el botón **Mundo abierto**. Hay una isla de unos 830 × 1.000 m con una salida, una meta y ningún paso obligatorio. Se puede ir en cualquier dirección. La columna de luz marca la meta.

![Mapa con las rutas](../roadmap/capturas/mundo/mapa.png)

Esquema generado con `tests/world/bench.gd`, no captura del juego. Azul, agua. Naranja, lava. Verde claro, vendaval. Líneas amarillas, cables. Marrón y blanco, túnel y vuelo. La franja azul oscura sigue la carretera y los puntos crema los senderos. Cuadros rojizos, casas. Blancos, molinos. Rojos, faros.

## La isla

| Zona | Qué hay |
|---|---|
| Sur | Playa con palmeras, embarcaderos, puerto y faro. El río y la lava desembocan en el mar |
| Este | Volcán de más de 90 m con cráter, coladas, humo, ceniza, basalto y árboles quemados |
| Centro sur | Pico Alba, con dos cumbres, el cañón del vendaval, la puerta de roca y el viaducto de los banderines frente a la cascada |
| Centro | Meseta con el pueblo, el mercado y los puentes de piedra |
| Oeste | Sierra nevada de unos 100 m, lago, cascadas y acantilados |
| Norte | Cerezos con pórticos rojos, pinares y el mirador de la meta, unos 25 m sobre la playa |
| Mar | Bajíos, rompientes, farallones, arcos, veleros e islotes en el horizonte |

Hay cuatro cables que se pueden usar y dos teleféricos decorativos. La carretera sube y baja con taludes, vallas y farolas.

![Volcán y colada](../roadmap/capturas/mundo/volcan.png)
![Sobrevolando la meseta](../roadmap/capturas/mundo/meseta.png)

Estas vistas se dibujan en la CPU con `tests/world/preview.js` a partir de la geometría del juego. Muestran forma, escala y composición. La bola naranja marca al corredor. No incluyen las hojas, los corredores, los reflejos ni los shaders.

## Rutas por tipo

| Ruta | Quién entra | Corredores desde la salida |
|---|---|---|
| Carretera y senderos | Todos, por el interior o por el exterior y las calzadas | Los doce |
| Río, lago y mar | Tipo Agua | Cala y Risco |
| Lava | Tipo fuego | Brasa, Brote, Nube, Loto |
| Vendaval | Tipo viento | Nilo, Ocaso, Coral, Sombra |
| Corriente | Tipo rayo | Chispa, Cobre |
| Cielo | Voladores | Nilo, Brasa, Nube, Sombra |
| Túnel | Excavadores | Brote, Chispa, Risco, Cobre |

Se sale en forma juvenil. Al ser adulto, el segundo tipo abre otra ruta: vendaval para Brasa y Cala, río para Chispa y lava para Sombra y Cobre. Los tipos son los de `affinities.gd`. La plaza central une las dos mitades, así que se puede cambiar de ruta a mitad de camino.

La carretera mide 1.135 m y pasa por la plaza. Puedes salir al campo y reincorporarte cuando quieras. Se puede cruzar el río o la lava por las calzadas de piedra sin usar el elemento. La especialidad de surf de la Costa del Faro por sí sola no abre el río.

## Reglas

- Quien no es del tipo no entra: resbala por el borde y ve el motivo. Si cae dentro desde el aire, vuelve al último suelo firme y pierde 1,2 s.
- **Vuelo.** Impulso despega y aterriza, Salto sube y Freno baja. Dura 11 s en juvenil y 14 s en adulta, y se recarga en 5 s en el suelo. El aro dorado de cada montaña devuelve aire. Se puede cruzar cualquier cumbre, con un techo de 130 m.
- **Túnel.** Impulso entra y sale. Atraviesa montañas, crestas y rocas, pero no el río ni la lava. Bajo la montaña no se puede salir. Sin aire se avanza más despacio.
- **Cable.** Impulso cerca del cable engancha en el sentido de la marcha. Impulso o Salto suelta.
- Casas, molinos y faros cortan el paso. Se rodean o se sobrevuelan. El resto del decorado no choca.
- Un borde brusco lanza al corredor por el aire.
- Los orbes dan energía para evolucionar. Las flechas turquesa aceleran. Las rocas se saltan.
- El puesto en carrera se ordena por distancia recta a la meta.

## Código

- `map.gd`: geometría, permisos, relieve, objetos y construcciones. Calcula una vez una rejilla de 4 m que comparten la física y la malla. Para cambiar el trazado basta con editar sus listas (`COAST`, `PEAKS`, `RIVER`, `CABLES`...).
- `sim.gd`: reglas a 60 pasos por segundo, sin nodos. `pilot.gd`: rivales, con las mismas órdenes que una persona.
- `scenery.gd`: terreno, agua, lava, carretera y objetos. `landscape.gd`: materiales, cielo y grupos repetidos. `props.gd`: vegetación, volcán, cascadas, puentes, pueblos y barcos.
- `screen.gd` y `world.gd`: HUD y escena.

No modifica `race.gd`, ni las carreras, récords o repeticiones de la Costa del Faro.

## Pruebas

`tests/world_test.gd` comprueba las reglas y `tests/world_scene_test.gd` la escena. `tests/world/bench.gd` mide tiempos. Cada ruta completa, sin rivales y en difícil:

| Corriente | Vendaval | Cielo | Túnel | Lava | Río | Camino interior | Camino exterior |
|---|---|---|---|---|---|---|---|
| 37,2 s | 37,3 s | 37,9 s | 38,6 s | 38,8 s | 38,9 s | 45,4 s | 61,8 s |

En las doce primeras semillas por dificultad llegaron los doce corredores en las 36 carreras. Los tiempos redondeados fueron de 38 a 60 s en fácil, de 37 a 48 s en normal y de 36 a 40 s en difícil.

Para revisar el paisaje sin ventana ni GPU: `godot --headless --audio-driver Dummy --script tests/world/dump.gd` y después `node tests/world/preview.js build/isla.bin build/ [vista ...]`. También cuenta los triángulos y grupos a la vista.

La prueba `tests/island_road_test.gd` recorre cada metro de calzada a cinco distancias del eje y conduce las doce especies hasta la meta solo con dirección y acelerador. La desviación máxima observada fue de 5,76 m sobre una semianchura de 6,4 m.

## Límites

- Sin ataques ni bloqueo, repeticiones, contrarreloj ni LAN en este modo.
- Falta revisar la isla con GPU: materiales, espuma, humo, reflejos y fluidez. En las vistas de prueba hay de 130.000 a 330.000 triángulos y de 130 a 410 grupos, sin contar las hojas ni la pasada del reflejo.
- La escena tarda unos 2,6 s en construirse sin ventana en el equipo de desarrollo.
- El decorado se ha guiado por las notas de `roadmap/referencia.md`. El vídeo privado no estaba accesible en esta sesión.
- Los árboles, los farallones y las torres no chocan.
- En normal ganan sobre todo Cobre y Chispa (9 de 12). En difícil, Nilo y Sombra (8 de 12).
