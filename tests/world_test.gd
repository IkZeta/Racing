extends "res://tests/harness.gd"
# Reglas del mundo abierto: quién entra en cada ruta, qué pasa si no puede y llegada a meta.
const Map = preload("res://world/map.gd")
const Sim = preload("res://world/sim.gd")
const Bench = preload("res://tests/world/bench.gd")
const NILO := 0
const BRASA := 1
const CALA := 2
const BROTE := 4
const CHISPA := 5
const RISCO := 8
const RUN := {"throttle": 1.0}


# Un corredor solo, colocado y mirando a un punto.
func placed(character: int, at: Vector2, target: Vector2, stage := 1) -> Sim:
	var sim := Sim.new(character)
	var r: Dictionary = sim.racers[0]
	sim.racers = [r]
	r.pos = at
	r.safe = at
	r.stage = stage
	r.y = Map.probe(at).y
	r.heading = Map.bearing(at, target)
	return sim


func drive(sim: Sim, seconds: float, order := RUN) -> Array:
	var kinds := []
	for i in roundi(seconds * 60.0):
		sim.step({0: order})
		for event in sim.events:
			if event.kind not in kinds:
				kinds.append(event.kind)
	return kinds


func run() -> void:
	_relief()
	_network()
	_access()
	_barriers()
	_flight()
	_digging()
	_wire()
	_falls()
	_routes_reach_goal()
	_same_seed()


func _relief() -> void:
	# Es una isla: mar en todo el borde y tierra en las dos puntas de la carrera.
	for i in 72:
		var ray := Vector2.from_angle(TAU * i / 72.0)
		check(Map.zone(Vector2(20, 740) + ray * Vector2(520.0, 900.0)) == Map.WATER, "mar alrededor, %d" % i)
	check(Map.shore(Map.START) > 30.0 and Map.shore(Map.GOAL) > 30.0, "salida y meta en tierra")
	# Montañas, volcán con cráter y desnivel entre la playa y la meta.
	var tops := range(4).map(func(i): return Map.PEAKS[i][3].map(func(top): return Map.probe(top[0]).y).max())
	check(tops[0] > 50.0 and tops[1] > 70.0 and tops[2] > 90.0 and tops[3] > 85.0, "cumbres: %s" % [tops])
	check(Map.probe(Map.VOLCANO + Vector2(Map.CRATER, 0)).y > Map.probe(Map.VOLCANO).y + 8.0, "el volcán tiene cráter")
	check(Map.probe(Map.GOAL).y > Map.probe(Map.START).y + 20.0, "la meta está en alto")
	var low := INF
	var high := -INF
	for x in range(-240, 260, 12):
		for y in range(60, 1500, 12):
			var spot := Map.probe(Vector2(x, y))
			if int(spot.x) == Map.LAND:
				low = minf(low, spot.y)
				high = maxf(high, spot.y)
	check(high - low > 28.0, "relieve también fuera de las montañas: de %.1f a %.1f m" % [low, high])
	# La carretera sube y baja sin escalones, también en los viaductos.
	var road := Map.highway()
	var steep := 0.0
	var crossings := {Map.WATER: 0, Map.LAVA: 0}
	var last := Map.LAND
	for s in ceili(Map.length_of(road)):
		var p := Map.along(road, s)
		steep = maxf(steep, absf(Map.probe(Map.along(road, s + 1.0)).y - Map.probe(p).y))
		var below := int(Map.probe(p, true).x)
		if crossings.has(below):
			crossings[below] += int(below != last)
			check(Map.zone(p) == Map.LAND and Map.probe(p).y > Map.probe(p, true).y + 2.0, "viaducto libre en el metro %d: %.1f m" % [s, Map.probe(p).y - Map.probe(p, true).y])
		last = below
	check(steep > 0.08 and steep < 0.3, "pendiente máxima de la carretera %.2f" % steep)
	check(crossings[Map.WATER] >= 3 and crossings[Map.LAVA] >= 1, "la carretera cruza agua y lava: %s" % crossings)
	# Cornisa: el mar queda junto a la carretera y muy por debajo.
	var ledge := INF
	for s in ceili(Map.length_of(road)):
		var p := Map.along(road, s)
		if Map.probe(p).y > 20.0:
			ledge = minf(ledge, Map.shore(p))
	check(ledge > 10.0 and ledge < 30.0, "cornisa a %.1f m del mar" % ledge)
	# Circuito largo, con un viaducto de más de 100 m sobre la bahía abierta al mar.
	check(Map.length_of(road) > 1600.0, "carretera de %.0f m" % Map.length_of(road))
	var bay := 0
	for s in ceili(Map.length_of(road)):
		bay += int(Map.shore(Map.along(road, s)) < 0.0)
	check(bay > 100, "viaducto de la bahía: %d m sobre el mar" % bay)
	# Los edificios están en tierra, lejos de las rutas, y tienen cuerpo.
	check(Map.solids().size() > 45, "construcciones: %d" % Map.solids().size())
	for item in Map.solids():
		check(not Map.on_track(item.at) and Map.built_at(item.at, item.y) and not Map.built_at(item.at, item.y + 40.0), "%s en %s" % [item.kind, item.at])
	var house: Dictionary = Map.solids().filter(func(item): return item.kind == "house")[0]
	var sim := placed(NILO, house.at - Vector2(0, 14), house.at)
	var entered := false
	for i in 120:
		sim.step({0: RUN})
		entered = entered or Map.built_at(sim.racers[0].pos, sim.racers[0].y)
	check(not entered and sim.racers[0].pos.distance_to(house.at) > house.r, "la casa se rodea")
	sim.racers[0].pos = house.at
	drive(sim, 2.0)
	check(not Map.built_at(sim.racers[0].pos, sim.racers[0].y), "quien cae dentro puede salir")
	# Los cables libran el terreno en todo el recorrido.
	check(Map.wires().size() == 5, "cinco cables")
	for index in Map.wires().size():
		for s in range(0, int(Map.wire_length(index)), 3):
			var q := Map.wire_point(index, s)
			check(q.y > Map.probe(Vector2(q.x, q.z)).y + 1.0, "cable %d sobre el suelo en el metro %d" % [index, s])


