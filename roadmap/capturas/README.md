# Validación visual · Copa del Alba

Capturas de Godot 4.7.2 a 1280 × 720 con renderizado por software en Linux. Revisa el encuadre y los controles en estas imágenes. Para medir rendimiento en Windows se necesitan T012 y T014.

| Prueba | Escena | Qué comprobar |
|---|---|---|
| T013 | [Adelantamiento](adelantamiento.png) | El rival en el carril contiguo sigue visible. |
| T013 | [Entrada](entrada.png) | Se ven las rocas y la curva a través del arco. |
| T013 | [Salto de Cala](salto.png) | El rival en el suelo no desaparece aunque comparta el carril con la jugadora. |
| T013 | [Cruce](cruce.png) y [cueva](cueva.png) | Los modelos en la misma trayectoria no tapan al jugador al superar al rival. |
| T017 | [Volcán](volcan.png) | El indicador superior marca al rival y el panel inferior indica su nombre, la distancia y el alcance. |
| T027 | [Dificultad](dificultad.png) | El menú resalta Difícil después de pulsar RB desde Normal con un mando simulado. |
| T028 | [Mando](mando.png) y [teclado](teclado.png) | Los textos de controles cambian con el dispositivo usado. Prueba con eventos sintéticos. |

Las seis posiciones de carrera se reproducen con [camera_test.gd](../../tests/camera_test.gd) siguiendo [las instrucciones](../../tests/README.md). La prueba de mando físico sigue pendiente.

## 0.2 · Primera versión de prueba

Abre [comparar.html](02/comparar.html) en tu copia local para superponer la 0.1 RC1 y la 0.2. Las capturas usan la misma posición y seis corredores visibles. [Costa](02/costa.png), [cerezos](02/cerezos.png), [cristales](02/cristales.png), [volcanes](02/lava.png), [aviso](02/amenaza.png) y [bloqueo](02/bloqueo.png).

Con pantalla disponible, ejecuta `godot --resolution 1280x720 --audio-driver Dummy --script tests/sectors_test.gd -- --captures` desde la raíz. Los PNG se guardan en build/. Las referencias de la 0.1 se tomaron con el mismo encuadre antes de añadir la comprobación de bloqueo.
