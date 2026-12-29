extends "res://tests/harness.gd"
# Elección de ruta de la IA: especie, forma, rivales, remontada, dificultad y recorrido completo.
const Race = preload("res://tests/routes/forced_race.gd")
const Base = preload("res://race.gd")
const Ai = preload("res://ai.gd")
const SEEDS := 60


func setup(character: int, stage: int, distance: float, level := Ai.HARD, race_seed := 1, free := false) -> RefCounted:
	var race = Race.new(character, level, race_seed, free)
	for i in range(1, 12):
		race.racers[i].finish = 0.001
	var me: Dictionary = race.racers[0]
	me.merge({"stage": stage, "evolved": stage > 0, "distance": distance, "speed": 25.0}, true)
	if free:
		me.merge(Base.Navigation.fields(distance), true)
	return race


# Veces que deja la carretera en varias semillas. rivals: metros de cada rival respecto al piloto.
func share(zone: String, character: int, stage: int, level: int, urgency := 0.0, rivals := []) -> int:
	var total := 0
	for race_seed in SEEDS:
		var race = setup(character, stage, 880.0 if zone == "bay" else 1015.0, level, race_seed)
		for n in rivals.size():
			race.racers[n + 1].merge({"finish": 0.0, "distance": race.racers[0].distance + rivals[n]}, true)
		var route: String = Ai.bay_route(race, 0, urgency) if zone == "bay" else Ai.forest_route(race, 0, urgency)
		total += int(route not in ["tierra", "calzada"])
	return total


func check_species() -> void:
	for character in 12:
		var kind := Base.travel_kind(character)
		var options := {}
		for stage in 3:
			for race_seed in SEEDS:
				options[Ai.bay_route(setup(character, stage, 880.0, Ai.EASY, race_seed), 0, 0.0)] = stage
		var expected: Array = {"water": ["mar", "tierra"], "air": ["aros", "tierra"], "dig": ["tierra"]}[kind]
		var found := options.keys()
		found.sort()
		check(found == expected, "%d (%s): rutas posibles %s" % [character, kind, found])
		check(share("bay", character, 0, Ai.EASY) == 0, "%d: la cría sigue por tierra" % character)
	check(share("bay", 0, 1, Ai.EASY) == 0, "el vuelo juvenil no llega a los aros")
	check(share("bay", 2, 1, Ai.HARD) > share("bay", 2, 2, Ai.HARD), "sin ser adulto, los orbes del mar valen más")
	check(share("forest", 0, 2, Ai.NORMAL) > share("forest", 4, 2, Ai.NORMAL), "la excavación usa menos el puente")


func check_situation() -> void:
	var calm := share("bay", 2, 2, Ai.NORMAL)
	check(share("bay", 2, 2, Ai.NORMAL, 0.0, [-5.0, -10.0, -15.0, -20.0]) > calm, "perseguido, busca el mar")
	check(share("bay", 2, 2, Ai.NORMAL, 0.0, [-60.0, -70.0]) == calm, "un rival fuera de alcance no cuenta")
	check(share("forest", 0, 2, Ai.NORMAL, 0.0, [3.0, 5.0, 8.0]) > share("forest", 0, 2, Ai.NORMAL), "evita el tráfico por el puente")
	check(share("bay", 2, 2, Ai.NORMAL, 1.0) > calm, "rezagado, quien surfea arriesga")
	check(share("bay", 0, 2, Ai.NORMAL, 1.0) < share("bay", 0, 2, Ai.NORMAL), "rezagado, no elige una ruta más lenta")
	var errors := range(3).map(func(level): return share("bay", 0, 2, level))
	check(errors[0] > errors[1] and errors[1] > errors[2], "cada nivel se equivoca menos: %s" % [errors])


# Cada ruta impuesta se recorre entera, sin caídas, choques ni saltos de carril.
func check_drives() -> void:
	for free in [false, true]:
		for item in [[0, "aros", "calzada"], [1, "aros", "calzada"], [7, "aros", "calzada"], [9, "aros", "calzada"], [0, "tierra", "puente"],
				[2, "mar", "puente"], [6, "mar", "calzada"], [4, "tierra", "puente"], [11, "tierra", "puente"]]:
			var race = setup(item[0], 2, 740.0, Ai.HARD, 3, free)
			race.routes[0] = {"bay": item[1], "forest": item[2]}
			var me: Dictionary = race.racers[0]
			var label := "%d por %s y %s%s" % [item[0], item[1], item[2], ", libre" if free else ""]
			var seen := {"rings": 0, "sea": 0, "bridge": 0, "wet": 0, "bad": 0}
			while me.distance < 1190.0 and race.tick < 2400:
				var before: float = me.lane
				race.advance_tick({})
				# Al estrecharse la rama, la orilla suma hasta 0,1 m por paso al giro.
				var limit := 0.5 if free else 0.4
				if absf(me.lane - before) > limit and me.wire.is_empty():
					seen.bad += 1
				for event in race.events:
					seen.rings += int(event.kind == "charge" and me.lane > Base.SHORE)
					seen.bad += int(event.kind in ["hit", "rescue"])
				seen.sea += int(me.lane > Base.SHORE)
				seen.wet += int(Base.lagoon(me))
				seen.bridge += int(me.lane < -9.0)
			check(me.distance >= 1190.0 and seen.bad == 0, "%s: sin choques ni saltos %s" % [label, seen])
			check((seen.bridge > 60) == (item[2] == "puente"), "%s: puente %s" % [label, seen])
			match item[1]:
				"aros": check(seen.rings >= (2 if free else 3) and seen.wet == 0, "%s: cruza los aros y vuelve seco %s" % [label, seen])
				"mar": check(seen.wet > 100, "%s: surfea %s" % [label, seen])
				_: check(seen.sea == 0, "%s: no pisa el mar %s" % [label, seen])


# Una visita, una decisión: nadie se da la vuelta a medio camino.
func check_steady() -> void:
	for level in 3:
		var race = Race.new(level, level, 70 + level)
		var turns := 0
		var forks := 0
		var last := []
		last.resize(12)
		last.fill(0.0)
		while race.racers.any(func(r): return r.finish == 0.0) and race.tick < 7000:
			race.advance_tick({})
			for i in 12:
				var r: Dictionary = race.racers[i]
				var coast := fmod(r.distance, 800.0)
				forks += int(last[i] >= -9.0 and r.lane < -9.0)
				turns += int(coast < 300.0 and last[i] < -9.0 and r.lane >= -9.0)
				last[i] = r.lane
		check(race.tick < 7000 and forks > 0 and turns == 0, "nivel %d: %d entradas al puente, %d arrepentidos" % [level, forks, turns])
	# Decidir no altera la carrera y la misma semilla la repite.
	var a = Race.new(3, 2, 5)
	var b = Race.new(3, 2, 5)
	for tick in 2500:
		a.advance_tick({})
		b.advance_tick({})
	check(a.snapshot() == b.snapshot(), "misma semilla, mismas rutas")


func run() -> void:
	check_species()
	check_situation()
	check_drives()
	check_steady()
