# Mundo abierto

En el título, pulsa **K**, LT o el botón **Mundo abierto**. Hay una salida, una meta y un mapa de unos 600 × 940 m sin vueltas ni pasos obligatorios. Se puede ir en cualquier dirección. La columna de luz marca la meta.

![Mapa con las rutas](../roadmap/capturas/mundo/mapa.png)

Esquema generado con `tests/world/bench.gd`, no captura del juego. Azul, río. Naranja, lava. Verde claro, vendaval. Amarillo, cable. Marrón y blanco, túnel y vuelo. La franja azul oscura sigue la carretera. Los puntos crema indican los senderos.

## Rutas por tipo

| Ruta | Quién entra | Corredores desde la salida |
|---|---|---|
| Carretera y senderos | Todos, por el interior o por el exterior y las calzadas | Los doce |
| Río | Tipo Agua | Cala y Risco |
| Lava | Tipo fuego | Brasa, Brote, Nube, Loto |
| Vendaval | Tipo viento | Nilo, Ocaso, Coral, Sombra |
| Corriente | Tipo rayo | Chispa, Cobre |
| Cielo | Voladores | Nilo, Brasa, Nube, Sombra |
| Túnel | Excavadores | Brote, Chispa, Risco, Cobre |

Se sale en forma juvenil. Al ser adulto, el segundo tipo abre otra ruta: vendaval para Brasa y Cala, río para Chispa y lava para Sombra y Cobre. Los tipos son los de `affinities.gd`. La plaza central une las dos mitades, así que se puede cambiar de ruta a mitad de camino.

La carretera mide 1.135 m y pasa por la plaza. Puedes salir al campo y reincorporarte cuando quieras. Se puede cruzar el río o la lava por las calzadas de piedra sin usar el elemento. La especialidad de surf de la Costa del Faro por sí sola no abre el río.

## Reglas

- Quien no es del tipo no entra: resbala por el borde y ve el motivo. Si cae dentro desde el aire, vuelve al último suelo firme y pierde 1,2 s.
- **Vuelo.** Impulso despega y aterriza, Salto sube y Freno baja. Dura 11 s en juvenil y 14 s en adulta, y se recarga en 5 s en el suelo. El aro dorado de cada montaña devuelve aire.
- **Túnel.** Impulso entra y sale. Atraviesa montañas, crestas y rocas, pero no el río ni la lava. Bajo la montaña no se puede salir. Sin aire se avanza más despacio.
- **Cable.** Impulso cerca del cable engancha en el sentido de la marcha. Impulso o Salto suelta.
- Los orbes dan energía para evolucionar. Las flechas turquesa aceleran. Las rocas se saltan.
- El puesto en carrera se ordena por distancia recta a la meta.

## Código

- `map.gd`: geometría, permisos y objetos. Para cambiar el trazado basta con editar sus listas.
- `sim.gd`: reglas a 60 pasos por segundo, sin nodos. `pilot.gd`: rivales, con las mismas órdenes que una persona.
- `scenery.gd`, `landscape.gd`, `screen.gd` y `world.gd`: paisaje, HUD y escena.

No modifica `race.gd`, ni las carreras, récords o repeticiones de la Costa del Faro.

## Pruebas

`tests/world_test.gd` comprueba las reglas y `tests/world_scene_test.gd` la escena. `tests/world/bench.gd` mide tiempos. Cada ruta completa, sin rivales y en difícil:

| Cielo | Corriente | Vendaval | Lava | Río | Túnel | Camino interior | Camino exterior |
|---|---|---|---|---|---|---|---|
| 37,0 s | 37,2 s | 37,3 s | 38,5 s | 38,7 s | 39,7 s | 45,4 s | 60,8 s |

En las doce primeras semillas por dificultad llegaron los doce corredores en las 36 carreras. Los tiempos redondeados fueron de 38 a 60 s en fácil, de 37 a 48 s en normal y de 36 a 40 s en difícil.

La prueba `tests/island_road_test.gd` recorre cada metro de calzada a cinco distancias del eje y conduce las doce especies hasta la meta solo con dirección y acelerador. La desviación máxima observada fue de 5,76 m sobre una semianchura de 6,4 m.

## Límites

- Sin ataques ni bloqueo, repeticiones, contrarreloj ni LAN en este modo.
- Revisadas las vistas de carretera y rutas en un escritorio aislado con GPU a 1280 × 720. Falta medir la fluidez de una carrera completa y probar el manejo con un mando físico.
- Los árboles no chocan.
- En normal ganan sobre todo Cobre y Chispa (10 de 12). En difícil, Nilo y Sombra (8 de 12).
