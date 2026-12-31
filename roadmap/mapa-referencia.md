# Ráfaga · Mapa, cámara y rivales frente a la referencia

Propuesta para la versión siguiente a Pre14. Compara `codex-local/pre14` (f1d4346) con el juego web de referencia, observado el 31 de diciembre de 2026 en una demostración y en una carrera de un minuto con su piloto automático. Se tomaron 75 capturas, que quedan fuera del repositorio. Los valores de cámara y rivales salen de leer el código que el navegador recibe. No se ha copiado código, trazado, modelos, texturas ni sonido, y no deben copiarse. Aquí solo hay principios de composición, aplicados a nuestra isla y a nuestras criaturas.

## Conclusión

La isla tiene más contenido que la referencia: volcán, lava, cables, copas, túneles, pueblos y dos penínsulas. Se ve más pobre porque **la carrera pasa lejos de ese contenido**. La referencia construye una cornisa estrecha y coloca todo a pocos metros del corredor. Nosotros construimos una isla y la cruzamos por caminos de tierra.

## Qué rodea al corredor

`tests/world/composition.gd` recorre los 25 sectores cada 5 m.

| Medida en Pre14 | Resultado | Objetivo propuesto |
|---|---:|---:|
| Recorrido sobre asfalto | 13 % | 70 % o más |
| Mar a la vista, en un cono de 70° y a menos de 400 m | 17 % | 50 % o más |
| Pared o talud de más de 8 m a menos de 32 m | 2 % | 15 % o más |
| Árboles o construcciones altos a los dos lados | 24 % | 25 a 35 %, en grupos |
| Ningún elemento alto a los lados | 33 % | 15 % o menos, solo si se ve el mar |
| Recta más larga | 220 m | 120 m |

Los objetivos son una decisión de diseño propuesta. No son medidas de la referencia.

Casos que lo resumen:

- **Pinar, Faro, Ensenada y Bahía** tienen un 0 % de mar a la vista. Tres de los cuatro llevan nombre de costa.
- **Viaducto** es el mejor sector: 100 % de asfalto y 100 % de mar. Es también el que más se parece a la referencia.
- **13 de los 25 sectores** tienen 5 m de desnivel o menos. En un terreno llano, el primer árbol tapa el horizonte.

### Causa en el código

`_roadside`, `_verges`, `_rails` y `_cherry_road`, en `world/props.gd`, recorren `land.road`, que es solo `HIGHWAY`. El recorrido sugerido va en su mayor parte por `WEST` y `EAST`, que están en `TRAILS`. Esos tramos no reciben hierba de arcén, árboles de borde, copas sobre la calzada, vallas ni farolas. Solo `ORCHARD` y `RIDGE` tienen decoración propia. Además `_woods` deja libres 9,5 m a cada lado del eje de un sendero que mide 4,5 m de media anchura: quedan unos 5 m vacíos justo donde más se mira.

`scenery.gd::_roads` pinta esos tramos con el material de tierra. El asfalto mojado con reflejo, que es lo más vistoso de la referencia y ya lo tenemos hecho, solo se ve en el 13 % de la carrera.

## Qué hace la referencia

| Principio | Cómo se ve | Traducción a Ráfaga |
|---|---|---|
| Cornisa asimétrica | Talud o roca a un lado, mar abierto al otro. El lado cambia | Sectores con un lado cerrado y otro abierto |
| Borde lleno | Arbustos pegados al asfalto, sin franja vacía | Masa baja y continua entre 5 y 8 m del eje |
| Un hito al fondo | Arco, casa, molino o par de cerezos donde termina la recta | Un hito por sector, en el eje de la salida de la curva |
| Compresión y apertura | Arco de roca oscuro y después el mar entero | Cinco puertas de roca antes de cinco panorámicas |
| Suelo que refleja | Los charcos duplican cielo y cerezos | Asfalto mojado en todo el recorrido principal |
| Tres planos | Arbustos nítidos, acantilado medio, sierra azul muy clara | Más separación por niebla entre 150 y 600 m |
| Color escaso | Verde lima, azul y gris. El rosa aparece poco y destaca | Cerezos agrupados y más claros. El magenta de `mundo_huerto` compite con el corredor |

## Ritmo propuesto

El recorrido y los controles se conservan. A unos 24 m/s, cada franja dura entre 25 y 50 s. Dentro de ella la vista debería cambiar cada 150 a 200 m.

| Franja | Sectores | Carácter | Cambio principal |
|---|---|---|---|
| 1 | Duna a Molino | Salida, pueblo y puerta de roca | Asfaltar Volcán y Mercado. Talud de 10 a 14 m a un lado en Volcán |
| 2 | Caleta a Aguja | Cornisa del oeste | Subir la rasante de 8 a 12 m y bajar el terreno hacia el mar. Es la gran panorámica de la primera mitad |
| 3 | Ensenada a Cornisa | Bosque cerrado y salida al mar | Ensenada y Pinar bajo copas, con un arco al final. Cornisa se abre de golpe |
| 4 | Cerezos a Molinos | Cerezos y colada | Cerezos en tres grupos con claros. Colada como contraste oscuro |
| 5 | Salinas a Manglar | Costa del este | Faro visible desde Salinas y mar en Faro. Romper la recta de 220 m con dos curvas suaves |
| 6 | Terrazas a Viaducto | Descenso | Terrazas con muros bajos. Bahía debe enseñar la bahía antes de llegar al puente |
| 7 | Colmillo a Meta | Final en alto | Roca a la derecha, mar a la izquierda y meta visible desde 200 m |

