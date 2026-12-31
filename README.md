# Ráfaga — Copa del Alba

[Roadmap compartido y reparto de tareas](roadmap/README.md) · Abre `roadmap/index.html` en el navegador para ver el tablero interactivo.

Abre project.godot con Godot 4.7.2 y pulsa F5. La isla y las criaturas se generan con GDScript. Conserva intacto recovery/Rafaga.pck.

[Galería de las 36 formas](roadmap/arte/etapas/index.html)

## La isla

Elige una de las doce criaturas y corre contra cinco rivales. La travesía de Pre13 une la playa y el cabo norte por las dos penínsulas. Sigue los 25 controles de la ruta de 7,1 km o recorta entre ellos. La carrera dura unos cinco minutos. La carretera, el río, la lava, el vendaval, los cables, las copas de los árboles, los túneles y el cielo se cruzan por toda la isla. Cada criatura tiene acceso a unas rutas u otras según su tipo y su forma de desplazarse. Al evolucionar se abren más. [Mapa, reglas y límites](world/README.md).

El circuito cerrado se retiró en T091 y su último código está en `157ea3f`. Sus modos útiles funcionan ahora en la isla.

## Modos

En el título, T o X en el mando cambia de modo. También sirven las flechas junto a su nombre. Intro o A empieza.

| Modo | Qué hace |
|---|---|
| Carrera | Seis corredores. Al llegar a meta se guarda la repetición |
| Contrarreloj | Solo, contra el fantasma de tu mejor marca con ese corredor |
| Práctica | Once lecciones cortas en la isla, una por cada acción y ruta. Sustituye al tutorial y a los retos |
| Sala LAN | Dos jugadores en la misma red y cuatro rivales. Cada uno elige un corredor distinto |
| Repeticiones | Las carreras guardadas, desde cualquiera de los seis, con pausa, saltos y tres velocidades. En los resultados, V o Y abre la última |

La sala usa el puerto UDP 24542 y solo acepta direcciones privadas. Las dos copias deben ser de la misma versión. Las marcas y las repeticiones del circuito no sirven en la isla y no se borran.

## Modelos locales

Con `private_art/` en la raíz, el juego usa modelos detallados para las criaturas (`private_art/Nilo0.glb`, una por etapa) y el paisaje (`private_art/escena`). No están en el repositorio. Sin esa carpeta, todo se dibuja con las mallas por código.

## Ajustes

Pulsa **F2** en el título o en pausa, o el stick izquierdo (L3). Cambia de pestaña con Q/E o LB/RB. Usa las flechas o la cruceta para elegir y cambiar valores. Intro o A guarda. Esc o B cancela. Supr o Y recupera los valores iniciales antes de guardar. La configuración se guarda en `user://ajustes.cfg`.

| Pestaña | Opciones |
|---|---|
| Pantalla | Ventana o pantalla completa nativa, seis resoluciones de ventana de 960 × 540 a 3840 × 2160, VSync, límite de FPS y tope de 30 FPS al perder el foco. La ventana se reduce si no cabe en el escritorio. Confirma los cambios de pantalla en 12 segundos o se restaura la anterior. |
| Gráficos | MSAA hasta 8×, sombras solares, nubes, estelas y efectos de pantalla. |
| Sonido | Mezcla general, habilidades y avisos, ambiente y movimiento, pisadas y viento. M sigue alternando el silencio durante la carrera. |
| Carrera | Distancia de cámara, ajuste del campo de visión, inclinación, zoom de impulso y consejos de ruta. Los avisos de ataque siguen activos. |

## Cambiar controles

O en el menú, o Back en el mando, abre la pantalla de controles. Se pueden cambiar las nueve acciones de carrera en teclado y mando, también a gatillos y sticks. Si la tecla ya se usa, las dos acciones se intercambian. Los avisos de la carrera muestran las teclas elegidas.

Escape, Intro, R, M, Start y Back están reservados para los menús, la pausa y el reinicio. Los cambios se guardan en `user://controles.json`. "Restaurar controles originales" recupera los de la tabla.

## Controles y pausa

Empiezas como cría. Cada control da 10 EXP, los orbes y los aceleradores dan 2 y estrenar una ruta especial da 4. También suman el combate, las piruetas bien aterrizadas, las copas, el rebufo y el miniturbo. Pulsa **E** o **Y** al llenar la barra para pasar a juvenil y repite para alcanzar la forma adulta.

Mantén el **botón derecho** y mueve el ratón para mirar a los lados, hacia arriba o hacia abajo. Al soltarlo, la cámara vuelve detrás de tu criatura. La práctica conserva sus controles de ratón.

Pulsa **F** o **X** para usar el ataque que figura en la ficha. Nilo, Brasa, Ocaso y Loto disparan. Brote, Coral, Risco y Cobre cargan de frente. Cala, Chispa, Nube y Sombra dan una patada giratoria que alcanza incluso a quien te sigue.

La brújula indica el próximo control. Sigue las flechas doradas para encontrar una ruta transitable. En las playas, busca la arena firme junto a la orilla para acelerar. En un cable, un golpe al tendido puede derribarte. Bloquea al ver la alerta o salta antes del impacto.

| Acción | Teclado | Mando estándar (Xbox) |
|---|---|---|
| Dificultad en el menú | Q/E | LB/RB |
| Seleccionar o girar | A/D o ←/→ | Stick izquierdo o cruceta horizontal |
| Cambiar controles en el menú | O | Back |
| Ajustes en el menú o en pausa | F2 | L3 |
| Empezar o repetir desde resultados | Intro | A |
| Correr / frenar | W/S o ↑/↓ | RT progresivo / LT |
| Saltar / atacar | Espacio / F | A / X |
| Evolucionar / impulso | E / Mayús | Y / RB |
| Bloquear durante un aviso | C | LB |
| Subir y bajar en vuelo | Espacio y S | A y LT |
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
godot --headless --audio-driver Dummy --export-release "Windows Desktop" build/Rafaga.exe
godot --headless --audio-driver Dummy --main-pack build/Rafaga.pck --quit-after 10
```

Comprueba que cada prueba indique OK. Las autocomprobaciones fail_* deben devolver 1. Distribuye juntos Rafaga.exe y Rafaga.pck. Consulta [la prueba automatizada en Windows y el SHA-256 de la candidata 0.1](tests/windows/README.md). Los FPS requieren una prueba gráfica.

## Colaboración

Trabaja desde main actualizado y usa una rama por tarea. Separa los cambios en `world/sim.gd` y `world/pilot.gd` (simulación e IA), `world/map.gd` (trazado), `runner.gd` (criaturas) y `world/world.gd` y `world/screen.gd` (integración y HUD).
