extends "res://tests/harness.gd"
# La estela se prepara una vez al cargar, sin quedarse en la escena, también al volver a abrirla.

func samples(game) -> int:
	return game.camera.get_children().filter(func(node): return node is MultiMeshInstance3D).size()


func run() -> void:
	for attempt in 2:
		var game = load("res://world/world.tscn").instantiate()
		root.add_child(game)
		game.set_physics_process(false)
		game.effects.set_muted(true)
		await process_frame
		check(samples(game) == 1, "una muestra al cargar")
		for i in 3:
			await process_frame
		check(samples(game) == 0, "la muestra se retira")
		check(game.wakes.all(func(wake): return not wake.visible), "las estelas del menú siguen ocultas")
		game.queue_free()
		await create_timer(0.25).timeout
