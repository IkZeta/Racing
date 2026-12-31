extends "res://tests/harness.gd"

const Map = preload("res://world/map.gd")
const Sim = preload("res://world/sim.gd")
const VIEWS := {
	"salida": [Vector2(0, 29), Vector2(-32,130)],
	"curva": [Vector2(-78,195),Vector2(-120,255)],
	"ribera": [Vector2(-135,303),Vector2(-150,350)],
	"cruce": [Vector2(-50,468),Vector2(60,470)],
	"cerezos": [Vector2(134,552),Vector2(132,600)],
	"meta": [Vector2(40,1467),Vector2(0,1500)],
	"bahia": [Vector2(-34,1046),Vector2(-80,1110)],
}

func verify_road() -> void:
	var road := Map.highway()
	var length := Map.length_of(road)
	check(road[0] == Map.START and road[-1] == Map.GOAL, "extremos de carretera")
	for meter in ceili(length):
		var p := Map.along(road,meter)
		var heading := (Map.along(road,meter+1)-p).normalized()
		for lane in [-6.4,-3.2,0.0,3.2,6.4]:
			var q: Vector2 = p + Vector2(heading.y,-heading.x)*lane
			if Map.zone(q) != Map.LAND:
				check(false,"carretera interrumpida en %s" % q)
				return
	var worst := 0.0
	for id in 12:
		var sim := Sim.new(id)
		var hero: Dictionary = sim.racers[0]
		sim.racers = [hero]
		var index := 1
		while hero.pos.distance_to(Map.GOAL) > 15.0 and sim.elapsed < 120:
			while index < road.size()-1 and hero.pos.distance_to(road[index]) < 9.0:
				index += 1
			var turn := wrapf(Map.bearing(hero.pos,road[index])-hero.heading,-PI,PI)
			sim.step({0: {"throttle": 1.0, "steer": clampf(turn*3.2,-1.0,1.0)}})
			worst = maxf(worst, Map.line_distance(road,hero.pos))
		check(hero.finish == 0.0 and hero.pos.distance_to(Map.GOAL) <= 15.0 and hero.used.keys() == ["land"],"cabo solo con dirección y acelerador %d" % id)
	check(worst < 6.4, "los doce dentro de la calzada, desviación %.2f" % worst)
	print("Carretera %.1f m, desvío máximo %.2f m" % [length,worst])


func run() -> void:
	verify_road()
	var game = load("res://world/world.tscn").instantiate()
	root.add_child(game)
	game.effects.set_muted(true)
	game.set_physics_process(false)
	game.selected = 1
	game.restart("racing")
	var r: Dictionary = game.race.racers[0]
	for label in VIEWS:
		var pair: Array = VIEWS[label]
		r.pos = pair[0]
		r.heading = Map.bearing(pair[0],pair[1])
		r.y = Map.probe(r.pos).y
		r.speed = 24.0
		game.clock = 3.0
		game.update_view(0.0)
		check(game.camera.is_position_in_frustum(game.actors[1].position), label)
		if "--captures" in OS.get_cmdline_user_args():
			await process_frame
			await RenderingServer.frame_post_draw
			check(root.get_texture().get_image().save_png("res://build/asfalto_" + label + ".png") == OK,label)
	game.queue_free()
	await create_timer(0.25).timeout
