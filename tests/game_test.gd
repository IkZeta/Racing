extends "res://tests/harness.gd"

func run() -> void:
	var game = load("res://main.tscn").instantiate()
	game.folder = "" # No guardar la partida de prueba en la colección del jugador.
	root.add_child(game)
	game.set_physics_process(false)
	for i in 12:
		game.select_runner(1)
		check(game.actors[0] == game.roster[(i + 1) % 12], "selección %d" % i)
		await process_frame
	game.select_runner(-1)
	game.restart("count")
	for i in 181:
		game._physics_process(1.0 / 60)
	check(game.phase == "racing", "la cuenta atrás inicia la carrera")
	for i in 7200:
		var sim = game.race
		game.advance(1.0 / 60, sim._ai(0, sim.racers[0].distance))
		game.clock += 1.0 / 60
		game.update_view(1.0 / 60)
		if i % 120 == 0:
			await process_frame
		if game.phase == "results":
			break
	await process_frame
	check(game.phase == "results", "la carrera llega a resultados")
	check(game.race.racers[0].stage == 2, "el jugador alcanza la forma final")
	print("Recorrido: título, selección, cuenta atrás, carrera, evolución, resultados")
	game.effects.set_muted(true)
	game.queue_free()
	await create_timer(0.25).timeout
