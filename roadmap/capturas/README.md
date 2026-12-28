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
