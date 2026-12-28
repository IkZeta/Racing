extends "res://tests/harness.gd"
const Race = preload("res://race.gd")
const Ai = preload("res://ai.gd")
const Authority = preload("res://authority.gd")


func run() -> void:
	check_slots_and_ticks()
	check_orders()
	check_peers()
	check_missing_orders()
	check_restore()
	check_invalid_snapshots()


func same(a, b) -> bool:
	return var_to_bytes(a.snapshot()) == var_to_bytes(b.snapshot())


func pilot(race, slot: int) -> Dictionary:
	var me: Dictionary = race.racers[slot]
	var order: Dictionary = race._ai(slot, race.racers.map(func(r): return r.distance).max())
	order.block = not me.incoming.is_empty() and me.incoming.remaining < 0.3
	return order


func check_slots_and_ticks() -> void:
	var local = Race.new(3, Ai.HARD, 9)
	var direct = Race.new(3, Ai.HARD, 9)
	for i in 300:
		var order := pilot(local, 4)
		local.step(Race.TICK, order, {}, 4)
		direct.advance_tick({4: order})
	check(local.tick == 300, "un tick por paso")
	check(same(local, direct), "step y advance_tick coinciden en el puesto 4")
	var race = Race.new()
	race.step(Race.TICK, {}, {}, 4)
	check(race.racers[0].speed > 0.0 and race.racers[4].speed == 0.0,
		"la IA conduce el puesto 0 cuando el jugador ocupa el 4")
	race.step(0.5, {})
	check(race.tick == 31, "medio segundo son 30 ticks")


func check_orders() -> void:
	var neutral := {"steer": 0.0, "throttle": 0.0}
	for raw in [null, 3, "jump", [], {}, {"steer": NAN, "throttle": INF}, {"steer": "1", "throttle": true},
			{"jump": 1, "attack": "true"}, {"stage": 2, "distance": 2399.0}]:
		check(Race.clean_order(raw) == neutral, "orden neutra para %s" % [raw])
	check(Race.clean_order({"steer": -8, "throttle": 9.0, "block": true}) ==
		{"steer": -1.0, "throttle": 1.0, "block": true}, "ejes limitados y acción conservada")
	var race = Race.new()
	race.step(Race.TICK, {"throttle": NAN, "steer": INF}, {5: "basura"})
	check(race.restore(race.snapshot()), "una orden corrupta no contamina el estado")


func check_peers() -> void:
	var authority = Authority.new(Race.new())
	check(authority.join(1, 4) and authority.join(77, 0), "dos pares en puestos libres")
	check(not authority.join(1, 5), "un par no ocupa dos puestos")
	check(not authority.join(5, 4), "un puesto no admite dos pares")
	check(not authority.join(5, 12) and not authority.join(5, -1), "puesto fuera de la parrilla")
	check(authority.submit(5, 0, {}) == Authority.UNKNOWN_PEER, "par sin puesto")
	check(authority.submit(1, 0.0, {}) == Authority.BAD_ORDER, "tick que no es entero")
	for order in [null, [1], {"steer": NAN}, {"throttle": INF}, {"steer": "1"}, {"throttle": true},
			{"jump": 1}, {"stage": 2}, {3: true}]:
		check(authority.submit(1, 0, order) == Authority.BAD_ORDER, "rechaza la orden %s" % [order])
	check(authority.submit(1, Authority.MAX_AHEAD + 1, {}) == Authority.TOO_EARLY, "tick demasiado adelantado")
	check(authority.submit(1, Authority.MAX_AHEAD, {}) == Authority.ACCEPTED, "límite de adelanto")
	check(authority.submit(1, 0, {"throttle": 1.0}) == Authority.ACCEPTED, "orden válida")
	check(authority.submit(1, 0, {"throttle": 0.0}) == Authority.DUPLICATE, "la primera orden es definitiva")
	authority.advance()
	var racers: Array = authority.race.racers
	check(racers[4].speed > 0.0 and racers[0].speed == 0.0, "cada orden mueve solo a su par")
	check(authority.submit(1, 0, {}) == Authority.LATE, "tick ya simulado")
	authority.leave(77)
	authority.advance()
	check(racers[0].speed > 0.0, "la IA releva al par que se marcha")
	check(authority.submit(77, 2, {}) == Authority.UNKNOWN_PEER, "un par ausente no envía órdenes")

	# Las órdenes adelantadas y desordenadas se aplican en su tick.
	authority = Authority.new(Race.new(0, Ai.NORMAL, 3))
	authority.join(1, 6)
	var direct = Race.new(0, Ai.NORMAL, 3)
	var orders := range(20).map(func(i): return {"throttle": 1.0, "steer": sin(i), "jump": i == 7})
	for i in range(19, -1, -1):
		authority.submit(1, i, orders[i])
	for order in orders:
		authority.advance()
		direct.advance_tick({6: order})
	check(same(authority.race, direct), "el orden de llegada no cambia la carrera")


