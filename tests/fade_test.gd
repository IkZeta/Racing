extends "res://tests/harness.gd"
# La muestra que compila el material translúcido debe existir solo al cargar.

func run() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	check(game.camera.get_child_count() == 1, "la carga prepara el material translúcido")
	if game.camera.get_child_count() == 1:
		var sample: MeshInstance3D = game.camera.get_child(0)
		game.roster[1].set_opacity(0.5)
		check(sample.material_override.transparency == game.roster[1]._material.transparency,
			"la muestra usa la misma transparencia que un rival desvanecido")
	if DisplayServer.get_name() == "headless":
		RenderingServer.frame_post_draw.emit() # Sin gráficos no se emite sola.
	for i in 4:
		await process_frame
	check(game.camera.get_child_count() == 0, "la muestra se retira tras el primer dibujo")
	game.effects.set_muted(true)
	game.queue_free()
	await create_timer(0.25).timeout
