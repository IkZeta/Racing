extends "res://tests/harness.gd"
const Race = preload("res://race.gd")

func run():
	var race = Race.new()
	var me = race.racers[0]
	var other = race.racers[1]
	me.stage = 2
	me.character = 2
	me.distance = 100.0
	me.lane = 10.0
	check(Race.travel_mode(me) == "water" and me.travel_left == 0.0, "surf libre en laguna")
	me.incoming = {"source":1, "lane":0.0, "remaining":0.2}
	me.dash_cd = 3.0
	race._resolve_attack(0, Race.TICK, true)
	check(me.boost == 1.0 and me.dash_cd == 2.0, "agua y viento convierten bloqueo en aceleración")
	me.lane = 0.0
	me.character = 1
	me.guard = 0.0
	me.attack_cd = 3.0
	me.incoming = {"source":1, "lane":3.0, "remaining":0.01}
	race._resolve_attack(0, Race.TICK, false)
	check(me.attack_cd == 1.75, "contraataque tras esquiva")
	other.incoming = {"source":0, "lane":other.lane, "remaining":0.01}
	race._resolve_attack(1, Race.TICK, false)
	check(is_equal_approx(me.dash_cd,1.2), "impacto de fuego")
	for id in [5,11]:
		var sim = Race.new(id)
		var r = sim.racers[0]
		r.stage = 2
		r.distance = 32.0
		sim.step(1.3, {"dash":true})
		check(r.guard > 0.0 if id == 5 else r.boost > 0.0, "descarga al salir del cable")
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.mixed = true
	game.restart("count")
	for i in 6:
		check(game.actors[i] != game.actors[i+6] and game.actors[i]._kind == game.actors[i+6]._kind, "parejas independientes")
	game.restart("title")
	game.effects.set_muted(true)
	game.queue_free()
	await create_timer(0.45).timeout