# Las rutas forman una red: se cruzan, comparten nudos y ninguna deja sin salida.
func _network() -> void:
	var kinds := {}
	for leg in Map.LEGS:
		for end in [leg[1][0], leg[1][-1]]:
			if not kinds.has(end):
				kinds[end] = []
			if leg[0] not in kinds[end]:
				kinds[end].append(leg[0])
	var mixed := kinds.values().filter(func(list): return list.size() >= 3).size()
	check(mixed >= 7, "nudos con tres elementos o más: %d" % mixed)
	var walk := Sim.Pilot.outlook(["land"])
	for node in kinds:
		check(walk.has(node), "se llega a meta por tierra desde %s" % node)
	# Los tramos de tierra se recorren a pie enteros: ningún cauce los corta.
	for leg in Map.LEGS:
		if leg[0] == "land":
			for s in range(0, int(Map.length_of(leg[1])), 2):
				var p := Map.along(leg[1], s)
				check(Map.zone(p) == Map.LAND, "sendero cortado en %s" % p.round())
	# Cruces en planta entre tramos de elementos distintos, sin contar los nudos.
	var crossed := {}
	var total := 0
	for i in Map.LEGS.size():
		for j in i:
			if Map.LEGS[i][0] == Map.LEGS[j][0]:
				continue
			var a: Array = Map.LEGS[i][1]
			var b: Array = Map.LEGS[j][1]
			for m in a.size() - 1:
				for n in b.size() - 1:
					var at = Geometry2D.segment_intersects_segment(a[m], a[m + 1], b[n], b[n + 1])
					if at != null and not kinds.keys().any(func(node): return node.distance_to(at) < 12.0):
						total += 1
						crossed[Map.LEGS[i][0]] = true
						crossed[Map.LEGS[j][0]] = true
	check(total >= 20 and crossed.size() == 8, "cruces entre elementos: %d de %s" % [total, crossed.keys()])
	# Agua y lava no se reparten la isla por lados y se encuentran en basalto pisable.
	for lines in [Map.rivers(), Map.lavas()]:
		var west := false
		var east := false
		for line in lines:
			for p in line:
				west = west or p.x < -60.0
				east = east or p.x > 60.0
		check(west and east, "el cauce ocupa los dos lados")
	for p in [Vector2(98, 440), Vector2(-76, 630)]:
		var touches := {}
		for k in 32:
			for far in [4.0, 10.0, 16.0, 22.0]:
				touches[Map.zone(p + Vector2.from_angle(TAU * k / 32.0) * far)] = true
		check(touches.has(Map.WATER) and touches.has(Map.LAVA) and touches.has(Map.LAND), "la colada llega al río en %s" % p)
	print("red: %d nudos mixtos, %d cruces" % [mixed, total])


