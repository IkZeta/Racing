# La isla

El juego abre aquí. Hay una isla de unos 830 × 1.600 m con una salida, una meta y ningún paso obligatorio. Se puede ir en cualquier dirección. La columna de luz marca la meta.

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
| Mirador | Cornisa sobre una ensenada y túnel de roca, unos 25 m sobre la playa. Era la meta y ahora es la mitad del viaje |
| Bahía | Bajada al mar, viaducto rojo con banderines y paso a nado bajo los arcos marinos |
| Cabo norte | Subida entre cerezos y pórticos, grieta de lava, desfiladero de viento, dos macizos y la meta |
| Mar | Bajíos, rompientes, farallones, arcos, veleros e islotes en el horizonte |

Hay cinco cables que se pueden usar y dos teleféricos decorativos. La carretera sube y baja con taludes, vallas y farolas.

![Volcán y colada](../roadmap/capturas/mundo/volcan.png)
![Cornisa y túnel antes del mirador](../roadmap/capturas/mundo/cornisa.png)
![Sobrevolando la meseta](../roadmap/capturas/mundo/meseta.png)
![Bahía y viaducto](../roadmap/capturas/mundo/bahia.png)
![Cabo norte](../roadmap/capturas/mundo/cabo.png)
![Grieta de lava del cabo](../roadmap/capturas/mundo/grieta.png)

Estas vistas se dibujan en la CPU con `tests/world/preview.js` a partir de la geometría del juego. Muestran forma, escala y composición. La bola naranja marca al corredor. No incluyen las hojas, los corredores, los reflejos ni los shaders.

## Rutas entremezcladas

No hay una ruta por especie de la salida a la meta. La isla es una red de tramos que salen de la carretera, la cruzan y vuelven a ella. En cada nudo se puede seguir por otro elemento.

- **Agua.** El lago recibe el deshielo del norte y alimenta dos brazos. Uno cruza la isla de oeste a este y vuelve. Los dos se juntan antes del mar. Dos torrentes bajan de Pico Alba.
- **Lava.** Una colada va del volcán al mar y otra rama llega hasta el río. La grieta del nordeste cruza hacia el oeste y termina en el otro brazo. Donde se encuentran con el agua hay vapor y una costra de basalto que cualquiera puede pisar.
- **Carretera.** Pasa por viaductos sobre el agua y la lava. La acompañan seis senderos con calzadas de piedra.

La prueba cuenta 55 cruces entre elementos fuera de los nudos y 13 nudos con tres elementos o más.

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

La carretera mide 1.786 m, 767 más que en Pre10. Puedes salir al campo y reincorporarte cuando quieras. Se puede cruzar el río o la lava por las calzadas de piedra sin usar el elemento. La especialidad de surf de la Costa del Faro por sí sola no abre el río.

## Reglas

- Quien no es del tipo no entra: resbala por el borde y ve el motivo. Si cae dentro desde el aire, vuelve al último suelo firme y pierde 1,2 s.
- **Vuelo.** Impulso despega y aterriza, Salto sube y Freno baja. Dura 11 s en juvenil y 14 s en adulta, y se recarga en 5 s en el suelo. El aro dorado de cada montaña devuelve aire. Se puede cruzar cualquier cumbre, con un techo de 130 m.
- **Túnel.** Impulso entra y sale. Atraviesa montañas, crestas y rocas, pero no el río ni la lava. Bajo la montaña no se puede salir. Sin aire se avanza más despacio.
- **Copas.** Hay cuatro arboledas: robles del sur, atajo de la curva del pueblo, cerezos del norte y cerezos del cabo. La seta rosa lanza a la primera copa. En cada una se rebota hacia la siguiente y solo hay que apuntar. La última da impulso. Quien se desvía cae al suelo sin castigo, salvo que debajo haya agua o lava que no pueda pisar.
- **Derrape.** Freno, giro y acelerador a la vez. Las chispas y el indicador del HUD muestran la carga. A los 0,55 s da un miniturbo de 0,55 s y a los 1,15 s uno de 1,15 s. Se cobra al soltar.
- **Rebufo.** Correr pegado a la espalda de un rival, entre 3 y 15 m, da 2,6 m/s más a partir de 0,8 s.
- **Pirueta.** Un segundo Salto en el aire hace una voltereta. Si se aterriza bien, premia con 0,7 s de impulso. Se puede repetir a los 5 s.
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
- `score.gd`: música y efectos de la isla. Tres pistas de 38,4 s suenan a la vez y sube o baja cada una según la carrera. Los sonidos son originales y se generan con `node audio/isla/compose.js`.
- `sheet.gd`: ficha del jugador. Divide la distancia a la meta en tres sectores y guarda su tiempo y su ruta principal, la velocidad máxima, los orbes, las copas seguidas y los adelantamientos mantenidos medio segundo.

