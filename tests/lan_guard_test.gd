extends "res://tests/lan_tools.gd"
# Sala LAN ante datos rotos: mensajes imposibles, atrasados y carreras sin terminar.
const Species = preload("res://species.gd")


func packet(kind: int, data: Dictionary) -> Dictionary:
	return Protocol.decode_data(Protocol.encode_data(kind, data))


func check_client() -> void:
	var race := Sim.new(0, 1, 5)
	var client := Client.new()
	client.pilot = func(_race, _slot): return {}
	client._start(packet(Protocol.START, {"version": Protocol.VERSION, "heat": 2, "slot": 1, "state": race.snapshot()}))
	check(client.slot == 1 and not client.failed, "salida válida")
	for i in 12:
		race.step({})
	var good := {"heat": 2, "held": {1: {"steer": 0.0, "throttle": 1.0}}, "margin": 3}
	var state := func() -> Dictionary: return Protocol.compact(race.snapshot())
	var send := func(change: Dictionary) -> int:
		var before: int = client.states
		client._state(packet(Protocol.STATE, good.merged({"state": state.call()}).merged(change, true)))
		return client.states - before
	check(send.call({"heat": 1}) == 0, "estado de la carrera anterior")
	check(send.call({"margin": -999999999}) == 0, "margen imposible")
	check(send.call({"margin": "3"}) == 0, "margen con otro tipo")
	check(send.call({"held": [1]}) == 0, "órdenes con otro tipo")
	check(send.call({"held": {1: {"steer": 9.0, "throttle": 1.0}}}) == 0, "orden mantenida imposible")
	check(send.call({"state": {"racers": [], "minds": []}}) == 0, "estado vacío")
	check(send.call({}) == 1, "y el estado bueno sigue entrando")
	client._pending = 1 << 40
	var start := Time.get_ticks_msec()
	client.tick()
	check(Time.get_ticks_msec() - start < 1500, "el adelanto tiene tope")
	client._result({"result": "nada", "state": race.snapshot()})
	check(client.failed, "clasificación rota")
	client.close()

	var twins: Dictionary = race.snapshot()
	twins.racers[3].character = twins.racers[0].character
	check(not race.restore(twins), "dos corredores iguales")

	for bad in [{}, {"seats": []}, {"seat": 5, "seats": [null, null], "difficulty": 1, "racing": false},
			{"seat": 0, "seats": [null, null], "difficulty": 1, "racing": false},
			{"seat": 0, "seats": [{"character": 99, "ready": true}, null], "difficulty": 1, "racing": false}]:
		var guest := Client.new()
		guest._room(bad.merged({"version": Protocol.VERSION}))
		check(guest.failed and guest.room.is_empty(), "sala rota: %s" % bad)
		guest.close()
	var event := {"kind": "jump", "source": 1, "target": 1, "note": ""}
	check(Protocol.valid_events([{}, 4, event, event.merged({"source": 40}, true)]) == [event], "solo avisos completos")
	check(Protocol.valid_events("nada").is_empty(), "avisos con otro tipo")


func check_server() -> void:
	ready_up()
	for game in [a, b]:
		game.client.pilot = Pilot.drive
	check(until([a, b], func(): return a.server.running and a.server.authority.race.tick > 30), "carrera en marcha")
	var id: int = a.server.stats.keys()[0]
	var tick: int = a.server.authority.race.tick + 20
	var newest: int = a.server.stats[id].newest
	var rejected: int = a.server.rejected
	a.server._orders(id, Protocol.encode_orders(a.server.heat - 1, tick, [Species.encode_order({"throttle": 1.0})]))
	check(a.server.stats[id].newest == newest and a.server.rejected == rejected, "orden de la carrera anterior ignorada")
	# Nadie llega a meta: el servidor cierra la carrera por tiempo.
	a.server.authority.race.tick = a.server.MAX_TICKS - 1
	check(until([a, b], func(): return a.phase == "results" and b.phase == "results"), "los dos salen a la clasificación")
	for game in [a, b]:
		check(not game.client.result.is_empty() and game.race.racers[0].finish == 0.0, "clasificación sin haber llegado")
		tap(game, KEY_ENTER)
		check(game.phase == "title" and game.screen == game.ROOM, "y vuelven a la sala")


func run() -> void:
	check_client()
	await open_both()
	meet()
	check_server()
	await close_both()
