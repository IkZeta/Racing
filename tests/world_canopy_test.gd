extends "res://tests/harness.gd"
# Ruta por las copas: abierta a todos, con entrada, rebotes, salida y caída sin castigo.
const Map = preload("res://world/map.gd")
const Sim = preload("res://world/sim.gd")


# Recorre una arboleda apuntando siempre a la copa siguiente.
func hop(id: int, grove: Dictionary, line: Array, lost := -1) -> Dictionary:
	var sim := Sim.new(id)
	sim.racers = [sim.racers[0]]
	var r: Dictionary = sim.racers[0]
	r.pos = line[0].move_toward(line[1], 2.0)
	r.y = Map.probe(r.pos).y
	r.heading = Map.bearing(r.pos, line[1])
	r.speed = 20.0
	var log := {"hops": 0, "rescues": 0, "time": 0.0, "high": 0.0, "landed": false, "note": ""}
	for i in 1200:
		var goal: Vector2 = line[mini(line.size() - 1, r.perch + 3 if r.perch >= 0 else (2 if r.airborne else 1))]
		var turn := wrapf(Map.bearing(r.pos, goal) - r.heading, -PI, PI)
		if lost >= 0 and r.perch >= lost:
			turn = 1.0
		sim.step({0: {"throttle": 1.0, "steer": clampf(turn * 2.6, -1.0, 1.0)}})
		log.time += Sim.TICK
		log.high = maxf(log.high, r.y - Map.probe(r.pos).y)
		for event in sim.events:
			log.hops += int(event.kind == "canopy")
			log.rescues += int(event.kind == "rescue")
			log.note = event.note if event.kind == "canopy" else log.note
		# La última arboleda termina en la propia meta.
		if log.hops > 0 and (not r.airborne or r.finish > 0.0):
			log.landed = true
			break
	log.end = r.pos
	return log


func run() -> void:
	var legs := Map.LEGS.filter(func(leg): return leg[0] == "leaf")
	check(legs.size() == 4 and Map.canopies().size() == 4, "cuatro arboledas")
	for n in legs.size():
		var grove: Dictionary = Map.canopies()[n]
		var line: Array = legs[n][1]
		check(Map.zone(grove.spring) == Map.LAND, "seta en tierra")
		check(Map.line_distance(Map.highway(), grove.spring) > 3.0, "la seta deja libre la calzada")
		for id in [0, 4, 6, 8, 11]:
			var log := hop(id, grove, line)
			check(log.hops == grove.spots.size() and log.rescues == 0 and log.landed, "arboleda %d completa con %d: %s" % [n, id, log])
			check(log.end.distance_to(grove.exit) < 24.0 and Map.zone(log.end) == Map.LAND, "cae junto al nudo: %s" % log.end)
			check(log.note == "%d / %d" % [grove.spots.size(), grove.spots.size()], "cuenta de copas")
			if id == 0:
				print("arboleda %d: %.1f s, %.0f m, altura %.1f" % [n, log.time, Map.length_of(line), log.high])
		var fall := hop(3, grove, line, 1)
		check(fall.hops < grove.spots.size() and fall.landed, "desviarse saca de las copas: %s" % fall)
	# Los rivales las usan y llegan a la meta.
	var used := 0
	for n in 3:
		var sim := Sim.new(n, 2, n + 3)
		while sim.elapsed < 110.0 and sim.racers.any(func(r): return r.gate < 5):
			sim.step()
		check(sim.racers.all(func(r): return r.gate >= 5), "todos salen del bosque")
		used += sim.racers.filter(func(r): return r.used.has("leaf")).size()
	print("rivales por las copas: %d de 18" % used)
	check(used >= 4, "algún rival sube a las copas")
