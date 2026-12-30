# Mundo abierto

El juego abre aquí. Hay una isla de unos 830 × 1.000 m con una salida, una meta y ningún paso obligatorio. Se puede ir en cualquier dirección. La columna de luz marca la meta.

![Mapa con las rutas](../roadmap/capturas/mundo/mapa.png)

Esquema generado con `tests/world/bench.gd`, no captura del juego. Azul, agua. Naranja, lava. Verde claro, vendaval. Líneas amarillas, cables. Marrón y blanco, túnel y vuelo. La franja azul oscura sigue la carretera y los puntos crema los senderos. Cuadros rojizos, casas. Blancos, molinos. Rojos, faros.

## Elegir corredor

El marco amarillo y la marca de verificación señalan al corredor elegido. Cada tarjeta muestra su elemento juvenil y sus rutas especiales. La ficha inferior incluye también las rutas comunes y compara las tres formas. La salida siempre es en **juvenil**. Un signo **+** en la forma adulta indica qué ruta se abre al evolucionar.

| Acción | Ratón | Teclado | Mando |
|---|---|---|---|
| Elegir | Clic en una tarjeta | Flechas o WASD | Cruceta o stick izquierdo |
| Cambiar dificultad | Clic en el nivel | Q / E | LB / RB |
| Ver mapa o volver a la rejilla | Ver mapa / Corredores | Tab | Y |
| Empezar | Correr | Intro | A |
| Volver del mapa o salir del título | Volver / Salir | Esc | B |

En el mapa se ve el modelo del corredor y se resaltan las rutas abiertas. Las flechas junto al nombre permiten recorrer los doce sin cerrar el mapa.

`runner_menu.gd` usa los retratos de `hud.gd` con o sin modelos privados. Consulta `affinities.gd` para los elementos y `Map.routes_for` para las rutas. La caché del HUD separa la rejilla fija, la selección y los controles. `tests/world_menu_test.gd` comprueba las fichas, la navegación, la cuenta atrás, los repintados y los clics a 1280 × 720 y 1920 × 1080.

## La isla

| Zona | Qué hay |
|---|---|
| Sur | Playa con palmeras, embarcaderos, puerto y faro. El río y la lava desembocan en el mar |
| Este | Volcán de más de 90 m con cráter, coladas, humo, ceniza, basalto y árboles quemados |
| Centro | Pico Alba con cascadas a los dos lados, meseta con el pueblo y el mercado, puerta de roca y el macizo norte |
| Oeste | Sierra nevada de unos 100 m, lago, cascadas y acantilados |
| Norte | Cerezos sobre la calzada, pórticos rojos y una segunda colada que cruza la isla |
| Final | Cornisa sobre una ensenada, túnel de roca y mirador de la meta, unos 25 m sobre la playa |
| Mar | Bajíos, rompientes, farallones, arcos, veleros e islotes en el horizonte |

Hay cuatro cables que se pueden usar y dos teleféricos decorativos. La carretera sube y baja con taludes, vallas y farolas.

![Volcán y colada](../roadmap/capturas/mundo/volcan.png)
![Cornisa y túnel antes de la meta](../roadmap/capturas/mundo/cornisa.png)
![Sobrevolando la meseta](../roadmap/capturas/mundo/meseta.png)

Estas vistas se dibujan en la CPU con `tests/world/preview.js` a partir de la geometría del juego. Muestran forma, escala y composición. La bola naranja marca al corredor. No incluyen las hojas, los corredores, los reflejos ni los shaders.

## Rutas entremezcladas

No hay una ruta por especie de la salida a la meta. La isla es una red de tramos que salen de la carretera, la cruzan y vuelven a ella. En cada nudo se puede seguir por otro elemento.

- **Agua.** El lago recibe el deshielo del norte y alimenta dos brazos. Uno cruza la isla de oeste a este y vuelve. Los dos se juntan antes del mar. Dos torrentes bajan de Pico Alba.
- **Lava.** Una colada va del volcán al mar y otra rama llega hasta el río. La grieta del nordeste cruza hacia el oeste y termina en el otro brazo. Donde se encuentran con el agua hay vapor y una costra de basalto que cualquiera puede pisar.
- **Carretera.** Pasa por viaductos sobre el agua y la lava. La acompañan seis senderos con calzadas de piedra.

La prueba cuenta 42 cruces entre elementos fuera de los nudos y 9 nudos con tres elementos o más.

| Ruta | Quién entra | Corredores desde la salida |
|---|---|---|
| Carretera y senderos | Todos. Las calzadas salvan el agua y la lava | Los doce |
| Río, lago y mar | Tipo Agua | Cala y Risco |
| Lava | Tipo fuego | Brasa, Brote, Nube, Loto |
| Vendaval | Tipo viento | Nilo, Ocaso, Coral, Sombra |
| Corriente | Tipo rayo | Chispa, Cobre |
| Cielo | Voladores | Nilo, Brasa, Nube, Sombra |
| Copas | Todos, desde una seta de impulso | Los doce |
| Túnel | Excavadores | Brote, Chispa, Risco, Cobre |

Se sale en forma juvenil. Al ser adulto, el segundo tipo abre otra ruta: vendaval para Brasa y Cala, río para Chispa y lava para Sombra y Cobre. Los tipos son los de `affinities.gd`.

La carretera mide 1.019 m. Puedes salir al campo y reincorporarte cuando quieras. Se puede cruzar el río o la lava por las calzadas de piedra sin usar el elemento. La especialidad de surf de la Costa del Faro por sí sola no abre el río.

## Reglas