func _access() -> void:
	var expected := {
		"water": [2, 8], "lava": [1, 4, 7, 10], "wind": [0, 3, 6, 9],
		"wire": [5, 11], "air": [0, 1, 7, 9], "dig": [4, 5, 8, 11], "land": range(12),
	}
	for id in 12:
		for stage in [1,2]:
			var kinds := Map.Affinity.types(Map.Species.ELEMENTS[id],id,stage)
			check(("water" in Map.routes_for(id,stage)) == (Map.Affinity.WATER in kinds),"agua según tipo de %d" % id)
	for key in expected:
		var found := range(12).filter(func(id): return key in Map.routes_for(id, 1))
		check(found == expected[key], "%s abierta a %s" % [key, found])
	for id in 12:
		check(Map.routes_for(id, 1).size() >= 2, "la especie %d tiene ruta propia" % id)
		for key in Map.routes_for(id, 1):
			check(key in Map.routes_for(id, 2), "crecer no cierra rutas")
	check("wind" in Map.routes_for(CALA, 2) and "water" in Map.routes_for(CHISPA, 2), "el segundo tipo abre ruta")


func _barriers() -> void:
	# Origen en tierra, destino dentro de la zona.
	var cases := [
		[Map.WATER, Vector2(-215, 400), Vector2(-250, 400)],
		[Map.LAVA, Vector2(118, 222), Vector2(150, 226)],
		[Map.WIND, Vector2(-8, 222), Vector2(-40, 257)],
	]
	for case in cases:
		var key: String = Map.ZONE_ROUTE[case[0]]
		for id in 12:
			var sim := placed(id, case[1], case[2])
			var kinds := []
			var inside := false
			for i in 180:
				sim.step({0: RUN})
				inside = inside or Map.zone(sim.racers[0].pos) == case[0]
				kinds += sim.events.map(func(e): return e.kind)
			var open: bool = key in Map.routes_for(id, 1)
			check(inside == open, "%s y especie %d: dentro %s" % [key, id, inside])
			check(("denied" in kinds) or open, "%s avisa a la especie %d" % [key, id])
	var sim := placed(CALA, Vector2(26, 288), Vector2(-40, 300))
	drive(sim, 3.0)
	check(Map.zone(sim.racers[0].pos) == Map.LAND, "la montaña no se cruza a pie")
	# Las calzadas son de todos.
	for c in Map.CAUSEWAYS:
		var way: Vector2 = (c[1] - c[0]).normalized()
		var walker := placed(NILO, c[0] - way * 3.0, c[1])
		drive(walker, c[0].distance_to(c[1]) / 15.0 + 1.5)
		check((walker.racers[0].pos - c[1]).dot(way) > 0.0, "calzada de %s cruzada a pie: %s" % [c[0], walker.racers[0].pos])


func _flight() -> void:
	var sim := placed(BRASA, Vector2(15, 215), Vector2(15, 400))
	drive(sim, 1.0 / 60, {"throttle": 1.0, "dash": true})
	var r: Dictionary = sim.racers[0]
	check(r.mode == "air", "Brasa despega")
	drive(sim, 2.0, {"throttle": 1.0, "rise": true})
	check(r.y > 20.0, "subir gana altura")
	var top: float = r.y
	drive(sim, 1.0, {"throttle": 1.0, "dive": true})
	check(r.y < top - 5.0, "bajar pierde altura")
	var ground := placed(CALA, Vector2(15, 215), Vector2(15, 400))
	drive(ground, 1.0 / 60, {"throttle": 1.0, "dash": true})
	check(ground.racers[0].mode == "", "Cala no vuela")
	# Quien se queda sin aire sobre la montaña vuelve a suelo firme.
	r.breath = 0.01
	r.pos = Vector2(-95, 322)
	r.y = 70.0
	var kinds := drive(sim, 4.0, {})
	check("rescue" in kinds and Map.zone(r.pos) == Map.LAND, "rescate al agotar el vuelo")


