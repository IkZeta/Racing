extends "res://tests/harness.gd"
# Rutas de la bahía en las tres dificultades: decisiones de la IA, cambios de
# superficie, posiciones y restauración a mitad de cruce.
const Race = preload("res://race.gd")
const Forced = preload("res://tests/routes/forced_race.gd")
const LEVELS := ["fácil", "normal", "difícil"]
const ENTRY := 850.0
const EXIT := 1000.0
const WATCH := 90 # Pasos que se comparan tras restaurar.


# Un corredor llega a la bahía en la segunda vuelta, sin nadie cerca.
func arrive(character: int, stage: int, level: int, race_seed: int, script = Race) -> RefCounted:
	var race = script.new(character, level, race_seed)
	for i in range(1, 12):
		race.racers[i].finish = 0.001
	race.racers[0].merge({"stage": stage, "evolved": stage > 0, "distance": ENTRY, "speed": 24.0}, true)
	return race


# Recorre la bahía con la IA. Comprueba en cada paso que el movimiento es continuo.
func cross(race, label: String) -> Dictionary:
	var me: Dictionary = race.racers[0]
	var seen := {"changes": [], "sea": 0.0, "far": -INF, "orbs": 0, "ticks": 0}
	var wet := Race.lagoon(me)
	while me.distance < EXIT and seen.ticks < 1200:
		var before := me.duplicate()
		race.advance_tick({})
		seen.ticks += 1
		var step := absf(me.lane - before.lane)
		var limit := 1.0 if me.wire or before.wire else 0.3 # El cable lleva al centro de la pista.
		if step > limit or me.distance < before.distance or me.lane > Race.right_edge(me.distance) + 0.001 or me.lane < -Race.EDGE:
			check(false, "%s: salto en %.1f m, carril %.2f → %.2f" % [label, me.distance, before.lane, me.lane])
			break
		if Race.lagoon(me) != wet and me.height == 0.0 and before.height == 0.0:
			wet = not wet
			seen.changes.append(snappedf(me.distance - 800.0, 0.1))
		seen.sea += Race.TICK * float(Race.lagoon(me))
		seen.far = maxf(seen.far, me.lane)
	for item in race.items:
		seen.orbs += int(item.lane > Race.EDGE and item.taken & 1)
	return seen


func check_choices() -> void:
	var swims := 0 # De 72 visitas de quien surfea, con forma juvenil o adulta.
	var flights := 0
	for level in 3:
		for character in 12:
			for stage in 3:
				for race_seed in 3:
					var label := "%s, personaje %d, etapa %d" % [LEVELS[level], character, stage]
					var seen := cross(arrive(character, stage, level, race_seed * 31 + character * 5 + level), label)
					check(seen.ticks < 1200, label + ": sale de la bahía")
					if stage > 0 and Race.travel_kind(character) == "water" and seen.sea > 0.0:
						swims += 1
						check(seen.changes.size() == 2 and seen.sea > 2.0, "%s: entra y sale del mar una vez: %s" % [label, seen.changes])
						check(seen.orbs == 3 or stage == 2, "%s: recoge los orbes del mar: %d" % [label, seen.orbs])
					elif stage == 2 and Race.travel_kind(character) == "air" and seen.far > Race.EDGE:
						flights += 1
						check(seen.changes.is_empty() and seen.sea == 0.0, label + ": vuela sobre el mar sin mojarse")
					else:
						check(seen.changes.is_empty() and seen.far <= Race.EDGE, "%s: sigue en tierra: %.1f" % [label, seen.far])
	check(swims > 36 and swims < 72, "quien surfea prefiere el mar, no siempre: %d de 72" % swims)
	check(flights > 0, "algún adulto vuela por los aros")


# La ruta impuesta solo cambia la decisión: sin imponerla la carrera es idéntica.
func check_forced() -> void:
	var plain = Race.new(2, 2, 9)
	var same = Forced.new(2, 2, 9)
	for tick in 1500:
		plain.advance_tick({})
		same.advance_tick({})
	check(plain.snapshot() == same.snapshot(), "la carrera de medida es la del juego")
	for character in [0, 2, 4]:
		for route in ["tierra", "mar"]:
			var race = arrive(character, 2, 1, 1, Forced)
			race.routes[0] = {"bay": route}
			var seen := cross(race, "%d por %s" % [character, route])
			check((seen.sea > 1.5) == (route == "mar"), "%d va por %s: %.1f s de mar" % [character, route, seen.sea])


