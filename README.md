# Ráfaga — Copa del Alba

[Roadmap compartido y reparto de tareas](roadmap/README.md) · Abre `roadmap/index.html` en el navegador para ver el tablero interactivo.

Abre project.godot con Godot 4.7.2 y pulsa F5. La escena genera el circuito y las criaturas con GDScript. La versión editable recuperada está en ab945d4. Conserva intacto recovery/Rafaga.pck.

[Galería de las 36 formas](roadmap/arte/etapas/index.html) · Las pisadas cambian entre asfalto, pétalos, roca con eco y ceniza.

## Mundo abierto

Pulsa **K**, **LT** o **Mundo abierto** en el título. Los doce corredores pueden ir de la salida a la meta por la carretera asfaltada de 1.135 m. Puedes salir y reincorporarte libremente. Cada criatura tiene acceso a otras rutas según su tipo o su forma de desplazarse. [Mapa, reglas y límites](world/README.md).

## 0.2 Pre8

Pulsa **F2** en el título o la pausa de una carrera individual, haz clic en **Ajustes** o pulsa el stick izquierdo (L3). Cambia de pestaña con Q/E o LB/RB. Usa las flechas o la cruceta para elegir y cambiar valores. Intro o A guarda. Esc o B cancela. Supr o Y recupera los valores iniciales antes de guardar. La configuración se guarda en `user://ajustes.cfg`.

| Pestaña | Opciones |
|---|---|
| Pantalla | Ventana o pantalla completa nativa, seis resoluciones de ventana de 960 × 540 a 3840 × 2160, VSync, límite de FPS y tope de 30 FPS al perder el foco. La ventana se reduce si no cabe en el escritorio. Confirma los cambios de pantalla en 12 segundos o se restaura la anterior. |
| Gráficos | MSAA hasta 8×, sombras solares, nubes, estelas y efectos de pantalla. |
| Sonido | Mezcla general, habilidades y avisos, ambiente y movimiento, pisadas y viento. M sigue alternando el silencio durante la carrera. |
| Carrera | Distancia de cámara, ajuste del campo de visión, inclinación, zoom de impulso y consejos de ruta. Los avisos de ataque siguen activos. |

En la bahía, salta hacia la derecha y surfea con Cala, Ocaso, Coral o Loto desde juvenil. Pasa por los tres arcos turquesa de los metros 98, 123 y 149 para recibir al menos 0,8 s de impulso en cada uno. Apunta al orbe y mantén el acelerador. Los aros dorados son para el vuelo.

La costa incorpora el faro del canal, vegetación, espuma y veleros. En el bosque, las guirnaldas y las ráfagas de pétalos marcan el puente y el camino bajo los cerezos. Se han revisado el apoyo de las patas, la cola, el planeo, la inclinación en el agua y la evolución en movimiento.

Pre8 usa LAN 5, estado 6 para la conducción normal y estado 7 para la libre. Para jugar en red, instala la misma versión en ambos equipos. Las repeticiones y los récords de versiones anteriores se conservan en sus carpetas originales. En el título, pulsa **N** o **B** o haz clic en **Conducción** para probar el modo libre con cámara de rumbo.

### Controles de carrera

- Sigue por la costa o, desde el borde derecho, pulsa D y Espacio para saltar a la bahía. El surf empieza en la forma juvenil de una especie de agua.
- Tras la bahía gira a la izquierda hacia el Puente de la Luna o continúa por la carretera. Las dos rutas vuelven a unirse antes de la cueva.
- Desde juvenil, pulsa Shift con Brasa para volar. Mantén Espacio para ganar altura y S para descender. Suelta ambos para planear. Cruza los tres aros dorados sobre el mar para recibir impulso.
- Con una especie excavadora, pulsa Shift y mantén S para profundizar, incluso junto al cable. Espacio permite salir. Bajo las raíces de los cerezos puedes pasar entre las dos rutas al superar 1,35 m de profundidad.
- La altura y la profundidad se controlan durante 3,2 s en juvenil y 5 s en adulta al iniciar el pilotaje. Sigue usando W y A/D para conducir. En el modo normal se mantiene el avance sobre el eje del circuito.

