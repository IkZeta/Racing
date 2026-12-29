# Conducción libre (T061)

En el título, N o L3 cambia entre conducción normal y libre. En la libre se gira el rumbo del corredor y el avance sale de hacia dónde mira: se puede ir recto, de lado o en sentido contrario. La normal no cambia. Contrarreloj, tutorial, retos y sala LAN usan siempre la normal.

## Reglas

- Sin girar, una ayuda acompaña la curva y mantiene el rumbo elegido. No lleva al centro ni acelera. Con más de 40° de desvío o al girar, no actúa.
- Los bordes, el acantilado, la salida de la bahía, el puente y las raíces son los mismos. Rozar un borde endereza y frena según el ángulo.
- Hay ocho puertas por vuelta, cada 100 m. Ocupan todo el ancho y cualquier altura, así que valen todas las rutas. Ir y volver por una no puntúa otra vez ni repone los objetos de la vuelta.
- El puesto se decide por los metros de recorrido, igual que en la normal. Retroceder hace perder puestos.
- Tras 8 s acelerando sin mejorar la marca, se vuelve al centro de la calzada, parado y protegido 1,5 s. Nunca se gana terreno: como mucho se vuelve a la última puerta cruzada. Quien se detiene a propósito no se mueve.
- La IA usa las mismas reglas de giro.

## Código

- `navigation.gd`: funciones puras de rumbo, bordes, puertas, recuperación y ayudas.
- `Race.new(personaje, nivel, semilla, true)` crea una carrera libre. `race.aim(corredor, carril)` devuelve el giro para ir a un carril en cualquiera de los dos modos.
- Cada corredor añade `heading` (0 sigue la pista, positivo a la derecha, ±PI en contra), `gate`, `best` y `lost`.
- **Estados.** La normal sigue en el estado 5, con los mismos campos y los mismos resultados que Pre7. La libre usa el estado 6. `restore()` admite los dos y ajusta el modo.

## Pruebas

`tests/navigation_test.gd` prueba el módulo suelto. `tests/free_race_test.gd` prueba la carrera: rutas por carretera, mar y puente, sentido contrario, meta, acantilado desde 16 rumbos, recuperación, restauración, estados no válidos, doce corredores en tres niveles y el cambio desde el título.

## Límites

- La vista no se ha revisado con imagen. La cámara sigue mirando hacia delante aunque se corra en sentido contrario: le corresponde a Codex.
- El recorrido sigue siendo la pista de 800 m con sus bordes. No hay terreno nuevo fuera de ella.
- Sin prueba de una persona ni de mando físico. Falta ajustar el tacto del giro jugando.
