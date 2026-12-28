extends "res://tests/harness.gd"

# Con un controlador gráfico, -- --captures guarda imágenes en build/.
func capture(label: String) -> void:
	if not OS.get_cmdline_user_args().has("--captures"):
		return
	await RenderingServer.frame_post_draw
	var image = root.get_texture().get_image()
	check(image.save_png("res://build/%s.png" % label) == OK, "captura " + label)


func run() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.track.set_process(false) # Fijar las nubes para comparar píxeles entre versiones.
	game.effects.set_muted(true)
	game.selected = 2 # Cala tiene el salto más alto.
	game.restart("racing")
	var racers = game.race.racers
	var hero: Dictionary = racers[0]
	var rival: Dictionary = racers[1]
	for i in racers.size():
		var r = racers[i]
		r.stage = 2
		r.speed = 25.0
		r.lane = [0.0, -3.4, 3.4][i % 3]
	for sample in [
		["adelantamiento", 174.0, 0.0, -0.3, 2.4],
		["entrada", 362.0, 0.0, 1.2, -2.0],
		["salto", 380.0, 4.45, -0.01, 0.0],
		["cruce", 405.0, 0.0, -0.5, 0.8],
		["cueva", 430.0, 0.0, 0.01, 0.0],
		["volcan", 630.0, 0.0, 3.5, 2.2],
	]:
		hero.distance = 1600.0 + sample[1]
		hero.height = sample[2]
		rival.distance = hero.distance + sample[3]
		rival.lane = sample[4]
		for i in range(2, racers.size()):
			racers[i].distance = hero.distance + (i - 1) * 5.0
		game.clock = hero.distance / hero.speed
		game.race.elapsed = game.clock
		game.update_view(0.0)
		game.update_view(1.0)
		for height in [0.0, 1.7]:
			var point = game.actors[0].position + Vector3.UP * height
			check(game.camera.is_position_in_frustum(point), "forma final en pantalla " + sample[0])
		check(game.actors[1].visible == (sample[0] != "cueva"), "visibilidad rival " + sample[0])
		var material = game.actors[1]._material
		if sample[0] == "cruce":
			check(material.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_HASH, "transparencia al cruzarse")
			check(material.albedo_color.a > 0.0 and material.albedo_color.a < 1.0, "rival parcialmente visible")
		elif sample[0] == "volcan":
			check(material.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED, "opacidad restaurada tras el cruce")
		await capture(sample[0])
	game.queue_free()
	await process_frame
