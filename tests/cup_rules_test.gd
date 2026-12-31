extends "res://tests/harness.gd"

const Sim = preload("res://world/sim.gd")
const Map = preload("res://world/map.gd")
const Combat = preload("res://world/combat.gd")


func run() -> void:
	var sim := Sim.new(11, 1, 909)
	var hero: Dictionary = sim.racers[0]
	check(sim.racers.size() == 6 and sim.racers.all(func(r): return r.stage == 0), "seis crías")
	check(Combat.element(hero) == Map.Affinity.ELECTRIC, "Cobre es eléctrico desde cría")
	for kind in ["orb", "pad"]:
		var item: Dictionary = sim.items.filter(func(o): return o.kind == kind)[0]
		hero.pos = item.at
		hero.y = item.y
		var before: float = hero.energy
		sim._touch(0, hero)
		sim._touch(0, hero)
		check(hero.energy == before + 2.0, "una recompensa por " + kind)
	for j in 120:
		hero.award_cd = 0.0
		sim._event("stick", 0)
	check(hero.energy <= 10.0 and hero.stage == 0, "no se evoluciona repitiendo el mismo salto en la salida")
	sim = Sim.solo(0)
	hero = sim.racers[0]
	var seen := {}
	for k in Sim.Cup.legs.size():
		hero.pos = Sim.Cup.goal(hero)
		check(not seen.has(hero.pos), "cada control es distinto")
		seen[hero.pos] = true
		Sim.Cup.advance(sim, 0, hero)
		sim._act(0, hero, {"evolve": true})
		sim.elapsed += 10.0
		if k < Sim.Cup.legs.size() - 1:
			check(hero.finish == 0.0, "sin meta prematura")
		if k == 9:
			check(hero.stage == 1, "juvenil solo con controles")
		if k == 19:
			check(hero.stage == 2, "adulta antes del tramo final")
	check(hero.finish > 0.0 and hero.pos == Map.GOAL, "travesía de la playa al cabo")
	for response in ["hit", "jump", "block"]:
		_wire(response)
	for zone in [Map.WATER, Map.LAVA, Map.WIND, Map.WALL]:
		check(Sim.allowed({"mode":"dig"}, zone), "túnel bajo %s" % zone)
	var merit := Sim.new()
	merit.racers[0].gate = 9
	merit._event("attack", 0, "", 1)
	check(merit.racers[0].energy == 0.0 and merit.racers[0].cast > 0, "inicia la animación sin premiar un disparo al aire")
	merit._event("strike", 0, "", 1)
	check(merit.racers[0].energy > 0.0, "premio por acierto")
	var data := sim.snapshot()
	data.racers[0].gate = Sim.Cup.legs.size()
	check(not sim.restore(data), "control imposible rechazado")


func _wire(response: String) -> void:
	var sim := Sim.new(1)
	var enemy: Dictionary = sim.racers[0]
	var hero: Dictionary = sim.racers[1]
	var cable := 0
	var link := Map.wire_point(cable, 45)
	var aim := Vector2(link.x, link.z)
	enemy.pos = aim + Vector2(0, -14)
	enemy.heading = Map.bearing(enemy.pos, aim)
	enemy.y = Map.probe(enemy.pos).y
	hero.character = 5
	hero.wire = cable
	hero.mode = "wire"
	hero.along = 106.0
	sim._ride(1, hero)
	check(hero.pos.distance_to(enemy.pos) > Combat.reach(enemy), "jinete fuera de alcance directo")
	check(Combat.target(sim.racers, 0) == 1, "apuntar al tramo del tendido")
	Combat.attack(sim, 0)
	check(hero.incoming.has("cable"), "aviso de descarga")
	var copy := Sim.new()
	check(copy.restore(sim.snapshot()), "guardar el aviso")
	for k in 50:
		var order := {}
		if k == 8:
			order[response] = true
		sim._advance(1, hero, Sim.Species.clean_order(order))
		Combat.resolve(sim, 1, order.get("block",false))
	check(hero.incoming.is_empty(), "aviso resuelto")
	match response:
		"hit": check(hero.mode == "" and hero.wire == -1 and hero.stun > 0.9 and hero.airborne, "caída aturdida")
		"jump": check(hero.mode == "" and hero.stun == 0.0, "saltar evita la descarga")
		"block": check(hero.mode == "wire" and hero.block_cd > 0.0, "escudo a tiempo")
