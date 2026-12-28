extends "res://tests/harness.gd"

const Race = preload("res://race.gd")


func run() -> void:
	for character in 12:
		for stage in 3:
			var race = Race.new(character)
			var r: Dictionary = race.racers[0]
			r.stage = stage
			r.speed = 22.0
			race.step(Race.TICK, {"dash": true})
			var mode := Race.travel_kind(character)
			check(Race.travel_mode(r) == (mode if stage else ""), "impulso por etapa %d/%d" % [character, stage])
			if stage == 0:
				continue
			var copy = Race.new()
			check(copy.restore(race.snapshot()), "restaurar en pleno impulso")
			for tick in 56:
				race.advance_tick({0: {}})
				copy.advance_tick({0: {}})
			check(var_to_bytes(race.snapshot()) == var_to_bytes(copy.snapshot()), "reanudación determinista")
			check(Race.travel_mode(r) == (mode if stage == 2 else ""), "la adulta viaja más tiempo")
			race.step(1.0, {})
			check(Race.travel_mode(r) == "" and r.height == 0.0, "termina y aterriza")
	check_obstacles()
	check_surf()
	check_wire()
	check_ai()


func check_obstacles() -> void:
	for character in [0, 4, 2]:
		var race = Race.new(character)
		var r: Dictionary = race.racers[0]
		r.stage = 2
		r.speed = 25.0
		r.distance = 65.0
		race.step(0.25, {"dash": true, "throttle": 1.0})
		check(r.distance > 71.0, "cruza la roca")
		check((r.stun == 0.0) == (character != 2), "solo vuelo y túnel salvan la roca")
		check((r.height > 0.8) == (character == 0), "vuelo real")
	var sim = Race.new(4)
	var digger: Dictionary = sim.racers[0]
	digger.stage = 1
	digger.incoming = {"source": 1, "lane": 0.0, "remaining": 0.01}
	sim.step(Race.TICK, {"dash": true})
	check(digger.stun == 0.0 and digger.incoming.is_empty(), "evita el disparo bajo tierra")
	sim.step(Race.TICK, {"jump": true})
	check(digger.height > 0.0 and Race.travel_mode(digger) == "", "salta fuera del túnel")


func check_surf() -> void:
	var sim = Race.new(2)
	var r: Dictionary = sim.racers[0]
	r.stage = 1
	r.distance = 21.8
	r.lane = 3.4
	r.speed = 20.0
	sim.step(0.2, {"dash": true, "steer": -1.0})
	check(r.energy > 15.0, "la corriente recoge el orbe del carril vecino")
	check(r.lane < 1.5, "la corriente mejora el giro")


func check_ai() -> void:
	var race = Race.new(0, Race.Ai.HARD)
	for r in race.racers:
		r.stage = 2
		r.speed = 21.0
	var seen := {}
	# Los voladores esperan a pasar el primer turbo para no saltárselo.
	for tick in 360:
		race.advance_tick({})
		for r in race.racers:
			seen[Race.travel_mode(r)] = true
	check(seen.has_all(["air", "water", "dig"]), "la IA usa las tres modalidades")


func check_wire() -> void:
	for character in [5, 11]:
		for stage in [1, 2]:
			var sim = Race.new(character)
			var r: Dictionary = sim.racers[0]
			r.stage = stage
			r.distance = 64.0 if character == 5 else Race.LENGTH + 664.0
			r.lane = -3.4
			r.speed = 28.0
			sim.step(Race.TICK, {"dash": true, "throttle": 1.0})
			check(Race.travel_mode(r) == "wire", "se engancha al cable en su vuelta")
			sim.advance_tick({0: {"throttle": 1.0}})
			check(r.height > 0.0 and r.height < 0.2, "sube sin teletransporte")
			sim.step(0.30, {"throttle": 1.0, "steer": 1.0})
			check(r.stun == 0.0 and r.lane == 0.0 and r.height == Race.WIRE_HEIGHT, "pasa centrado sobre roca")
			var copy = Race.new()
			check(copy.restore(sim.snapshot()), "restaura en pleno cable")
			for tick in 60:
				sim.advance_tick({0: {"throttle": 1.0}})
				copy.advance_tick({0: {"throttle": 1.0}})
			check(var_to_bytes(sim.snapshot()) == var_to_bytes(copy.snapshot()), "el cable es determinista")
			check(r.wire.is_empty() and r.height == 0.0 and r.lane == -3.4, "regresa al carril original")
	for origin in [29.9, 150.0, 745.0]:
		var sim = Race.new(5)
		var r: Dictionary = sim.racers[0]
		r.stage = 2
		r.distance = origin
		r.speed = 25.0
		sim.step(0.2, {"dash": true, "throttle": 1.0})
		check(Race.travel_mode(r) == "dig", "no enganchar tarde ni sin suficiente cable")
