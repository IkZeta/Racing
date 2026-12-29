extends "res://tests/harness.gd"
# Red y repeticiones en las rutas nuevas: pilotaje, puente, raíces y conducción libre.
const Race = preload("res://race.gd")
const Nav = preload("res://navigation.gd")
const Ai = preload("res://ai.gd")
const Authority = preload("res://authority.gd")
const Server = preload("res://net/server.gd")
const Client = preload("res://net/client.gd")
const Protocol = preload("res://net/protocol.gd")
const Tape = preload("res://replay/tape.gd")
const Playback = preload("res://replay/playback.gd")
const Perspective = preload("res://replay/perspective.gd")
# Mensajes de la Pre7 publicada (bd54535), con dos corredores en pleno pilotaje.
const PRE7 := "res://tests/replay/pre7_lan4.bin"


# Recorre las rutas nuevas: salta al mar, vuela, excava y toma el puente en vueltas alternas.
static func explore(race, slot: int) -> Dictionary:
	var r: Dictionary = race.racers[slot]
	var s := fmod(r.distance, 800.0)
	var lap := floori(r.distance / 800.0)
	var kind := Race.travel_kind(r.character)
	var lane := 0.0
	if s > 62.0 and s < 180.0 and kind != "dig":
		lane = 14.0 if s < 150.0 else 7.0
	elif s > 205.0 and s < 340.0 and (lap + slot) % 2 == 0:
		lane = -17.0
	var order := {"throttle": 1.0, "steer": race.aim(r, lane), "evolve": r.energy >= 100.0,
		"jump": (lane > 6.0 and r.lane > 1.5 and r.lane < 6.0) or (fmod(s, 100.0) > 62.0 and fmod(s, 100.0) < 69.0),
		"dash": r.dash_cd == 0.0, "block": not r.incoming.is_empty() and r.block_cd == 0.0}
	if Race.travel_mode(r) in ["air", "dig"]:
		var phase: bool = race.tick % 150 < 90
		order.rise = phase if kind == "air" else not phase
		order.dive = not order.rise
	return order


# El surf de Pre8 cambia las reglas: mezclar versiones daría carreras distintas en cada equipo.
func check_pre7() -> void:
	var saved: Dictionary = bytes_to_var(FileAccess.get_file_as_bytes(PRE7))
	var start := Protocol.decode_data(saved.start)
	check(start.version == 4 and start.state.version == 5 and start.state.racers[0].piloting, "referencia de Pre7 en pleno vuelo")
	check(Protocol.VERSION > 4 and Race.SNAPSHOT_VERSION > 5 and Race.FREE_VERSION != Race.SNAPSHOT_VERSION, "versiones distintas de las de Pre7")
	var client := Client.new()
	client._room({"version": 4, "seat": 0, "seats": [], "difficulty": 1, "racing": false})
	check(client.failed and not client.refused.is_empty() and client.room.is_empty(), "una sala Pre7 se rechaza con un aviso")
	client.close()
	client = Client.new()
	var before: Dictionary = client.race.snapshot()
	client._start(start)
	check(client.failed and client.slot == -1 and client.race.snapshot() == before, "su salida no altera la carrera")
	client.close()
	var race := Race.new()
	check(not race.restore(start.state) and race.snapshot() == before, "un estado 5 no se restaura")
	var state := Protocol.decode_data(saved.state)
	Protocol.expand(state.state, race)
	check(not race.restore(state.state) and race.snapshot() == before, "ni en su forma compacta")
	# Los campos no han cambiado: lo único que separa las versiones son las reglas.
	check(start.state.racers[0].keys() == race.racers[0].keys(), "mismos campos por corredor que Pre7")