Comparte con la raíz las especies (`species.gd`, `affinities.gd`), las criaturas (`runner.gd`, `adult_skin.gd`), el sonido, los ajustes y los controles. `kit.gd` reúne las piezas de malla por código. `props.gd` las cambia por los modelos de `private_art/escena` cuando existen.

## Pruebas

`tests/world_test.gd` comprueba las reglas y `tests/world_scene_test.gd` la escena. `tests/world/bench.gd` mide tiempos. Un corredor en solitario, en difícil, que prefiere un elemento y lo alterna con los demás. Si lo abren varias especies, se indica el intervalo:

| Vendaval | Túnel | Río | Lava | Copas | Cielo | Corriente | Solo carretera |
|---|---|---|---|---|---|---|---|
| 61,3–65,8 s | 61,3–64,6 s | 62,4 s | 63,8–66,6 s | 63,6–68,5 s | 64,8 s | 67,1–67,4 s | 71,0 s |

Cambian de terreno entre 6 y 12 veces por carrera. Con su mejor combinación, las doce especies mejoran el tiempo de la carretera.

En las doce primeras semillas por dificultad llegaron los doce corredores en las 36 carreras. Los tiempos redondeados fueron de 67 a 85 s en fácil, de 63 a 75 s en normal y de 61 a 72 s en difícil. En Pre10 una carrera duraba unos 40 s.

`tests/world_feel_test.gd` comprueba el derrape, el rebufo, la pirueta, la música y las reacciones del cuerpo y la cámara.

Para revisar el paisaje sin ventana ni GPU: `godot --headless --audio-driver Dummy --script tests/world/dump.gd` y después `node tests/world/preview.js build/isla.bin build/ [vista ...]`. También cuenta los triángulos y grupos a la vista.

La prueba `tests/island_road_test.gd` recorre cada metro de calzada a cinco distancias del eje y conduce las doce especies hasta la meta solo con dirección y acelerador. La desviación máxima observada fue de 6,00 m sobre una semianchura de 6,4 m. `world_scene_test.gd` compara la malla del asfalto con el terreno: queda al menos 0,21 m por encima.

## Límites

- Las repeticiones y las marcas guardan órdenes, no posiciones. Un cambio en la simulación puede invalidarlas. El reproductor avisa y no se sobrescribe ninguna.
- En LAN, el servidor manda. Entre estados, cada equipo solo simula a los jugadores. Los rivales siguen su rumbo y se corrigen con suavidad.
- La sala LAN no tiene contrarreloj, práctica ni grabación.
- Falta revisar la isla con GPU: materiales, espuma, humo, reflejos y fluidez. En las vistas de prueba hay de 49.000 a 360.000 triángulos y de 67 a 440 grupos, sin contar las hojas ni la pasada del reflejo.
- La escena tarda unos 3 s en construirse sin ventana en el equipo de desarrollo, con 2,1 millones de triángulos en total. La rejilla descarta por bloques los segmentos lejanos y pasó de 5,4 a 1,2 s.
- La música y los efectos solo se han medido (picos y nivel medio). Falta escucharlos.
- El decorado se ha guiado por las notas de `roadmap/referencia.md`. El vídeo privado no estaba accesible en esta sesión.
- Los árboles, los farallones, los arcos, el túnel de la cornisa y las torres no chocan.
- Victorias en doce semillas: en normal, Brasa 4, Cala y Nube 3 y Sombra 2. En difícil, Brasa y Cala 4, Sombra 3 y Brote 1. En fácil, Cobre 6, Cala 3, Brasa 2 y Chispa 1. Brasa, Nube y Sombra suman 16 de las 24 carreras en normal y difícil.
- El HUD avisa de los dos próximos desvíos: nombre, metros y si hace falta evolucionar.