## Cambios, por orden

| Orden | Cambio | Archivos | Coste | Efecto |
|---|---|---|---|---|
| 1 | Asfaltar `WEST` y `EAST`. Dejar de tierra los atajos, `ORCHARD` y `RIDGE`, así la superficie informa de la ruta | `scenery.gd`, `map.gd` | Bajo | Muy alto |
| 2 | Hacer que `_roadside`, `_verges` y `_rails` reciban una lista de trazados y aplicarlos a `WEST` y `EAST` | `props.gd` | Bajo | Muy alto |
| 3 | Seto bajo continuo entre 5 y 8 m del eje, con huecos hacia el mar y en cada salida de ruta | `props.gd` | Medio | Alto |
| 4 | Reducir el campo de visión base, ver la sección siguiente | `world.gd` | Muy bajo | Alto |
| 5 | Taludes y rasante de las franjas 2, 5 y 7 | `map.gd` | Alto | Muy alto |
| 6 | Cinco puertas de roca y un hito por sector | `props.gd`, `map.gd` | Medio | Alto |
| 7 | Cerezos más claros y agrupados, y niebla por distancia | `props.gd`, `world.gd` | Bajo | Medio |

Los cuatro primeros no mueven el trazado y se pueden comparar con las capturas actuales. El quinto cambia la física y los tiempos de los rivales, así que conviene hacerlo aparte. Ampliar el asfalto exige revisar tres cosas: el reflejo usa el nodo `Highway` como referencia, `_firm` y `_roadway` se calculan con la carretera de 7,2 m y los senderos miden 4,5 m de media anchura.

## Cámara

Los dos motores miden el campo de visión en vertical, así que los valores se pueden comparar.

| | Ráfaga Pre14 | Referencia en pantalla apaisada |
|---|---:|---:|
| En carrera, a velocidad normal | 72° (66 más velocidad) | 53 a 58°, y hasta 8 más según la velocidad visual |
| Con impulso | Hasta 85° | Tope de 84 a 88° |
| Diferencia aproximada | 13° | 25 a 30° |

El tope es parecido. Cambia el punto de partida: una base estrecha agranda el fondo y al corredor, y hace que el impulso se note el doble. Propuesta para `_follow`: base de 58°, hasta 6 por velocidad y 20 en total por impulso, con el ajuste «Campo de visión» del jugador sumado como ahora. Hay que probar el mareo y la lectura de las curvas cerradas. El ajuste de movimiento de cámara debe seguir reduciendo la apertura.

## Dirección

La simulación ya suaviza el eje (6,5 por segundo al girar y 9,5 al soltar) y la conducción es libre. No conviene copiar el movimiento lateral sobre una curva de la referencia. Falta un detalle de presentación: en `_flex` el giro propio del cuerpo solo responde al derrape. Añadir una guiñada pequeña con `r.steer`, a unos 8 por segundo, daría peso sin tocar el control.

## Rivales

Los nuestros siguen el punto siguiente del tramo con un desvío lateral fijo por sector. Solo reaccionan a rocas y ataques, no a los demás corredores. La referencia valora 27 posiciones laterales unas 30 veces por segundo y elige la de menor coste.

Propuesta para `world/pilot.gd`: valorar 7 posiciones entre los bordes cada 0,1 s. El coste suma obstáculos, corredores cercanos, distancia a la trazada y cambio de rumbo, y resta orbes y aceleradores. La dificultad regula la frecuencia y el error. La decisión debe depender solo del estado y de la semilla para conservar las repeticiones.

## Comprobaciones

1. `composition.gd` antes y después de cada cambio.
2. Las mismas vistas de `world_scene_test.gd` en el escritorio aislado: oeste, este, ensenada, bahía y meta.
3. `world_perf_test.gd`. El seto y el reflejo son los dos costes que hay que vigilar.
4. `world_test.gd`, `world_tour_test.gd` y tres carreras completas si cambia la rasante.

## Límites

- La referencia solo se observó en sus rutas de tierra y aire, con un personaje. No se recorrió la ruta de agua ni se midieron sus porcentajes.
- La medida de nuestro recorrido sigue la línea sugerida. Los atajos, el vuelo y el agua no cuentan.
- La vista al mar tiene en cuenta el relieve, no los árboles: el valor real será algo menor. En «Ningún elemento alto» no se cuentan arbustos ni hierba.
- Las propuestas no están implementadas. El reparto y la numeración de tareas corresponden a Codex Local.