func check_orders() -> void:
	var race = Race.new(1, Ai.NORMAL, 4, true)
	var authority := Authority.new(race)
	authority.join(9, 0)
	for bad in [{"heading": 1.0}, {"best": 2000.0}, {"rise": 1}, {"dive": "sí"}, {"steer": NAN}, {"throttle": INF}]:
		check(authority.submit(9, 0, bad) == Authority.BAD_ORDER, "rechaza la orden %s" % [bad])
	var both := {"rise": true, "dive": true, "steer": 9.0, "throttle": 1.0}
	check(authority.submit(9, 0, both) == Authority.ACCEPTED, "subir y bajar a la vez se admite y se anula")
	authority.advance()
	check(race._valid_snapshot(race.snapshot()) and absf(race.racers[0].steer) <= 1.0, "y el estado sigue siendo válido")
	# Las acciones verticales no se repiten si falta la orden.
	var held := Race.new(1, Ai.NORMAL, 4)
	held.racers[0].merge({"stage": 2, "evolved": true, "distance": 300.0, "speed": 24.0}, true)
	authority = Authority.new(held)
	authority.join(9, 0)
	authority.submit(9, 0, {"dash": true, "rise": true, "throttle": 1.0})
	authority.advance()
	check(held.racers[0].piloting, "empieza a pilotar")
	for i in 60:
		authority.advance()
	check(held.racers[0].height < 3.0 and held._valid_snapshot(held.snapshot()), "sin órdenes planea, no sigue subiendo: %.1f m" % held.racers[0].height)


# Restaurar en cada momento delicado y seguir con las mismas órdenes da el mismo estado.
func check_restore(free: bool) -> void:
	var label := "libre" if free else "normal"
	var race = Race.new(1, Ai.HARD, 12, free)
	for i in 12:
		race.racers[i].merge({"stage": 1 + i % 2, "evolved": true}, true)
	var slots := [0, 1, 3, 8]
	var moments := {}
	var twins := []
	var wrong := 0
	while race.tick < 2600:
		var orders := {}
		for slot in slots:
			orders[slot] = explore(race, slot)
		race.advance_tick(orders)
		for twin in twins:
			twin[0].advance_tick(orders)
		while not twins.is_empty() and race.tick >= twins[0][1]:
			wrong += int(var_to_bytes(twins[0][0].snapshot()) != var_to_bytes(race.snapshot()))
			twins.pop_front()
		for slot in slots:
			var r: Dictionary = race.racers[slot]
			var now := {"vuelo pilotado": r.piloting and r.height > 3.0, "excavación pilotada": r.piloting and r.depth > 1.0,
				"bajo las raíces": Race.under_roots(r) and r.depth > 0.0, "mar": Race.lagoon(r), "puente": r.lane < -12.0,
				"caída al mar": r.lane > Race.SHORE and r.height > 1.0 and r.vertical < 0.0}
			if free:
				now["de lado"] = absf(r.heading) > 0.4
			for id in now:
				if now[id] and moments.get(id, 0) < 6 and race.tick >= moments.get(id + "@", 0):
					moments[id] = moments.get(id, 0) + 1
					moments[id + "@"] = race.tick + 40
					var twin = Race.new()
					check(twin.restore(bytes_to_var(var_to_bytes(race.snapshot()))), "%s: restaura en %s" % [label, id])
					twins.append([twin, race.tick + 90])
	check(wrong == 0, "%s: %d continuaciones distintas tras restaurar" % [label, wrong])
	for id in ["vuelo pilotado", "excavación pilotada", "mar", "puente", "caída al mar"]:
		check(moments.has(id), "%s: se ha probado %s" % [label, id])