# Entrar y salir varias veces mientras el resto decide por su cuenta.
func check_detours() -> void:
	for level in 3:
		var race = Race.new(2, level, 4)
		for i in 12:
			race.racers[i].merge({"distance": 855.0 + i, "stage": i % 3, "evolved": i % 3 > 0, "speed": 24.0}, true)
		var me: Dictionary = race.racers[0]
		# Solo Cala adulta puede superar la pared de cuatro metros al regresar.
		me.merge({"stage": 2, "evolved": true, "guard": 7.0}, true)
		var goals := [9.0, 2.5, 8.0, 0.0]
		var leg := 0
		var changes := 0
		var wet := false
		while me.distance < EXIT and race.tick < 1200:
			if absf(me.lane - goals[leg]) < 0.4 and me.height == 0.0 and leg < 3:
				leg += 1
			var jump: bool = (leg in [0, 2] and not wet and me.lane > 3.0) or (leg == 1 and wet and me.lane < 6.5)
			race.advance_tick({0: {"throttle": 1.0, "jump": jump, "steer": clampf((goals[leg] - me.lane) * 1.5, -1.0, 1.0)}})
			if (me.lane > Race.SHORE) != wet:
				wet = not wet
				changes += 1
			ranks(race, "cambios de ruta")
		check(changes >= 4 and not wet and me.lane <= Race.EDGE, "%s: %d cambios de superficie y vuelta a tierra" % [LEVELS[level], changes])


# Doce puestos sin repetir, ordenados por metros recorridos y no por ruta.
func ranks(race, label: String) -> void:
	var order := range(12)
	order.sort_custom(func(a, b): return race.rank_of(a) < race.rank_of(b))
	for n in 12:
		if race.rank_of(order[n]) != n + 1:
			check(false, label + ": puestos repetidos")
			return
		if n > 0 and race.racers[order[n]].finish == 0.0 and race.racers[order[n - 1]].finish == 0.0 \
				and race.racers[order[n]].distance > race.racers[order[n - 1]].distance:
			check(false, "%s: el puesto %d va por delante del %d" % [label, n + 1, n])
			return


# Carreras completas. Al entrar, a mitad y al salir del mar se restaura en otra
# carrera y las dos deben seguir iguales.
func check_races() -> void:
	for level in 3:
		var race = Race.new(0, level, 20 + level)
		var twins := [] # Pares [carrera restaurada, tick en que se compara].
		var restored := 0
		var sea := []
		sea.resize(12)
		sea.fill(0)
		var last := []
		last.resize(12)
		last.fill(false)
		while race.racers.any(func(r): return r.finish == 0.0) and race.tick < 12000:
			race.advance_tick({})
			for twin in twins:
				twin[0].advance_tick({})
			if not twins.is_empty() and race.tick >= twins[0][1]:
				check(twins[0][0].snapshot() == race.snapshot(), "%s: igual tras restaurar en el tick %d" % [LEVELS[level], twins[0][1] - WATCH])
				twins.pop_front()
				restored += 1
			var crossed := false
			for i in 12:
				var wet: bool = Race.lagoon(race.racers[i])
				crossed = crossed or wet != last[i]
				last[i] = wet
				sea[i] += int(wet)
			if crossed:
				var twin = Race.new()
				check(twin.restore(bytes_to_var(var_to_bytes(race.snapshot()))), "estado válido al cruzar la orilla")
				twins.append([twin, race.tick + WATCH])
			if race.tick % 20 == 0:
				ranks(race, "carrera " + LEVELS[level])
		check(race.tick < 12000 and restored >= 12, "%s: carrera terminada con %d restauraciones" % [LEVELS[level], restored])
		for i in 12:
			var water: bool = Race.travel_kind(race.racers[i].character) == "water"
			check(water or sea[i] == 0, "%s: personaje %d, %.1f s de mar" % [LEVELS[level], i, sea[i] / 60.0])


# Un estado con un corredor fuera de la orilla no se acepta.
func check_invalid() -> void:
	var race = Race.new()
	for place in [[100.0, 23.5], [130.0, -5.5], [300.0, 6.0], [70.0, 12.0]]:
		var state: Dictionary = Race.new().snapshot()
		var before: Dictionary = race.snapshot()
		state.racers[3].distance = place[0]
		state.racers[3].lane = place[1]
		check(not race.restore(state) and race.snapshot() == before, "rechaza el carril %.1f en %.0f m" % [place[1], place[0]])
	var good: Dictionary = Race.new().snapshot()
	good.racers[3].distance = 120.0
	good.racers[3].lane = 22.0
	check(race.restore(good), "acepta el mar abierto")


func run() -> void:
	check_choices()
	check_forced()
	check_detours()
	check_races()
	check_invalid()