func _digging() -> void:
	var sim := placed(RISCO, Vector2(-95, 236), Vector2(-95, 322))
	var r: Dictionary = sim.racers[0]
	drive(sim, 1.0 / 60, {"throttle": 1.0, "dash": true})
	drive(sim, 2.5)
	check(r.mode == "dig" and Map.zone(r.pos) == Map.WALL, "Risco va bajo la montaña")
	var kinds := drive(sim, 1.0 / 60, {"throttle": 1.0, "dash": true})
	check(r.mode == "dig" and "denied" in kinds, "no se sale dentro de la roca")
	r.breath = 0.0
	drive(sim, 25.0)
	check(r.mode == "" and r.pos.y > 370.0, "sin aire sigue más despacio y sale al otro lado")
	var shore := placed(BROTE, Vector2(-215, 400), Vector2(-250, 400))
	drive(shore, 1.0 / 60, {"throttle": 1.0, "dash": true})
	drive(shore, 3.0)
	check(Map.zone(shore.racers[0].pos) != Map.WATER, "bajo tierra tampoco se cruza el río")


func _wire() -> void:
	for id in 12:
		var sim := placed(id, Vector2(52, 74), Vector2(150, 130))
		drive(sim, 1.0 / 60, {"throttle": 1.0, "dash": true})
		check((sim.racers[0].mode == "wire") == (id in [5, 11]), "cable y especie %d" % id)
	var sim := placed(CHISPA, Vector2(52, 74), Vector2(150, 130))
	var r: Dictionary = sim.racers[0]
	drive(sim, 1.0 / 60, {"throttle": 1.0, "dash": true})
	drive(sim, 6.0, {})
	check(r.mode == "wire" and r.y > 5.0, "la corriente la lleva por el aire")
	drive(sim, 14.0, {})
	check(r.mode == "" and not r.airborne and r.pos.distance_to(Vector2(-20, 420)) < 25.0, "baja en la plaza: %s %s" % [r.pos, r.mode])
	var back := placed(CHISPA, Vector2(-14, 417), Vector2(70, 380))
	drive(back, 1.0 / 60, {"throttle": 1.0, "dash": true})
	drive(back, 4.0, {})
	check(back.racers[0].pos.x > 25.0, "también se recorre en sentido contrario")


func _falls() -> void:
	# Saltar al río sin ser de agua: rescate en la orilla.
	var sim := placed(BRASA, Vector2(-224, 400), Vector2(-250, 400))
	sim.racers[0].speed = 23.0
	var kinds := drive(sim, 1.0 / 60, {"throttle": 1.0, "jump": true})
	kinds += drive(sim, 2.0)
	check("rescue" in kinds and Map.zone(sim.racers[0].pos) == Map.LAND, "caer al agua devuelve a la orilla")
	var edge := placed(NILO, Vector2(-285, 300), Vector2(-400, 300))
	drive(edge, 3.0)
	check(Map.BOUNDS.grow(0.1).has_point(edge.racers[0].pos), "el mapa tiene límite")


func _routes_reach_goal() -> void:
	# Quien prefiere un elemento lo alterna con los demás y llega sin rescates.
	var who := {"land": NILO, "water": CALA, "lava": BRASA, "wind": NILO, "wire": CHISPA, "air": NILO, "dig": BROTE}
	var times := {}
	for key in who:
		var r: Dictionary = Bench.forced(who[key], key)
		check(r.finish > 0.0 and r.rescues == 0 and r.used.has(key), "ruta %s: meta %.1f s, %d rescates" % [key, r.finish, r.rescues])
		check(key == "land" or r.switches >= 2, "la ruta %s cambia de terreno %d veces" % [key, r.switches])
		times[key] = r.finish
	var special := times.values().slice(1)
	check(special.max() - special.min() < 6.0, "rutas de tipo parejas: %s" % times)
	check(special.max() < times.land, "la ruta propia compensa frente al camino: %s" % times)
	for id in 12:
		var r: Dictionary = Bench.forced(id)
		check(r.finish > 0.0 and r.finish < times.land and r.switches >= 2, "la especie %d mejora la carretera: %.1f s y %d cambios" % [id, r.finish, r.switches])


func _same_seed() -> void:
	var one := Sim.new(3, 0, 5)
	var two := Sim.new(3, 0, 5)
	for i in 600:
		one.step()
		two.step()
	check(one.racers == two.racers, "misma semilla, misma carrera")
	while one.elapsed < 150.0 and one.racers.any(func(r): return r.finish == 0.0):
		one.step()
	check(one.racers.all(func(r): return r.finish > 0.0), "los doce llegan en fácil")
	var ranks := range(12).map(func(i): return one.rank_of(i))
	ranks.sort()
	check(ranks == range(1, 13), "puestos sin repetir")
