# Red local

## Sala LAN para dos (T046)

Dos jugadores en la misma red corren contra diez rivales de la IA. L o R3 abre la sala desde el título. Esc o B vuelve al inicio. También se puede abrir la escena directamente.

```sh
godot --path . res://net/lobby.tscn             # partida en red local
godot --path . res://net/lobby.tscn -- --local  # solo este equipo, para probar con dos ventanas
```

1. Un jugador elige dificultad (Q / E) y pulsa Intro para crear la sala. La pantalla muestra su dirección, por ejemplo `192.168.1.20`.
2. El otro pulsa U, escribe esa dirección y pulsa Intro.
3. Cada uno elige corredor con A / D y pulsa Intro. Cuando los dos están listos empieza la cuenta atrás.
4. Tras la clasificación, Intro vuelve a la sala para otra carrera.

En carrera se usan las teclas asignadas en el juego. Esc pregunta antes de salir y no detiene la carrera. Con mando: A, B, X para unirse, LB / RB y Start. Escribir la dirección necesita teclado.

### Desconexiones

| Qué pasa | Resultado |
|---|---|
| El invitado se va o pierde la conexión | La IA sigue en su puesto y el anfitrión recibe un aviso |
| El invitado vuelve a entrar durante la carrera | Recupera su puesto donde esté |
| El anfitrión se va | El invitado vuelve al menú con un aviso |
| Nadie responde | Aviso a los 6 s |
| Entra un tercero | Se le explica que la sala está llena |

Un cierre normal se nota al momento. Un corte de red, entre 3 y 8 s después.

### Red y cortafuegos

- La sala escucha en el puerto UDP 24542 mientras está abierta. No abre puertos en el router ni cambia el cortafuegos, y no usa ningún servidor externo.
- La primera vez que se crea una sala, Windows puede preguntar si permite la conexión. Es decisión del usuario: hace falta permitir redes privadas para que entre otro equipo. Con `--local` no pregunta.
- Solo se aceptan y se buscan direcciones de redes privadas. Las públicas se rechazan.

### Cómo funciona

- `room.gd` amplía `server.gd` con la sala, los relevos y los avisos. El anfitrión ejecuta el servidor y un cliente propio, así que los dos jugadores siguen el mismo camino.
- `client.gd` predice la carrera y suaviza las correcciones del servidor.
- `endpoint.gd` desactiva el descarte propio de ENet: cuando la respuesta se volvía más lenta, tiraba órdenes aunque la red funcionara.
- `lobby.gd` hereda de `main.gd` y usa `replay/perspective.gd` para que cada jugador se vea como el puesto 0. `lobby_screen.gd` dibuja los paneles.
- Los dos corren desde los puestos 4 y 5, en la misma fila. Los rivales son los personajes que no se han elegido.

### Límites

- **Sin probar entre dos equipos reales.** Las pruebas usan dos partidas en un mismo equipo, por `127.0.0.1`.
- Los dos equipos deben tener la misma versión. Si cambia el protocolo se avisa, pero un cambio de reglas no siempre se detecta. La predicción entre Windows y Linux no está medida.
- Sin cifrado ni contraseña: puede entrar cualquiera de la misma red mientras haya un hueco. Úsala solo en redes de confianza.
- Sin búsqueda automática de salas ni salida con turbo.
- Si el equipo anfitrión se queda parado, por ejemplo al arrastrar su ventana en Windows, los dos esperan.

### Versiones y conducción libre (T066)

- La sala corre siempre en conducción normal, con LAN 4 y estado 5. Los mensajes son idénticos a los de Pre7: `tests/net_free_test.gd` lee dos capturados de esa versión en pleno vuelo y excavación. Eso solo garantiza el formato: las reglas y la IA deben ser las mismas en los dos equipos.
- El servidor y el cliente también admiten una carrera libre (`Race.new(…, true)`), sin cambiar el protocolo: el cliente adopta el modo del estado que recibe. Una Pre7 rechazaría ese estado. Para ofrecerlo en la sala hay que subir `Protocol.VERSION`, y que así se avise de la diferencia.
- El estado mayor medido ocupa 1112 bytes en normal y 1299 en libre, de los 1392 que caben sin partir. Quedan 93: antes de añadir más campos a la carrera libre habría que recortar.

`tests/lan_test.gd` y `tests/lan_leave_test.gd` recorren todo lo anterior con dos partidas en un proceso. Con pantalla, `-- --captures` guarda imágenes en `build/`.

## Prototipo automático (T024)

Servidor autoritativo y dos clientes automáticos por ENet, solo en `127.0.0.1`. Desde la raíz, en Bash. Tres procesos con 80 ms ± 20 ms por trayecto y 2 % de pérdida:

```sh
tests/net_local.sh /ruta/a/godot              # tiempo real, unos 90 s
tests/net_local.sh /ruta/a/godot --speed=4    # acelerado, unos 25 s
tests/net_local.sh /ruta/a/godot --latency=150 --jitter=40 --loss=5
```

`tests/net_test.gd` hace lo mismo dentro de un proceso y sin esperar al reloj. Forma parte de `tests/run.sh`.

- `server.gd` usa `authority.gd`. Asigna los puestos, empieza cuando tiene la primera orden de todos y envía el estado 10 veces por segundo. La IA lleva los demás puestos y releva a quien se desconecta.
- `client.gd` simula por delante del servidor para que sus órdenes lleguen a tiempo. Con cada estado vuelve a él y repite sus órdenes pendientes. El servidor le indica el margen con el que llegan y el cliente adelanta o espera.
- `protocol.gd` envía cada orden en 3 bytes y repite las últimas 10 en cada mensaje, para tolerar pérdidas. El servidor descarta cualquier mensaje que no tenga ese formato.
- `endpoint.gd` añade retraso, variación y pérdida al recibir. El resultado final va por canal fiable.
- Los clientes guardan los decimales del servidor, así que el resultado coincide siempre.
