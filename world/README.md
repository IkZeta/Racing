# La isla

La copa recorre la isla de unos 830 × 1.600 m en tres vueltas. Cada vuelta enlaza 18 controles en orden. La brújula apunta al siguiente y el minimapa muestra el camino sugerido. Desde el cabo se vuelve por Poniente y el viaducto, se cruza la ruta de ida y se baja a la playa. En los dos últimos tramos la arena junto al mar permite un 27 % más de velocidad en superficie.

![Mapa con las rutas](../roadmap/capturas/mundo/mapa.png)

Esquema de referencia de Pre11 generado con `tests/world/bench.gd`, no captura del juego. Azul, agua. Naranja, lava. Verde claro, vendaval. Líneas amarillas, cables. Marrón y blanco, túnel y vuelo. La franja azul oscura sigue la carretera y los puntos crema los senderos. Cuadros rojizos, casas. Blancos, molinos. Rojos, faros.

## Elegir corredor

El marco amarillo y la marca de verificación señalan al corredor elegido. Cada tarjeta muestra su elemento inicial y sus rutas especiales. La ficha inferior incluye también las rutas comunes y compara las tres formas. La salida siempre es en **cría**. Un signo **+** en la forma adulta indica qué ruta se abre al evolucionar.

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
| Mirador | Cornisa sobre una ensenada y túnel de roca, unos 25 m sobre la playa. Se pasa tanto a la ida como a la vuelta |
| Bahía | Bajada al mar, viaducto rojo con banderines y paso a nado bajo los arcos marinos |
| Cabo norte | Subida entre cerezos y pórticos, grieta de lava, desfiladero de viento, dos macizos y el control del cabo |
| Mar | Bajíos, rompientes, farallones, arcos, veleros e islotes en el horizonte |

Hay siete cables que se pueden usar y dos teleféricos decorativos. La carretera sube y baja con taludes, vallas y farolas.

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
- **Carretera.** Pasa por viaductos sobre el agua y la lava. La acompañan nueve senderos con calzadas de piedra.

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

Se sale como cría. Al ser adulto, el segundo tipo abre otra ruta: vendaval para Brasa y Cala, río para Chispa y lava para Sombra y Cobre. Los tipos son los de `affinities.gd`.

La carretera mide 1.786 m, 767 más que en Pre10. Puedes salir al campo y reincorporarte cuando quieras. Se puede cruzar el río o la lava por las calzadas de piedra sin usar el elemento. La especialidad de surf de la Costa del Faro por sí sola no abre el río.

## Reglas

- Quien no es del tipo no entra: resbala por el borde y ve el motivo. Si cae dentro desde el aire, vuelve al último suelo firme y pierde 1,2 s.
- **Vuelo.** Impulso despega y aterriza, Salto sube y Freno baja. Dura 8 s en cría, 11 s en juvenil y 14 s en adulta, y se recarga en 5 s en el suelo. El aro dorado de cada montaña devuelve aire. Se puede cruzar cualquier cumbre, con un techo de 130 m.
- **Túnel.** Impulso entra y sale. Atraviesa por debajo las zonas vedadas en superficie, incluidos ríos, lava y montañas. Busca suelo permitido y libre de edificios para salir. Sin aire se avanza más despacio.
- **Copas.** Hay cuatro arboledas: robles del sur, atajo de la curva del pueblo, cerezos del norte y cerezos del cabo. La seta rosa lanza a la primera copa. En cada una se rebota hacia la siguiente y solo hay que apuntar. La última da impulso. Quien se desvía cae al suelo sin castigo, salvo que debajo haya agua o lava que no pueda pisar.
- **Derrape.** Freno, giro y acelerador a la vez. Las chispas y el indicador del HUD muestran la carga. A los 0,55 s da un miniturbo de 0,55 s y a los 1,15 s uno de 1,15 s. Se cobra al soltar.
- **Rebufo.** Correr pegado a la espalda de un rival, entre 3 y 15 m, da 2,6 m/s más a partir de 0,8 s.
- **Pirueta.** Un segundo Salto en el aire hace una voltereta. Si se aterriza bien, premia con 0,7 s de impulso. Se puede repetir a los 5 s.
- **Ráfaga y Bloqueo.** Ráfaga apunta al rival más cercano que tengas delante, hasta 35 m (Ocaso, 42). El aviso direccional dura 0,8 s. Se evita bloqueando, girando o saltando fuera de la trayectoria, o bajo tierra. Usan `world/combat.gd`, con las mismas recargas y ventajas de tipo que tenía el circuito.
- **Cable.** Impulso cerca del cable engancha en el sentido de la marcha. El corredor se vuelve una esfera eléctrica. Un ataque al cable ocupado lo derriba y aturde. Bloqueo protege y Salto permite soltar el cable a tiempo.
- Casas, molinos y faros cortan el paso. Se rodean o se sobrevuelan. El resto del decorado no choca.
- Un borde brusco lanza al corredor por el aire.
- Solo hay orbes en la práctica. En carrera suman los controles, el combate y las maniobras. Las flechas turquesa aceleran. Las rocas se saltan.
- El puesto en carrera se ordena por vuelta, control y distancia restante al siguiente control.