func check_missing_orders() -> void:
	var authority = Authority.new(Race.new())
	authority.join(1, 4)
	authority.submit(1, 0, {"throttle": 1.0, "steer": 0.5, "dash": true})
	authority.advance()
	var direct = Race.new()
	direct.advance_tick({4: {"throttle": 1.0, "steer": 0.5, "dash": true}})
	for i in Authority.HOLD_TICKS:
		authority.advance()
		direct.advance_tick({4: {"throttle": 1.0, "steer": 0.5}})
	check(same(authority.race, direct), "mantiene los ejes sin repetir la acción")
	authority.advance()
	direct.advance_tick({4: {}})
	check(same(authority.race, direct), "después suelta los controles")


# Guarda en plena defensa, restaura en otra carrera y termina ambas con las mismas órdenes.
func check_restore() -> void:
	var race = Race.new(2, Ai.HARD, 22)
	var saved := []
	var wanted := [
		func(r): return not r.incoming.is_empty(),
		func(r): return r.block_cd > 0.0 and r.stun > 0.0,
		func(r): return r.stage == 2 and r.height > 0.0 and r.boost > 0.0,
	]
	var orders := []
	while race.tick < 12000 and race.racers.any(func(r): return r.finish == 0.0):
		if saved.size() < wanted.size() and wanted[saved.size()].call(race.racers[4]):
			saved.append(var_to_bytes(race.snapshot()))
		orders.append({4: pilot(race, 4), 7: pilot(race, 7)})
		race.advance_tick(orders[-1])
	check(saved.size() == wanted.size(), "instantáneas con aviso, recarga y salto, hay %d" % saved.size())
	for bytes in saved:
		var other = Race.new(8, Ai.EASY, 1)
		check(other.restore(bytes_to_var(bytes)), "instantánea válida tras pasar por bytes")
		check(var_to_bytes(other.snapshot()) == bytes, "restaurar conserva todo el estado")
		var from: int = other.tick
		for i in range(from, orders.size()):
			other.advance_tick(orders[i])
		check(range(12).map(race.rank_of) == range(12).map(other.rank_of), "misma clasificación")
		check(same(race, other), "la carrera restaurada en el tick %d termina igual" % from)
		print("instantánea en el tick %d: %d bytes" % [from, bytes.size()])
	var copy: Dictionary = race.snapshot()
	copy.racers[0].lane = 1.25
	check(race.racers[0].lane != 1.25, "la instantánea no comparte referencias")


func check_invalid_snapshots() -> void:
	var race = Race.new(0, Ai.NORMAL, 4)
	race.step(1.0, {"throttle": 1.0})
	race.racers[1].incoming = {"source": 0, "lane": 0.0, "remaining": 0.5}
	var before := var_to_bytes(race.snapshot())
	var breaks := {
		"versión": func(s): s.version += 1,
		"clave ausente": func(s): s.erase("tick"),
		"clave sobrante": func(s): s.extra = 1,
		"tick negativo": func(s): s.tick = -1,
		"dificultad": func(s): s.difficulty = 9,
		"corredores": func(s): s.racers.pop_back(),
		"corredor de otro tipo": func(s): s.racers[3] = 7,
		"objetos": func(s): s.taken.pop_back(),
		"marca de objeto": func(s): s.taken[0] = 1 << 12,
		"decimal no finito": func(s): s.racers[2].speed = NAN,
		"tipo de campo": func(s): s.racers[2].energy = "100",
		"personaje": func(s): s.racers[2].character = 12,
		"distancia": func(s): s.racers[2].distance = Race.FINISH + 1.0,
		"recarga negativa": func(s): s.racers[2].block_cd = -1.0,
		"atacante": func(s): s.racers[1].incoming.source = 12,
		"aviso incompleto": func(s): s.racers[1].incoming.erase("lane"),
	}
	for name in breaks:
		var data: Dictionary = race.snapshot()
		breaks[name].call(data)
		check(not race.restore(data), "rechaza " + name)
	check(not race.restore(null) and not race.restore([]), "rechaza otros tipos")
	check(var_to_bytes(race.snapshot()) == before, "un rechazo no cambia la carrera")
	check(race.restore(race.snapshot()), "la instantánea sin alterar es válida")
