extends "res://tests/harness.gd"

func run():
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.effects.set_muted(true)
	for sample in [[20, false, true], [45, false, false], [20, true, false]]:
		game.time_trial = sample[1]
		game.restart("count")
		for frame in 180:
			if frame == 180 - sample[0]:
				game.held[KEY_W] = true
			game._physics_process(1.0 / 60)
		check(game.phase == "racing", "Termina la cuenta atrás")
		check((game.race.racers[0].boost > 0) == sample[2], "Salida con %s" % [sample])
	game.queue_free()
	await process_frame
