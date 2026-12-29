extends "res://tests/harness.gd"
# Carrera con navegación libre: rutas, sentido contrario, meta, mar, bosque y restauración.
const Race = preload("res://race.gd")
const Nav = preload("res://navigation.gd")
const Ai = preload("res://ai.gd")
const GO := {"throttle": 1.0}
const PRE7 := ["character", "stage", "distance", "lane", "speed", "height", "vertical", "steer", "energy", "evolved",
	"boost", "stun", "attack_cd", "dash_cd", "guard", "finish", "block_cd", "incoming", "travel_left", "wire", "piloting", "depth"]


# Un corredor solo. Los que ya han terminado no se mueven ni atacan.
func solo(character: int, values := {}) -> RefCounted:
	var race = Race.new(character, Ai.NORMAL, 1, true)
	for i in range(1, 12):
		race.racers[i].finish = 0.001
	var me: Dictionary = race.racers[0]
	me.merge(values, true)
	me.merge(Nav.fields(me.distance), true)
	me.merge(values, true)
	return race


func drive(race, lane: float, more := {}) -> void:
	var me: Dictionary = race.racers[0]
	race.advance_tick({0: {"throttle": 1.0, "steer": race.aim(me, lane)}.merged(more, true)})


# Una vuelta por cada ruta: mismas puertas y sin quedarse atrás.
func check_routes() -> void:
	var times := {}
	for route in ["carretera", "mar", "puente"]:
		var race = solo(2, {"stage": 2, "evolved": true, "speed": 25.0})
		var me: Dictionary = race.racers[0]
		var gates := []
		var seen := 0
		while me.distance < 800.0 and race.tick < 4000:
			var s: float = me.distance
			var lane := 0.0
			var jump: bool = fmod(s, 100.0) > 62.0 and fmod(s, 100.0) < 70.0
			if route == "mar" and s > 62.0 and s < 185.0:
				lane = 13.0 if s < 150.0 else 7.5
				jump = me.lane > 1.5 and me.lane < 6.0 and s < 110.0
			elif route == "puente" and s > 200.0 and s < 345.0:
				lane = -17.0
			drive(race, lane, {"jump": jump})
			if me.gate > (gates[-1] if gates else 0):
				gates.append(me.gate)
			seen += int(Race.lagoon(me) if route == "mar" else (me.lane < -12.0 if route == "puente" else absf(me.lane) < 5.3))
		times[route] = race.elapsed
		check(gates == range(1, 9), "%s: cruza las ocho puertas: %s" % [route, gates])
		check(seen > 120, "%s: usa su ruta %.1f s" % [route, seen / 60.0])
	check(times.values().max() - times.values().min() < 4.0, "las rutas son comparables: %s" % [times])


func check_direction() -> void:
	var race = solo(0, {"distance": 330.0, "speed": 20.0, "heading": PI})
	for i in 60:
		race.advance_tick({0: GO})
	check(race.racers[0].distance < 315.0, "puede volver atrás")
	race = solo(0, {"distance": 330.0})
	for i in 60:
		race.advance_tick({0: {"throttle": 0.0, "steer": 1.0}})
	check(race.racers[0].distance == 330.0 and absf(race.racers[0].heading) > 1.0, "sin acelerar solo gira")
	# En una carrera normal nada de esto existe.
	race = Race.new(0, Ai.NORMAL, 1)
	for i in 300:
		race.advance_tick({0: {"throttle": 1.0, "steer": 1.0}})
	check(race.racers.all(func(r): return not r.has("heading") and not r.has("gate")), "la carrera normal no usa el rumbo")


# Ir y volver por la meta no repone turbos ni suma vueltas.
func check_line() -> void:
	var race = solo(0, {"distance": 790.0, "speed": 20.0})
	var me: Dictionary = race.racers[0]
	for item in race.items:
		item.taken = 1
	while me.distance < 805.0:
		drive(race, 0.0)
	check(race.items.all(func(item): return item.taken == 0), "una vuelta nueva repone los objetos")
	for item in race.items:
		item.taken = 1
	for turn in 4:
		me.heading = PI if turn % 2 == 0 else 0.0
		me.speed = 20.0
		var goal := 795.0 if turn % 2 == 0 else 805.0
		while (me.distance > goal) == (turn % 2 == 0) and race.tick < 3000:
			race.advance_tick({0: GO})
	check(race.items.all(func(item): return item.taken == 1), "repetir la meta no los repone")
	check(me.gate == 8, "ni suma puertas: %d" % me.gate)
	# Detrás de la salida no hay metros negativos.
	race = solo(0, {"speed": 20.0, "heading": PI})
	for i in 120:
		race.advance_tick({0: GO})
	check(race.racers[0].distance == 0.0 and race._valid_snapshot(race.snapshot()), "la salida cierra el paso hacia atrás")


# El acantilado sigue cerrando el paso en cualquier dirección.
func check_cliffs() -> void:
	for heading in [0.0, 0.7, 1.5, 2.4, PI, -2.4, -1.5, -0.7]:
		for lane in [7.0, 14.0]:
			var race = solo(2, {"distance": 115.0, "lane": lane, "heading": heading, "speed": 22.0, "stage": 2})
			var me: Dictionary = race.racers[0]
			var worst := 0.0
			for i in 400:
				var before: float = Race.floor_offset(me.distance, me.lane) + me.height
				race.advance_tick({0: GO})
				if race.events.any(func(e): return e.kind == "rescue"):
					break
				worst = maxf(worst, absf(Race.floor_offset(me.distance, me.lane) + me.height - before))
				if not race._valid_snapshot(race.snapshot()):
					check(false, "estado no válido con rumbo %.1f" % heading)
					break
			check(worst < 0.4, "con rumbo %.1f desde %.0f no atraviesa el acantilado: %.2f m" % [heading, lane, worst])
	# Desde la carretera, sin saltar, no se cae al mar.
	var race = solo(0, {"distance": 100.0, "heading": 0.8, "speed": 22.0})
	for i in 60:
		race.advance_tick({0: GO})
		check(race.racers[0].lane <= Race.SHORE, "sin saltar no baja al mar")


