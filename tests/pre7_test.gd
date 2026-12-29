extends "res://tests/harness.gd"

const Race = preload("res://race.gd")
const Protocol = preload("res://net/protocol.gd")

func run() -> void:
	check(Protocol.ACTIONS == Race.ACTIONS, "mismas acciones en red")
	for action in ["rise", "dive"]:
		var order := {}
		order[action] = true
		check(Protocol.decode_order(Protocol.encode_order(order))[action], "orden vertical en LAN")
	var normal := Race.new(1)
	normal.advance_tick({0: {"throttle": 1.0}})
	check(normal.racers[0].dash_cd == 0.0, "la conducción normal mantiene listo el impulso")
	for character in [1, 4, 11]:
		var sim := Race.new(character)
		var r: Dictionary = sim.racers[0]
		r.merge({"stage": 2, "speed": 24.0, "distance": 220.0}, true)
		var flying: bool = character == 1
		var copy := Race.new()
		for i in 180:
			var order := {"dash": i == 0, "rise": flying if i < 72 else not flying,
				"dive": not flying if i < 72 else flying, "throttle": 1.0, "steer": -0.5}
			sim.advance_tick({0: order})
			if i == 65:
				check(r.piloting and (r.height > 6.0 if flying else r.depth > 2.0), "pilotaje sostenido")
				check(copy.restore(sim.snapshot()), "restaurar en ruta alternativa")
			if i > 65:
				copy.advance_tick({0: order})
		check(var_to_bytes(copy.snapshot()) == var_to_bytes(sim.snapshot()), "pilotaje determinista")
		check(r.depth == 0.0 and r.height == 0.0 and not r.piloting, "salida voluntaria %d h %.2f profundidad %.2f" % [character,r.height,r.depth])
	var burrow := Race.new(4)
	var mole: Dictionary = burrow.racers[0]
	mole.merge({"stage": 2, "speed": 24.0, "distance": 249.0, "lane": -3.0}, true)
	var underground := false
	for i in 106:
		burrow.advance_tick({0: {"dash": i == 0, "dive": true, "steer": -1.0, "throttle": 1.0}})
		if Race.under_roots(mole):
			underground = true
			check(mole.depth >= 1.1 and Race.new().restore(burrow.snapshot()), "cruce bajo las raíces")
	check(underground and mole.lane < -13.0, "túnel de la carretera al puente")
	for bridge in [true, false]:
		var sim := Race.new(1)
		var r: Dictionary = sim.racers[0]
		r.merge({"stage": 2, "speed": 24.0, "distance": 214.0, "lane": -3.0}, true)
		var passed := false
		for i in 440:
			var last: float = r.lane
			var target := -17.0 if bridge else -3.0
			sim.advance_tick({0: {"throttle": 1.0, "steer": clampf(target-r.lane,-1.0,1.0)}})
			check(absf(last - r.lane) < 0.48, "sin saltos laterales")
			if r.distance >= 275.0 and r.distance < 305.0:
				passed = true
				check((r.lane < -12.0) == bridge, "se mantiene el ramal elegido")
				check(Race.floor_offset(r.distance, r.lane) == (2.0 if bridge else 0.0), "cota")
		check(passed and r.distance > 361 and r.lane >= -Race.EDGE, "retorno a la pista")
	if OS.get_cmdline_user_args().has("--captures"):
		await captures()


func captures() -> void:
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var game = current_scene
	game.set_physics_process(false)
	game.effects.set_muted(true)
	game.show_pad = false
	await create_timer(0.35).timeout
	for row in [["borde", 2, 78, 4.8, 0, ""], ["salto", 2, 84, 9.5, 6, ""],
			["mar", 2, 108, 13, 0, ""], ["aire", 1, 102, 16, 8, "air"],
			["bosque", 1, 227, -4.7, 0, ""], ["puente", 1, 269, -17, 0, ""],
			["tunel", 11, 256, -16, 0, "dig"]]:
		game.selected = row[1]
		game.restart("racing")
		var r: Dictionary = game.race.racers[0]
		r.merge({"distance": float(row[2]), "lane": float(row[3]), "height": float(row[4]),
			"stage": 2, "speed": 26.0, "travel_left": 0.0 if row[5] == "" else 2.5,
			"piloting": row[5] != "", "depth": 2.0 if row[5] == "dig" else 0.0}, true)
		game.phase = "racing"
		game.clock += 1.22
		game.update_view(0.0)
		await process_frame
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png("res://build/pre7_" + row[0] + ".png") == OK, row[0])