# Dos clientes por las rutas nuevas, con retraso, variación y pérdida.
func check_net(free: bool) -> void:
	var label := "libre" if free else "normal"
	var port := 20000 + randi() % 12000
	var server := Server.new()
	# Brasa y Brote, ya adultos y cerca del final para no simular tres vueltas.
	var race := Race.new(9, Ai.HARD, 31, free)
	for r in race.racers:
		r.merge({"stage": 2, "evolved": true, "distance": r.distance + 1590.0, "speed": 20.0}, true)
		if free:
			r.merge(Nav.fields(r.distance), true)
	check(server.open(race, [4, 7], port) == OK, "servidor abierto")
	var clients := []
	for i in 2:
		var client := Client.new()
		client.pilot = explore
		client.open(port)
		clients.append(client)
	server.simulate(5, 2, 0.05, 100)
	clients[0].simulate(5, 2, 0.05, 101)
	clients[1].simulate(5, 2, 0.05, 102)
	var seen := {}
	var last := {}
	var end := Time.get_ticks_msec() + 30000
	while clients.any(func(c): return c.result.is_empty() and not c.failed) and Time.get_ticks_msec() < end:
		for node in [server] + clients:
			node.tick()
		if not server.running:
			OS.delay_msec(1)
		for slot in [4, 7]:
			var r: Dictionary = race.racers[slot]
			seen["piloting"] = seen.get("piloting", 0) + int(r.piloting)
			seen["puente"] = seen.get("puente", 0) + int(r.lane < -12.0)
			seen["mar"] = seen.get("mar", 0) + int(r.lane > Race.SHORE)
	for client in clients:
		check(not client.failed and client.race.free == free, "%s: el cliente adopta el modo" % label)
		check(client.result == server.result and server.result.size() == 12, "%s: misma clasificación" % label)
		var errors: Array = client.errors.duplicate()
		errors.sort()
		check(not errors.is_empty() and errors[errors.size() / 2] < 0.05, "%s: la predicción acierta casi siempre" % label)
		if not errors.is_empty():
			print("%s, puesto %d: %d estados, error mediano %.3f m, p95 %.3f m, máximo %.2f m" % [label, client.slot, client.states,
				errors[errors.size() / 2], errors[int(errors.size() * 0.95)], errors[-1]])
	check(server.rejected == 0, "%s: sin mensajes rechazados" % label)
	check(seen.piloting > 60 and seen.puente > 30 and seen.mar > 30, "%s: usa las rutas nuevas %s" % [label, seen])
	print("%s: estado mayor %d bytes" % [label, server.largest_state])
	check(server.largest_state <= 1392, "%s: cada estado cabe en un paquete, %d bytes" % [label, server.largest_state])
	for node in clients + [server]:
		node.close()


# Grabar, guardar en bytes y repetir una carrera que recorre las rutas nuevas.
func check_replay(free: bool) -> void:
	var label := "libre" if free else "normal"
	var race = Race.new(1, Ai.NORMAL, 21, free)
	for r in race.racers:
		r.merge({"stage": 2, "evolved": true}, true)
	var tape = Tape.begin(race)
	var states := {}
	while tape.ticks < 2000:
		var orders := {0: explore(race, 0), 3: explore(race, 3)}
		race.advance_tick(orders)
		tape.add(race, orders)
		if tape.ticks % 250 == 0:
			states[tape.ticks] = race.snapshot()
	var copy = Tape.from_bytes(tape.to_bytes())
	check(copy != null, "%s: la grabación se lee" % label)
	if copy == null:
		return
	var playback = Playback.new(copy)
	# Basta con el tramo grabado: la llegada de la IA ya se prueba en player_test.
	for tick in tape.ticks:
		playback._step()
		if tick % Playback.KEY_EVERY == Playback.KEY_EVERY - 1:
			playback._keys.append(playback.race.snapshot())
		var expected: PackedByteArray = copy.check_at(tick + 1)
		if not expected.is_empty():
			check(expected == Tape.digest(playback.race), "%s: huella igual en el tick %d" % [label, tick + 1])
	playback.total = tape.ticks
	for tick in [1750, 250, 1000, 2000, 500]:
		playback.seek(tick)
		check(var_to_bytes(playback.race.snapshot()) == var_to_bytes(states[tick]), "%s: salto exacto al tick %d" % [label, tick])
	# La vista desde otro puesto conserva el modo y el rumbo, y los mezcla a cámara lenta.
	var view = Perspective.new()
	view.hero = 3
	playback.seek(700)
	view.remember(playback.race)
	playback.advance()
	view.copy(playback.race, 0.5)
	check(view.free == free and view.racers[0].character == playback.race.racers[3].character, "%s: vista desde el puesto 3" % label)
	if free:
		playback.race.racers[3].heading = -PI + 0.1
		view._before[3][3] = PI - 0.1
		view.copy(playback.race, 0.5)
		check(absf(absf(view.racers[0].heading) - PI) < 0.01, "el rumbo se mezcla por el lado corto: %.2f" % view.racers[0].heading)
		view.copy(Race.new())
		check(not view.free and not view.racers[0].has("heading"), "al abrir una carrera normal se olvida el rumbo")


func run() -> void:
	check_pre7()
	check_orders()
	for free in [false, true]:
		check_net(free)
		check_restore(free)
		check_replay(free)
