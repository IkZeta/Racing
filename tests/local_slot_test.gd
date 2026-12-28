extends "res://tests/harness.gd"
const SLOT := 4
var game


# El jugador ocupa un puesto distinto de 0 desde la salida hasta los resultados.
func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.effects.set_muted(true)
	game.selected = 7
	game.local_slot = SLOT
	game.restart("count")
	check(game.race.racers[SLOT].character == 7, "el piloto elegido sale en su puesto")
	check(game.actors[SLOT] == game.roster[7], "su modelo sale en su puesto")
	game.phase = "racing"
	game.race.racers[0].stun = 1.0
	game._queue_action("jump")
	check(game.command().has("jump"), "el aturdimiento del puesto 0 no bloquea al jugador")
	game.race.racers[0].stun = 0.0
	game.race.racers[SLOT].stun = 1.0
	game._queue_action("jump")
	check(not game.command().has("jump"), "el aturdimiento propio sí")
	game.race.racers[SLOT].stun = 0.0

	var item: Dictionary = game.race.items[0]
	item.taken = 1
	game.update_view(0.0)
	check(game.effects.markers[0].visible, "se ve un objeto recogido por el puesto 0")
	item.taken = 1 << SLOT
	game.update_view(0.0)
	check(not game.effects.markers[0].visible, "se oculta el objeto recogido por el jugador")
	item.taken = 0

	for i in 7200:
		var sim = game.race
		game.advance(sim.TICK, sim._ai(SLOT, sim.racers[SLOT].distance))
		game.clock += sim.TICK
		game.update_view(sim.TICK)
		if i % 240 == 0:
			await process_frame
			var hero: Vector3 = game.actors[SLOT].position
			check(game.actors[SLOT].visible, "el jugador siempre es visible")
			check(game.camera.position.distance_to(hero) < 12.0, "la cámara sigue al jugador")
		if game.phase == "results":
			break
		if sim.racers[0].finish > 0.0 and sim.racers[SLOT].finish == 0.0:
			check(game.phase == "racing", "la meta del puesto 0 no termina la carrera del jugador")
	await process_frame
	check(game.phase == "results" and game.race.racers[SLOT].finish > 0.0, "el jugador llega a resultados")
	game.restart("title")
	check(game.local_slot == 0 and game.race.racers[0].character == 7, "el título vuelve al puesto 0")
	game.queue_free()
	await create_timer(0.25).timeout
