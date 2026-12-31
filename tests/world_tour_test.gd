extends "res://tests/harness.gd"
# Carreras completas vistas desde la cámara del juego, con la IA al mando del jugador.
# Comprueba que la cámara no pierde al corredor. Con --captures guarda un fotograma cada 1,6 s.
const PICKS := [3, 8]


func run() -> void:
	time_limit = 300.0
	change_scene_to_file("res://world/world.tscn")
	await scene_changed
	var game = current_scene
	game.set_physics_process(false)
	game.effects.set_muted(true)
	var drawn := OS.get_cmdline_user_args().has("--captures")
	for id in PICKS:
		game.selected = id
		game.restart("racing")
		var hero: Dictionary = game.race.racers[0]
		game.update_view(0.0)
		var ticks := 0
		var lost := 0
		var buried := 0
		while hero.finish == 0.0 and ticks < 60 * 850:
			game.clock += 1.0 / 60
			game.advance({})
			ticks += 1
			if ticks % 6 != 0 and hero.finish == 0.0:
				continue
			game.update_view(0.1)
			var body: Vector3 = game.actors[id].position + Vector3.UP
			lost += int(not game.camera.is_position_in_frustum(body))
			var eye: Vector3 = game.camera.position
			buried += int(hero.mode != "dig" and eye.y < game.Map.probe(Vector2(eye.x, -eye.z), false, hero.y).y + 0.2)
			if ticks % 96 == 0:
				game.ui.queue_redraw()
				await process_frame
				if drawn:
					await RenderingServer.frame_post_draw
					var shot := root.get_texture().get_image()
					shot.resize(640, 360, Image.INTERPOLATE_BILINEAR)
					shot.save_png("res://build/viaje_%d_%02d.png" % [id, ticks / 96])
		check(hero.finish > 0.0, "corredor %d llega" % id)
		var total := 0.0
		for split in game.sheet.sectors:
			total += split.time
		check(game.sheet.sectors.size() == 3 and is_equal_approx(total, hero.finish), "los sectores suman el tiempo final")
		check(game.sheet.top >= 20.0 and game.sheet.orbs == 0, "la ficha recoge velocidad sin orbes")
		if drawn:
			game.ui.queue_redraw()
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://build/ficha_%d.png" % id)
		check(lost < 20, "corredor %d fuera de cámara %d pasos" % [id, lost])
		check(buried < 20, "corredor %d: cámara bajo el suelo %d pasos" % [id, buried])
		print("viaje %d: %.1f s, fuera %d, enterrada %d" % [id, hero.finish, lost, buried])
	unload_current_scene()
	await create_timer(0.35).timeout
