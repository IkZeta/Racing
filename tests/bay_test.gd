extends "res://tests/harness.gd"
# Bahía: bajar al mar exige saltar o volar, el acantilado cierra la vuelta y la
# orilla devuelve a tierra sin saltos bruscos.

const Race = preload("res://race.gd")
const Ai = preload("res://ai.gd")


# Un corredor en la bahía. Los puestos a partir de racing quedan retirados.
func setup(character: int, state: Dictionary, racing := 1) -> RefCounted:
	var sim = Race.new(character, Ai.HARD)
	for i in range(racing, sim.racers.size()):
		sim.racers[i].finish = Race.TICK
	sim.racers[0].merge(state, true)
	return sim


# Altura respecto a la carretera, sea cual sea la superficie de debajo.
func level(r: Dictionary) -> float:
	return r.height - (Race.sea_drop(r.distance) if r.lane > Race.SHORE else 0.0)


func run() -> void:
	check_drop()
	check_route()
	check_blocked()
	check_fall()
	check_flight()
	check_wall()
	check_exit()
	check_ai()


func check_drop() -> void:
	for s in [0.0, 30.0, 60.0, 185.0, 400.0, 799.0, Race.FINISH]:
		check(Race.sea_drop(s) == 0.0, "sin desnivel en %d" % s)
	for s in [80.0, 120.0, 150.0, 920.0, 1720.0]:
		check(is_equal_approx(Race.sea_drop(s), 4.0), "4 m de desnivel en %d" % s)
	for s in range(60, 80):
		check(Race.sea_drop(s + 1) > Race.sea_drop(s), "la costa baja gradualmente")
	for s in range(150, 185):
		check(Race.sea_drop(s + 1) < Race.sea_drop(s), "la salida sube gradualmente")


# Entra saltando, vuelve con un salto más alto que el acantilado, entra otra vez y
# sale por la orilla nivelada.
func check_route() -> void:
	var sim = setup(2, {"distance": 67.0, "lane": 3.4, "speed": 25.0, "stage": 2}, 2)
	var me: Dictionary = sim.racers[0]
	var land: Dictionary = sim.racers[1]
	land.merge({"distance": 67.0, "lane": -3.4, "speed": 25.0, "stage": 2}, true)
	var crossings := 0
	var restored := false
	var path := [9.0, 2.5, 8.0, 0.0]
	var index := 0
	for tick in 420:
		var target: float = path[index]
		if absf(me.lane - target) < 0.4 and me.height == 0.0 and index < 3:
			index += 1
			target = path[index]
		var at_sea: bool = me.lane > Race.SHORE
		var order := {"throttle": 1.0, "steer": clampf((target - me.lane) * 1.5, -1.0, 1.0)}
		order.jump = (index in [0, 2] and not at_sea and me.lane > 3.0) or (index == 1 and at_sea and me.lane < 6.5)
		sim.advance_tick({0: order, 1: {"throttle": 1.0}})
		check(land.lane <= Race.EDGE and not Race.lagoon(land), "la carretera nunca obliga a entrar al agua")
		crossings += int((me.lane > Race.SHORE) != at_sea)
		if Race.lagoon(me) and not restored:
			check(Race.travel_mode(me) == "water" and me.travel_left == 0.0, "surf sin activar impulso")
			var copy = Race.new()
			check(copy.restore(sim.snapshot()) and copy.racers[0].lane == me.lane, "restaurar en mar abierto")
			restored = true
		if me.distance >= 205.0:
			break
	check(crossings == 4 and restored, "entrar y salir del agua dos veces (%d cruces)" % crossings)
	check(me.distance >= 205.0 and me.lane <= Race.EDGE and not Race.lagoon(me), "regreso a tierra")


func check_blocked() -> void:
	for character in 12:
		for stage in 3:
			var sim = setup(character, {"distance": 62.0, "lane": 4.5, "speed": 24.0, "stage": stage})
			var me: Dictionary = sim.racers[0]
			while me.distance < 184.0:
				sim.advance_tick({0: {"throttle": 1.0, "steer": 1.0}})
				if me.lane > Race.SHORE or me.height > 0.0:
					break
			check(me.lane == Race.SHORE and me.distance >= 184.0,
				"%d/%d: sin saltar corre por el borde y no baja" % [character, stage])


