# La isla

La travesía de Pre14 sale de la playa y termina en el cabo norte. El recorrido sugerido enlaza 25 controles a lo largo de 7,1 km. Cruza el mercado y la puerta de roca, rodea la sierra occidental y atraviesa el mirador hacia la península oriental. El último sector desciende al viaducto y sube por Poniente. Tab abre el mapa en el selector.

Durante la carrera mantén pulsado el botón derecho para girar la cámara sin cambiar de rumbo. Suéltalo para recuperar la vista de persecución.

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
| Mirador | Cornisa sobre una ensenada y túnel de roca, unos 25 m sobre la playa. Conecta las dos penínsulas |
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
- **Copas.** Hay cinco arboledas en el sur, el pueblo, el norte, el cabo y el acceso a la península oeste. La seta rosa lanza a la primera copa. En cada una se rebota hacia la siguiente y solo hay que apuntar. La última da impulso. Quien se desvía cae al suelo sin castigo, salvo que debajo haya agua o lava que no pueda pisar.
- **Derrape.** Freno, giro y acelerador a la vez. Las chispas y el indicador del HUD muestran la carga. A los 0,55 s da un miniturbo de 0,55 s y a los 1,15 s uno de 1,15 s. Se cobra al soltar.
- **Rebufo.** Correr pegado a la espalda de un rival, entre 3 y 15 m, da 2,6 m/s más a partir de 0,8 s.
- **Pirueta.** Un segundo Salto en el aire hace una voltereta. Si se aterriza bien, premia con 0,7 s de impulso. Se puede repetir a los 5 s.
- **Disparo** de Nilo, Brasa, Loto u Ocaso. Alcanza hasta 35 m (42 m para Ocaso) y anticipa el giro del rival. Hay 0,68 s para bloquear o salir de la trayectoria.
- **Carga** de Brote, Coral, Risco o Cobre. Acelera hacia un objetivo frontal a 8 m o menos. El golpe se resuelve en 0,35 s.
- **Patada** de Cala, Chispa, Nube o Sombra. Barre alrededor de la criatura hasta 5,5 m. Tarda 0,4 s. Para evitar los golpes cortos puedes saltar, separarte o bloquear con C o LB.
- **Cable.** Impulso cerca del cable engancha en el sentido de la marcha. El corredor se vuelve una esfera eléctrica. Un ataque al cable ocupado lo derriba y aturde. Bloqueo protege y Salto permite soltar el cable a tiempo.
- Casas, molinos y faros cortan el paso. Se rodean o se sobrevuelan. El resto del decorado no choca.
- Un borde brusco lanza al corredor por el aire.
- Los controles dan 10 EXP. Cada orbe, aro o acelerador da 2 una vez por corredor. La primera vez que usas una ruta especial ganas 4. Un acierto da 5, el bloqueo 3 y la esquiva 2. El rebufo, las piruetas, las copas y el miniturbo suman hasta 6 por tramo. El exceso de experiencia pasa a la siguiente barra. Las rocas se saltan.
- El puesto en carrera se ordena por control y distancia restante al siguiente control.

## Código

- `map.gd`: geometría, permisos, relieve, objetos y construcciones. Calcula una vez una rejilla de 4 m que comparten la física y la malla. Para cambiar el trazado basta con editar sus listas (`COAST`, `PEAKS`, `RIVERS`, `LAVAS`, `HIGHWAY`, `TRAILS`, `LEGS`...).
- `sim.gd`: reglas a 60 pasos por segundo, sin nodos. `pilot.gd`: rivales, con las mismas órdenes que una persona. Siguen los tramos de `cup.gd` con variaciones en la trazada, el ritmo y la reacción a ataques.
- `scenery.gd`: terreno, agua, lava, carretera y objetos. `landscape.gd`: materiales, cielo y grupos repetidos. `props.gd`: vegetación, volcán, cascadas, puentes, pueblos y barcos.
- `screen.gd` y `world.gd`: HUD y escena.
- `score.gd`: música y efectos de la isla. Tres pistas de 38,4 s suenan a la vez y sube o baja cada una según la carrera. Los sonidos son originales y se generan con `node audio/isla/compose.js`.
- `sheet.gd`: ficha del jugador. Agrupa los controles en tres sectores y guarda su tiempo y su ruta principal, la velocidad máxima, las copas seguidas y los adelantamientos mantenidos medio segundo.

Comparte con la raíz las especies (`species.gd`, `affinities.gd`), las criaturas (`runner.gd`, `adult_skin.gd`), el sonido, los ajustes y los controles. `kit.gd` reúne las piezas de malla por código. `props.gd` las cambia por los modelos de `private_art/escena` cuando existen.

## Pruebas

- `tests/cup_test.gd` simula seis participantes en cada dificultad, mide tiempos y registra las evoluciones y rescates.
- `tests/cup_rules_test.gd` comprueba que cada control sea único, los méritos, el cable y los permisos bajo tierra.
- `tests/world_tour_test.gd` sigue dos carreras con la cámara y comprueba la ficha de resultados.
- `tests/world_test.gd`, `tests/world_scene_test.gd` y `tests/world_feel_test.gd` comprueban el terreno, la escena, las maniobras, el sonido y la cámara.

## Límites

- Las repeticiones y las marcas guardan órdenes, no posiciones. Un cambio en la simulación puede invalidarlas. El reproductor avisa y no se sobrescribe ninguna.
- En LAN, el servidor manda. Entre estados, cada equipo solo simula a los jugadores. Los rivales siguen su rumbo y se corrigen con suavidad.
- La sala LAN no tiene contrarreloj, práctica ni grabación.
- Se revisaron capturas con GPU de la salida, los cables, el combate y la playa al atardecer. Falta medir los FPS del ejecutable durante una carrera completa.
- Las partidas y marcas de Pre14 se guardan en carpetas separadas. La sala LAN requiere la versión 9 del protocolo.
- La música y los efectos solo se han medido (picos y nivel medio). Falta escucharlos.
- El decorado se ha guiado por las notas de `roadmap/referencia.md`. El vídeo privado no estaba accesible en esta sesión.
- Los árboles, los farallones, los arcos, el túnel de la cornisa y las torres no chocan.

## Pre14 · Rachas y bifurcaciones

Cruza arcos, recoge orbes, pisa aceleradores o encadena derrapes con miniturbo, piruetas bien aterrizadas, golpes certeros, bloqueos y esquivas. Tres aciertos separados por menos de 4,5 segundos dan dos segundos de impulso y recuperan hasta un 35 % de aliento. Un golpe recibido o un rescate rompe la racha. Cada arco da 3 EXP una vez por carrera.

Los arcos turquesa se cruzan en tierra. También hay tres en el aire y dos grupos en los canales de agua y lava. En Punta Sur puedes atravesar el valle de los molinos y en el Faro tomar la cornisa. Las variantes vuelven al mismo control. Los rivales se reparten entre ambas trazadas según la semilla de la partida.

Los modelos locales opcionales `Cerezo.glb` y `CasaMolino.glb` van en `private_art/escena/`. Se usan con altura de una unidad y la base en el origen. Antes de importar, decodifica EXT_meshopt_compression y deshaz KHR_mesh_quantization. La prueba `pre14_test.gd` comprueba la malla y la escala si los archivos están presentes.
