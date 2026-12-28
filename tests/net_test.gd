extends "res://tests/harness.gd"
# Servidor y dos clientes por ENet en 127.0.0.1, dentro de un proceso y sin esperar al reloj.
const Race = preload("res://race.gd")
const Ai = preload("res://ai.gd")
const Server = preload("res://net/server.gd")
const Client = preload("res://net/client.gd")
const Protocol = preload("res://net/protocol.gd")
const Pilot = preload("res://net/pilot.gd")
var port := 0


func run() -> void:
	check_protocol()
	check_race(5, 2, 0.05)
	check_departure()


func start(trip: int, variation: int, lost: float) -> Array:
	port = 20000 + randi() % 12000
	var server := Server.new()
	check(server.open(Race.new(0, Ai.HARD, 31), [4, 7], port) == OK, "servidor abierto")
	var nodes := [server]
	for i in 2:
		var client := Client.new()
		client.pilot = Pilot.drive
		check(client.open(port) == OK, "cliente %d abierto" % i)
		nodes.append(client)
	for i in 3:
		nodes[i].simulate(trip, variation, lost, 100 + i)
	return nodes


func pump(nodes: Array, done: Callable, milliseconds := 35000) -> bool:
	var end := Time.get_ticks_msec() + milliseconds
	while not done.call():
		if Time.get_ticks_msec() > end:
			return false
		for node in nodes:
			node.tick()
		# Sin carrera en marcha no hay trabajo que dé tiempo a ENet a conectar.
		if not nodes[0].running:
			OS.delay_msec(1)
	return true


func close(nodes: Array) -> void:
	for node in nodes:
		node.close()


func check_protocol() -> void:
	var order := {"steer": -0.5, "throttle": 1.0, "jump": true, "dash": false, "attack": false, "evolve": false, "block": true}
	var bytes := Protocol.encode_orders(70000, [Protocol.encode_order({}), Protocol.encode_order(order)])
	var read := Protocol.decode_orders(bytes)
	check(read.keys() == [70000, 70001] and bytes.size() == 12, "ticks consecutivos en 3 bytes por orden")
	check(absf(read[70001].steer + 0.5) < 0.005 and read[70001].throttle == 1.0
		and read[70001].jump and read[70001].block and not read[70001].dash, "orden recuperada")
	check(Race.valid_order(read[70000]) and Race.valid_order(read[70001]), "la autoridad admite lo descodificado")
	var many := Protocol.encode_orders(0, range(11).map(func(_i): return PackedByteArray([0, 0, 0])))
	var action := bytes.duplicate()
	action[-1] = 255
	for bad in [PackedByteArray(), PackedByteArray([4]), bytes.slice(0, -1), bytes + PackedByteArray([0]), many, action]:
		check(Protocol.decode_orders(bad).is_empty(), "rechaza un mensaje de %d bytes" % bad.size())
	var race := Race.new(3, Ai.HARD, 5)
	race.step(4.0, {"throttle": 1.0})
	var state := Protocol.decode_data(Protocol.encode_data(Protocol.STATE, Protocol.compact(race.snapshot())))
	Protocol.expand(state, Race.new())
	check(var_to_bytes(state) == var_to_bytes(race.snapshot()), "estado recuperado sin pérdidas")


# Tres vueltas completas con retraso, variación y pérdida en los dos sentidos.
func check_race(trip: int, variation: int, lost: float) -> void:
	var nodes := start(trip, variation, lost)
	var server = nodes[0]
	var clients := nodes.slice(1)
	var blocks := {4: 0, 7: 0}
	var counted := [0]
	check(pump(nodes, func():
		if server.authority.race.tick != counted[0]:
			counted[0] = server.authority.race.tick
			for event in server.authority.race.events:
				if event.kind == "block" and blocks.has(event.target):
					blocks[event.target] += 1
		return clients.all(func(c): return not c.result.is_empty() or c.failed)), "la carrera termina")
	var race = server.authority.race
	check(server.result.size() == 12 and server.result.all(func(r): return r.time > 0.0), "llegan los doce")
	check(server.result.map(func(r): return r.rank) == range(1, 13), "clasificación sin repetidos")
	for client in clients:
		var label := "puesto %d: " % client.slot
		check(client.slot in [4, 7], label + "asignado por el servidor")
		check(client.laps == 3, label + "tres vueltas")
		check(client.result == server.result, label + "misma clasificación que el servidor")
		check(client.classification(client.race) == server.result, label + "su estado final da la misma clasificación")
		check(blocks.get(client.slot, 0) > 0, label + "bloquea a tiempo a pesar del retraso")
	check(clients[0].slot != clients[1].slot, "puestos distintos")
	print("ticks %d, %.1f s de carrera, estado mayor %d bytes" % [race.tick, race.elapsed, server.largest_state])
	for id in server.stats:
		var stat: Dictionary = server.stats[id]
		check(stat.missed < race.tick * 0.02, "puesto %d: %d órdenes fuera de plazo" % [stat.slot, stat.missed])
		print("puesto %d: %d ticks sin orden, %d bloqueos" % [stat.slot, stat.missed, blocks[stat.slot]])
	for client in clients:
		var errors: Array = client.errors.duplicate()
		errors.sort()
		var middle: float = errors[errors.size() / 2]
		var high: float = errors[int(errors.size() * 0.95)]
		print("puesto %d: %d estados, %d perdidos, error de predicción mediana %.3f m, p95 %.3f m, máximo %.2f m" %
			[client.slot, client.states, client.dropped, middle, high, errors[-1]])
		check(middle < 0.05, "la predicción propia acierta casi siempre")
		check(client.dropped > 0, "la pérdida simulada ha actuado")
	check(server.largest_state <= 1392, "cada estado cabe en un paquete, %d bytes" % server.largest_state)
	check(server.rejected == 0, "sin mensajes rechazados")
	close(nodes)


# Un cliente envía basura y se marcha. La IA lo releva y el otro sigue recibiendo estados.
func check_departure() -> void:
	var nodes := start(2, 0, 0.0)
	var server = nodes[0]
	var leaver = nodes[1]
	var stayer = nodes[2]
	check(pump(nodes, func(): return server.running and server.authority.race.tick > 120), "carrera en marcha")
	var other := Client.new()
	other.pilot = Pilot.drive
	check(other.open(port) == OK, "tercer cliente creado")
	leaver._send(1, PackedByteArray([99, 1, 2, 3]))
	check(pump([server, leaver, stayer, other], func(): return server.rejected > 0), "el mensaje no válido se descarta")
	leaver.close()
	check(pump([server, stayer, other], func(): return server.authority.peers.size() == 1), "se detecta la marcha")
	var racer: Dictionary = server.authority.race.racers[leaver.slot]
	var before: float = racer.distance
	var states: int = stayer.states
	var until: int = server.authority.race.tick + 120
	check(pump([server, stayer, other], func(): return server.authority.race.tick >= until), "la carrera continúa")
	check(server.authority.race.racers[leaver.slot].distance > before + 20.0, "la IA conduce su puesto")
	check(stayer.states > states, "el otro cliente sigue recibiendo estados")
	check(other.slot == -1, "un tercer cliente no entra con la carrera empezada")
	other.close()
	close([server, stayer])