La distribución privada local incluye los tres modelos con proporciones distintas por edad. El repositorio conserva las criaturas de Godot y admite los modelos opcionales de forma local. La LAN utiliza la conducción normal. Usa la misma versión en ambos equipos.

### Conducción libre

N o B en el título activa la [conducción libre](navigation.md): el rumbo decide hacia dónde se avanza y se puede ir en cualquier dirección. El modo libre se aplica a la carrera individual con rivales. En contrarreloj, tutorial, retos y LAN se mantiene el control normal.

### Bahía del Faro

Entre los metros 60 y 196, sigue por asfalto o salta por la derecha para [entrar a la bahía](roadmap/capturas/pre6/orilla.png). El agua queda hasta 4 m más abajo, así que hay que saltar o volar para bajar. Busca los tres orbes y vuelve a tierra por la salida, donde el agua sube al nivel de la carretera. Antes de ella el acantilado cierra el paso salvo a un salto más alto que él. Las especies con [surf](roadmap/capturas/pre6/surf.png) ganan velocidad en el agua a partir de la etapa juvenil. Las demás pueden cruzar con una penalización. La salida se estrecha progresivamente.

En LAN usa la misma versión en ambos equipos. Las repeticiones de desarrollo anteriores al cambio de trazado usan un estado incompatible. Se conservan en disco.

H o cruceta arriba abre las [repeticiones](replay/README.md). Al terminar una carrera normal, V o Y reproduce la última. J o cruceta abajo abre los [cuatro retos](practice/README.md). También puedes pulsar los botones del menú con el ratón. Esc o B regresa desde el reproductor o el selector de retos. P o Start conserva el tutorial guiado.

L o R3 abre la [sala LAN](net/README.md) para dos jugadores. Intro crea una partida y U permite unirse por IP local. El servidor solo arranca al crear la sala.

## Primera prueba de la 0.2

[Escenarios y defensa en imágenes](roadmap/capturas/README.md). La costa, los cerezos, los cristales y la lava conservan la misma trazada. Al recibir un aviso, aparta al corredor al menos 1,8 m del punto de mira durante los 0,7 s anteriores al impacto o pulsa el bloqueo. Un bloqueo acertado tarda cinco segundos en recargarse. Las rocas se siguen saltando.

## Práctica

P en el menú, o Start en el mando, abre nueve lecciones cortas: correr, saltar, evolucionar, bloquear, atacar y las cuatro especialidades. Cada una espera a que aceleres. Si fallas, se repite sola. R o Back la reinician y se puede salir desde la pausa. Al volver, sigue por la última lección mientras no cierres el juego.

## Cambiar controles

O en el menú, o Back en el mando, abre la pantalla de controles. Se pueden cambiar las nueve acciones de carrera en teclado y mando, también a gatillos y sticks. Si la tecla ya se usa, las dos acciones se intercambian. Los avisos de la carrera muestran las teclas elegidas.

Escape, Intro, R, M, Start y Back están reservados para los menús, la pausa y el reinicio. Los cambios se guardan en `user://controles.json`. "Restaurar controles originales" recupera los de la tabla.

## Contrarreloj

En el menú, pulsa T o X en el mando para correr sin rivales contra el fantasma de tu mejor carrera con ese personaje. El recuadro superior muestra la diferencia en segundos en el mismo punto de la pista. En los resultados se comparan las tres vueltas. Cada personaje guarda su récord en la carpeta de datos del usuario, en `contrarreloj-pre8/`. Los récords anteriores permanecen separados.

## Controles y pausa

En el menú, pulsa V o Y en el mando o elige una etapa con el ratón. Todas las carreras empiezan como cría. Con la energía al 100 %, pulsa E o Y para pasar a juvenil y repite para llegar a adulta.