## Código

- `map.gd`: geometría, permisos, relieve, objetos y construcciones. Calcula una vez una rejilla de 4 m que comparten la física y la malla. Para cambiar el trazado basta con editar sus listas (`COAST`, `PEAKS`, `RIVERS`, `LAVAS`, `HIGHWAY`, `TRAILS`, `LEGS`...).
- `sim.gd`: reglas a 60 pasos por segundo, sin nodos. `pilot.gd`: rivales, con las mismas órdenes que una persona. Siguen los tramos de `cup.gd` con variaciones en la trazada, el ritmo y la reacción a ataques.
- `scenery.gd`: terreno, agua, lava, carretera y objetos. `landscape.gd`: materiales, cielo y grupos repetidos. `props.gd`: vegetación, volcán, cascadas, puentes, pueblos y barcos.
- `screen.gd` y `world.gd`: HUD y escena.
- `score.gd`: música y efectos de la isla. Tres pistas de 38,4 s suenan a la vez y sube o baja cada una según la carrera. Los sonidos son originales y se generan con `node audio/isla/compose.js`.
- `sheet.gd`: ficha del jugador. Divide la distancia a la meta en tres sectores y guarda su tiempo y su ruta principal, la velocidad máxima, las copas seguidas y los adelantamientos mantenidos medio segundo.

Comparte con la raíz las especies (`species.gd`, `affinities.gd`), las criaturas (`runner.gd`, `adult_skin.gd`), el sonido, los ajustes y los controles. `kit.gd` reúne las piezas de malla por código. `props.gd` las cambia por los modelos de `private_art/escena` cuando existen.

## Pruebas

- `tests/cup_test.gd` simula seis participantes en cada dificultad, mide tiempos y registra las evoluciones y rescates.
- `tests/cup_rules_test.gd` comprueba las tres vueltas, los méritos, el cable y los permisos bajo tierra.
- `tests/world_tour_test.gd` sigue dos carreras con la cámara y comprueba la ficha de resultados.
- `tests/world_test.gd`, `tests/world_scene_test.gd` y `tests/world_feel_test.gd` comprueban el terreno, la escena, las maniobras, el sonido y la cámara.

## Límites

- Las repeticiones y las marcas guardan órdenes, no posiciones. Un cambio en la simulación puede invalidarlas. El reproductor avisa y no se sobrescribe ninguna.
- En LAN, el servidor manda. Entre estados, cada equipo solo simula a los jugadores. Los rivales siguen su rumbo y se corrigen con suavidad.
- La sala LAN no tiene contrarreloj, práctica ni grabación.
- Falta revisar la isla con GPU: materiales, espuma, humo, reflejos y fluidez. En las vistas de prueba hay de 49.000 a 360.000 triángulos y de 67 a 440 grupos, sin contar las hojas ni la pasada del reflejo.
- La escena tarda unos 3 s en construirse sin ventana en el equipo de desarrollo, con 2,1 millones de triángulos en total. La rejilla descarta por bloques los segmentos lejanos y pasó de 5,4 a 1,2 s.
- La música y los efectos solo se han medido (picos y nivel medio). Falta escucharlos.
- El decorado se ha guiado por las notas de `roadmap/referencia.md`. El vídeo privado no estaba accesible en esta sesión.
- Los árboles, los farallones, los arcos, el túnel de la cornisa y las torres no chocan.