func check_fall() -> void:
	for character in [0, 2, 4]:
		var sim = setup(character, {"distance": 90.0, "lane": 4.0, "speed": 25.0, "stage": 2})
		var me: Dictionary = sim.racers[0]
		var copy = null
		var airborne := 0
		var crossed := false
		for tick in 180:
			var before := level(me)
			var lane: float = me.lane
			var order := {"throttle": 1.0, "steer": 1.0 if me.lane < 10.0 else 0.0, "jump": tick == 0}
			sim.advance_tick({0: order})
			if copy:
				copy.advance_tick({0: order})
			check(absf(me.lane - lane) < 0.3, "%d: paso lateral continuo" % character)
			if me.height == 0.0:
				break
			airborne += 1
			check(absf(level(me) - before - me.vertical * Race.TICK) < 0.0001, "%d: caída balística" % character)
			check(me.speed >= 24.99, "%d: el salto conserva la velocidad" % character)
			if me.lane > Race.SHORE and not crossed:
				crossed = true
				check(me.height > 4.0, "%d: altura medida desde el agua" % character)
				copy = Race.new()
				check(copy.restore(sim.snapshot()), "%d: restaurar durante la caída" % character)
		check(crossed and Race.lagoon(me) and me.vertical == 0.0, "%d: cae al agua" % character)
		# En llano dura 2 * 13 / 23 = 1,13 s. Hasta el agua, unos 1,38 s.
		check(airborne > 76, "%d: la caída dura más que un salto en llano (%d ticks)" % [character, airborne])
		check(Race.travel_mode(me) == ("water" if character == 2 else ""), "%d: solo surfea la especie de agua" % character)
		check(copy != null and var_to_bytes(copy.snapshot()) == var_to_bytes(sim.snapshot()), "%d: misma caída tras restaurar" % character)


func check_flight() -> void:
	var sim = setup(0, {"distance": 85.0, "lane": 4.0, "speed": 25.0, "stage": 2})
	var me: Dictionary = sim.racers[0]
	var flew := false
	for tick in 200:
		var was_land: bool = me.lane <= Race.SHORE
		sim.advance_tick({0: {"throttle": 1.0, "steer": 1.0 if me.lane < 10.0 else 0.0, "dash": tick == 0}})
		if was_land and me.lane > Race.SHORE:
			flew = Race.travel_mode(me) == "air" and me.height > 4.0
		if Race.lagoon(me):
			break
	check(flew and Race.lagoon(me), "en vuelo se cruza sin saltar y se baja al agua")


func check_wall() -> void:
	# Nilo juvenil salta menos que el acantilado: ni saltando vuelve antes de la orilla.
	for jumps in [false, true]:
		var sim = setup(0, {"distance": 90.0, "lane": 8.0, "speed": 22.0, "stage": 1})
		var me: Dictionary = sim.racers[0]
		for tick in 480:
			var lane: float = me.lane
			var drop := Race.sea_drop(me.distance)
			var order := {"throttle": 1.0, "steer": -1.0, "jump": jumps and me.distance < 140.0}
			sim.advance_tick({0: order})
			check(absf(me.lane - lane) < 0.3, "regreso continuo")
			if me.distance < 150.0:
				check(me.lane > Race.SHORE, "la pared cierra el paso")
			if lane > Race.SHORE and me.lane <= Race.SHORE:
				check(drop == 0.0 and me.distance >= 185.0, "vuelve cuando el agua llega al nivel de la carretera")
			if me.distance >= 205.0:
				break
		check(me.distance >= 205.0 and me.lane <= Race.EDGE, "la pared no frena ni atrapa")


func check_exit() -> void:
	var shore = setup(2, {"distance": 144.0, "lane": 22.0, "speed": 24.0})
	var swimmer: Dictionary = shore.racers[0]
	for tick in 240:
		var before: float = swimmer.lane
		shore.advance_tick({0: {"steer": 1.0, "throttle": 1.0}})
		check(absf(swimmer.lane - before) < 0.38, "retorno continuo por la orilla")
		check(swimmer.height == 0.0, "la subida del agua no lanza al corredor")
	check(swimmer.lane <= Race.EDGE, "regreso por el extremo de la bahía")


func check_ai() -> void:
	for character in [0, 2, 3, 6, 10]:
		for lane in [-3.4, 0.0, 3.4]:
			var label := "IA %d desde %.1f" % [character, lane]
			var sim = setup(character, {"distance": 60.0, "lane": lane, "speed": 22.0, "stage": 1})
			var me: Dictionary = sim.racers[0]
			var swam := false
			var crashed := false
			for tick in 600:
				sim.advance_tick({})
				swam = swam or (Race.lagoon(me) and me.distance < 150.0)
				crashed = crashed or sim.events.any(func(event): return event.kind == "hit")
				if me.distance >= 205.0:
					break
			check(swam == (Race.travel_kind(character) == "water"), label + ": salta al mar solo si le conviene")
			check(not crashed, label + ": sin choques")
			check(me.distance >= 205.0 and me.lane <= Race.EDGE, label + ": vuelve a la carretera")
