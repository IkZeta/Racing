# Prototipo de red (T024)

Servidor autoritativo y dos clientes por ENet, solo en `127.0.0.1`. Está aislado: el juego y su menú no lo usan y `.gdignore` lo deja fuera de la exportación.

## Ejecutar

Desde la raíz, en Bash. Tres procesos con 80 ms ± 20 ms por trayecto y 2 % de pérdida:

```sh
tests/net_local.sh /ruta/a/godot              # tiempo real, unos 90 s
tests/net_local.sh /ruta/a/godot --speed=4    # acelerado, unos 25 s
tests/net_local.sh /ruta/a/godot --latency=150 --jitter=40 --loss=5
```

`tests/net_test.gd` hace lo mismo dentro de un proceso y sin esperar al reloj. Forma parte de `tests/run.sh`.

## Cómo funciona

- `server.gd` usa `authority.gd`. Asigna los puestos 4 y 7, empieza cuando tiene la primera orden de ambos y envía el estado 10 veces por segundo. La IA lleva los demás puestos y releva a quien se desconecta.
- `client.gd` simula por delante del servidor para que sus órdenes lleguen a tiempo. Con cada estado vuelve a él y repite sus órdenes pendientes. El servidor le indica el margen con el que llegan y el cliente adelanta o espera.
- `protocol.gd` envía cada orden en 3 bytes y repite las últimas 10 en cada mensaje, para tolerar pérdidas. El servidor descarta cualquier mensaje que no tenga ese formato.
- `endpoint.gd` añade retraso, variación y pérdida al recibir. El resultado final va por canal fiable.

## Límites

- Sin conexiones públicas, cifrado, autenticación, límite de mensajes por segundo ni reconexión.
- Solo jugadores automáticos y sin gráficos. Falta conectar `main.gd`, elegir personaje, suavizar las correcciones y enviar los eventos para sonidos y avisos.
- Los clientes guardan los decimales del servidor, así que el resultado coincide siempre. La predicción entre sistemas operativos distintos no se ha medido.
- Más de dos clientes no se ha probado.