func check_rescue() -> void:
	var race = solo(1, {"distance": 450.0, "heading": PI, "speed": 15.0, "stage": 2, "height": 3.0})
	var me: Dictionary = race.racers[0]
	var rescued := false
	for i in 600:
		race.advance_tick({0: GO})
		for event in race.events:
			rescued = rescued or event.kind == "rescue"
		if rescued:
			break
	check(rescued and me.distance == 400.0 and me.lane == 0.0 and me.heading == 0.0 and me.height == 0.0, "quien se pierde vuelve a la última puerta")
	check(race._valid_snapshot(race.snapshot()), "y su estado es válido")
	for i in 120:
		race.advance_tick({0: GO})
	check(me.distance > 420.0, "desde allí puede seguir")


# Restaurar en pleno giro, vuelo y túnel continúa exactamente igual.
func check_restore() -> void:
	var race = Race.new(1, Ai.HARD, 8, true)
	for i in 12:
		race.racers[i].merge({"stage": 2, "evolved": true}, true)
	var twin = null
	for t in 2400:
		var order := {"throttle": 1.0, "steer": sin(t * 0.02) * 0.6, "dash": t % 200 == 0, "rise": t % 200 < 90}
		race.advance_tick({0: order})
		if twin:
			twin.advance_tick({0: order})
			if t % 300 == 299 and twin.snapshot() != race.snapshot():
				check(false, "difiere tras restaurar, tick %d" % t)
				break
		if t % 300 == 150:
			twin = Race.new()
			check(twin.restore(bytes_to_var(var_to_bytes(race.snapshot()))) and twin.free, "restaura en el tick %d" % t)


func check_invalid() -> void:
	var race = Race.new(0, Ai.NORMAL, 1, true)
	var good: Dictionary = race.snapshot()
	for change in [["heading", 4.0], ["heading", NAN], ["gate", 3], ["gate", -1], ["best", -5.0], ["best", 5000.0], ["lost", -1.0], ["lost", 9.0]]:
		var bad: Dictionary = good.duplicate(true)
		bad.racers[2][change[0]] = change[1]
		check(not race.restore(bad), "rechaza %s = %s" % change)
	var normal: Dictionary = Race.new().snapshot()
	normal.racers[0].heading = 0.5
	check(not race.restore(normal), "una carrera normal no admite rumbo")
	check(race.restore(good), "acepta el estado bueno")
	# La carrera normal conserva el estado 5 de Pre7: LAN 4 y repeticiones guardadas.
	normal = Race.new().snapshot()
	check(normal.version == Race.SNAPSHOT_VERSION and normal.keys() == ["version", "tick", "elapsed", "difficulty", "seed", "racers", "taken"], "el estado normal no cambia")
	check(normal.racers[0].keys() == PRE7, "ni los campos de sus corredores")
	check(race.restore(normal) and not race.free and race.restore(good) and race.free, "se puede pasar de un modo a otro")
	normal.version = Race.FREE_VERSION
	check(not race.restore(normal), "un estado libre necesita rumbo")
	good.version = Race.SNAPSHOT_VERSION
	check(not race.restore(good), "y uno normal no lo admite")


func check_races() -> void:
	for level in 3:
		var race = Race.new(level, level, 60 + level, true)
		var rescues := 0
		while race.racers.any(func(r): return r.finish == 0.0) and race.tick < 7000:
			race.advance_tick({})
			for event in race.events:
				rescues += int(event.kind == "rescue")
			if race.tick % 60 == 0:
				var order := range(12)
				order.sort_custom(func(a, b): return race.rank_of(a) < race.rank_of(b))
				for n in range(1, 12):
					if race.racers[order[n]].distance > race.racers[order[n - 1]].distance:
						check(false, "puestos desordenados")
		check(race.tick < 7000 and rescues == 0, "nivel %d: terminan los doce sin recuperaciones (%d)" % [level, rescues])


# El jugador cambia de modo desde el título y la vista gira con el rumbo.
func check_game() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	game.effects.set_muted(true)
	game.toggle_free()
	game.restart("racing")
	check(game.race.free, "la carrera empieza en modo libre")
	var me: Dictionary = game.race.racers[0]
	me.merge({"distance": 300.0, "speed": 20.0, "best": 300.0, "gate": 3}, true)
	game.update_view(0.0)
	var cam_ahead: Vector3 = -game.camera.global_basis.z
	var ahead: Vector3 = -game.actors[0].global_basis.z
	me.heading = PI
	game.update_view(0.0)
	check(cam_ahead.dot(-game.camera.global_basis.z) < -0.75, "la cámara gira con el corredor")
	check(ahead.normalized().dot(-game.actors[0].global_basis.z.normalized()) < -0.99, "el modelo mira hacia donde corre")
	game.advance(1.0 / 60.0, {"throttle": 1.0})
	check(game.message == "Sentido contrario", "avisa del sentido contrario")
	me.heading = 0.1
	check(absf(game.command().steer) > 0.0, "la ayuda acompaña la curva")
	game.toggle_free()
	game.restart("racing")
	check(not game.race.free and game.command().steer == 0.0, "la conducción normal no cambia")
	game.queue_free()
	await process_frame


func run() -> void:
	check_routes()
	check_direction()
	check_line()
	check_cliffs()
	check_rescue()
	check_restore()
	check_invalid()
	check_races()
	await check_game()
