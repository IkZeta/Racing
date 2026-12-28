# Ráfaga — Copa del Alba

[Roadmap compartido y reparto de tareas](roadmap/README.md) · Abre `roadmap/index.html` en el navegador para ver el tablero interactivo.

Abre project.godot con Godot 4.7.2 y pulsa F5. La escena genera el circuito y las criaturas con GDScript. La versión editable recuperada está en ab945d4. Conserva intacto recovery/Rafaga.pck.

[Galería de las 36 formas](roadmap/arte/etapas/index.html) · Las pisadas cambian entre asfalto, pétalos, roca con eco y ceniza.

## Primera prueba de la 0.2

[Escenarios y defensa en imágenes](roadmap/capturas/README.md). La costa, los cerezos, los cristales y la lava conservan la misma trazada. Al recibir un aviso, aparta al corredor al menos 1,8 m del punto de mira durante los 0,7 s anteriores al impacto o pulsa el bloqueo. Un bloqueo acertado tarda cinco segundos en recargarse. Las rocas se siguen saltando.

## Contrarreloj

En el menú, pulsa T o X en el mando para correr sin rivales contra el fantasma de tu mejor carrera con ese personaje. El recuadro superior muestra la diferencia en segundos en el mismo punto de la pista. En los resultados se comparan las tres vueltas. Cada personaje guarda su récord en la carpeta de datos del usuario, en `contrarreloj/`. Si cambian las reglas de la carrera, los récords anteriores dejan de ser válidos y se descartan.

## Controles y pausa

En el menú, pulsa V o Y en el mando o elige una etapa con el ratón. Todas las carreras empiezan como cría. Con la energía al 100 %, pulsa E o Y para pasar a juvenil y repite para llegar a adulta.

| Acción | Teclado | Mando estándar (Xbox) |
|---|---|---|
| Dificultad en el menú | Q/E o clic en el nivel | LB/RB |
| Seleccionar o girar | A/D o ←/→ | Stick izquierdo o cruceta horizontal |
| Contrarreloj en el menú | T | X |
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