- Quien no es del tipo no entra: resbala por el borde y ve el motivo. Si cae dentro desde el aire, vuelve al último suelo firme y pierde 1,2 s.
- **Vuelo.** Impulso despega y aterriza, Salto sube y Freno baja. Dura 11 s en juvenil y 14 s en adulta, y se recarga en 5 s en el suelo. El aro dorado de cada montaña devuelve aire. Se puede cruzar cualquier cumbre, con un techo de 130 m.
- **Túnel.** Impulso entra y sale. Atraviesa montañas, crestas y rocas, pero no el río ni la lava. Bajo la montaña no se puede salir. Sin aire se avanza más despacio.
- **Copas.** Hay tres arboledas: robles del sur, atajo de la curva del pueblo y cerezos del norte. La seta rosa lanza a la primera copa. En cada una se rebota hacia la siguiente y solo hay que apuntar. La última da impulso. Quien se desvía cae al suelo sin castigo, salvo que debajo haya agua o lava que no pueda pisar.
- **Ráfaga y Bloqueo.** Ráfaga apunta al rival más cercano que tengas delante, hasta 30 m (Ocaso, 42). El aviso dura 0,7 s. Se evita bloqueando, girando o saltando fuera de la trayectoria, o bajo tierra. Usan `world/combat.gd`, con las mismas recargas y ventajas de tipo que tenía el circuito.
- **Cable.** Impulso cerca del cable engancha en el sentido de la marcha. Impulso o Salto suelta.
- Casas, molinos y faros cortan el paso. Se rodean o se sobrevuelan. El resto del decorado no choca.
- Un borde brusco lanza al corredor por el aire.
- Los orbes dan energía para evolucionar. Las flechas turquesa aceleran. Las rocas se saltan.
- El puesto en carrera se ordena por distancia recta a la meta.

## Código

- `map.gd`: geometría, permisos, relieve, objetos y construcciones. Calcula una vez una rejilla de 4 m que comparten la física y la malla. Para cambiar el trazado basta con editar sus listas (`COAST`, `PEAKS`, `RIVERS`, `LAVAS`, `HIGHWAY`, `TRAILS`, `LEGS`...).
- `sim.gd`: reglas a 60 pasos por segundo, sin nodos. `pilot.gd`: rivales, con las mismas órdenes que una persona. Calculan lo que falta hasta la meta desde cada nudo y eligen el siguiente tramo. La dificultad cambia cuánto se equivocan.
- `scenery.gd`: terreno, agua, lava, carretera y objetos. `landscape.gd`: materiales, cielo y grupos repetidos. `props.gd`: vegetación, volcán, cascadas, puentes, pueblos y barcos.
- `screen.gd` y `world.gd`: HUD y escena.
- `sheet.gd`: ficha del jugador. Divide la distancia a la meta en tres sectores y guarda su tiempo y su ruta principal, la velocidad máxima, los orbes, las copas seguidas y los adelantamientos mantenidos medio segundo.

No modifica `race.gd`, ni las carreras, récords o repeticiones de la Costa del Faro.

## Pruebas

`tests/world_test.gd` comprueba las reglas y `tests/world_scene_test.gd` la escena. `tests/world/bench.gd` mide tiempos. Un corredor en solitario, en difícil, que prefiere un elemento y lo alterna con los demás. Si lo abren varias especies, se indica el intervalo:

| Túnel | Río | Cielo | Vendaval | Corriente | Lava | Solo carretera |
|---|---|---|---|---|---|---|
| 36,6–40,9 s | 38,0 s | 38,0 s | 38,0–40,6 s | 39,2 s | 40,1 s | 41,6 s |

Cambian de terreno entre 2 y 7 veces por carrera. Con su mejor combinación, las doce especies mejoran el tiempo de la carretera.

En las doce primeras semillas por dificultad llegaron los doce corredores en las 36 carreras. Los tiempos redondeados fueron de 40 a 54 s en fácil, de 39 a 43 s en normal y de 37 a 41 s en difícil.

Para revisar el paisaje sin ventana ni GPU: `godot --headless --audio-driver Dummy --script tests/world/dump.gd` y después `node tests/world/preview.js build/isla.bin build/ [vista ...]`. También cuenta los triángulos y grupos a la vista.

La prueba `tests/island_road_test.gd` recorre cada metro de calzada a cinco distancias del eje y conduce las doce especies hasta la meta solo con dirección y acelerador. La desviación máxima observada fue de 6,00 m sobre una semianchura de 6,4 m. `world_scene_test.gd` compara la malla del asfalto con el terreno: queda al menos 0,21 m por encima.

## Límites

- Sin ataques ni bloqueo, repeticiones, contrarreloj ni LAN en este modo.
- Falta revisar la isla con GPU: materiales, espuma, humo, reflejos y fluidez. En las vistas de prueba hay de 49.000 a 360.000 triángulos y de 67 a 440 grupos, sin contar las hojas ni la pasada del reflejo.
- La escena tarda unos 3 s en construirse sin ventana en el equipo de desarrollo.
- El decorado se ha guiado por las notas de `roadmap/referencia.md`. El vídeo privado no estaba accesible en esta sesión.
- Los árboles, los farallones, los arcos, el túnel de la cornisa y las torres no chocan.
- Victorias en doce semillas: en normal, Cobre 4 y Brote, Chispa, Sombra y Loto 2 cada una. En difícil, Loto 5, Brote 4, Sombra 2 y Brasa 1. En fácil ganan casi siempre Cobre y Chispa (11 de 12).
- El HUD avisa de los dos próximos desvíos: nombre, metros y si hace falta evolucionar.