| Acción | Teclado | Mando estándar (Xbox) |
|---|---|---|
| Dificultad en el menú | Q/E o clic en el nivel | LB/RB |
| Seleccionar o girar | A/D o ←/→ | Stick izquierdo o cruceta horizontal |
| Contrarreloj en el menú | T | X |
| Conducción normal o libre en el menú | N | B |
| Cambiar controles en el menú | O | Back |
| Práctica en el menú | P | Start |
| Empezar o repetir desde resultados | Intro | A |
| Correr / frenar | W/S o ↑/↓ | RT progresivo / LT |
| Saltar / atacar | Espacio / F | A / X |
| Evolucionar / impulso | E / Mayús | Y / RB |
| Bloquear durante un aviso | C | LB |
| Pausar o reanudar | Esc | Start |
| Repetir durante carrera, pausa o resultados | R | Back |
| Volver al título | Q en pausa, Esc en resultados o cuenta | B en pausa o resultados |

Start también pausa la cuenta atrás. Al perder el foco durante la cuenta o la carrera se congelan los tiempos y se borran las entradas pendientes. Recuperar el foco no reanuda el juego. Pulsa Esc o Start y vuelve a accionar los controles de movimiento. M activa o desactiva el sonido.

Durante el aturdimiento puedes girar y acelerar con velocidad objetivo reducida. Salto, ataque, evolución e impulso se descartan al pulsar y requieren una pulsación nueva tras recuperarte. Mantener el botón o el eco del teclado no repite acciones. Si teclado y mando solicitan la misma acción en el mismo paso, se ejecuta una sola vez.

## Pruebas y compilación

Desde la raíz, con las plantillas oficiales de Godot 4.7.2 instaladas, ejecuta en Bash

```sh
tests/run.sh
mkdir -p build
godot --headless --export-release "Windows Desktop" build/Rafaga.exe
godot --headless --main-pack build/Rafaga.pck --quit-after 10
```

Comprueba que cada prueba indique OK. Las autocomprobaciones fail_* deben devolver 1. Distribuye juntos Rafaga.exe y Rafaga.pck. Consulta [la prueba automatizada en Windows y el SHA-256 de la candidata 0.1](tests/windows/README.md). Los FPS requieren una prueba gráfica.

## Colaboración

Trabaja desde main actualizado y usa una rama por tarea. Separa los cambios en race.gd (simulación), runner.gd (criaturas), track.gd (circuito) y main.gd (integración). Race.step admite comandos externos por índice de corredor. La red y la sincronización aún están pendientes.

## 0.2 Pre4 · Especialidades

En el menú, G alterna entre doce especies y seis parejas. Al elegir parejas, se repiten las seis especies consecutivas a partir de la elegida. Cada participante tiene control, energía y animación propios. V o Y previsualizan las etapas. Sal como cría, completa la energía y evoluciona con E o Y. Activa la especialidad con Mayús o RB durante 0,8 s en juvenil y 1,25 s en adulta.

| Corredores | Especialidad |
|---|---|
| Nilo, Brasa, Nube y Sombra | [Vuelo](roadmap/capturas/pre4/modalidad1.png) por encima de rocas. Despega con antelación. |
| Cala, Ocaso, Coral y Loto | [Surf](roadmap/capturas/pre4/modalidad2.png) con más giro y atracción de orbes. Desde juvenil se activa gratis al entrar al mar por la derecha. |
| Brote, Chispa, Risco y Cobre | [Túnel](roadmap/capturas/pre4/modalidad8.png) bajo rocas y ataques. Saltar interrumpe la inmersión. |
| Chispa y Cobre | [Cable](roadmap/capturas/pre4/modalidad5.png) en lugar de túnel cuando aparece el aviso. Tramos de 30 a 165 y de 610 a 760 m. Hace falta recorrido para volver al carril inicial. |

Desde la etapa juvenil, esquivar con Viento da impulso, un impacto de Fuego reduce 0,8 s la recarga del impulso y un bloqueo manual de Agua la reduce 1 s. Rayo domina Agua y es vulnerable a Viento. Se aplica una sola ventaja por golpe.

En la etapa adulta, Brasa y Sombra combinan Fuego y Viento para recortar 1,25 s la recarga del ataque al esquivar. Cala combina Agua y Viento para acelerar al bloquear. Al bajar del cable, Chispa (Rayo y Agua) recibe escudo y Cobre (Rayo y Fuego) recibe turbo. Las rocas siguen ignorando el escudo.

Los modelos animados de esta versión se construyen en Godot. El [prototipo de red](net/README.md) es una prueba local separada del juego.
