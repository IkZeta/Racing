extends "res://tests/harness.gd"
# Coste por fotograma durante una carrera conducida por la IA. Sin pantalla solo mide la CPU.
const Sim = preload("res://world/sim.gd")


func run() -> void:
	time_limit = 220.0
	change_scene_to_file("res://world/world.tscn")
	await scene_changed
	var game = current_scene
	game.set_physics_process(false)
	game.effects.set_muted(true)
	game.selected = 0
	game.restart("racing")
	var hero: Dictionary = game.race.racers[0]
	var drawn := OS.get_cmdline_user_args().has("--captures")
	if drawn:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for i in 10:
		await process_frame
	if drawn:
		# Los retratos del menú se preparan al abrir y no forman parte de la carrera.
		var limit := Time.get_ticks_msec() + 5000
		while game.gallery.texture == null and Time.get_ticks_msec() < limit:
			await process_frame
		check(game.gallery.texture != null, "retratos listos")
	var times := []
	var calls := 0
	var triangles := 0
	# Un fotograma de cada tres pasos: recorre la isla entera en poco tiempo.
	while hero.finish == 0.0 and game.race.elapsed < 820.0:
		for k in 3:
			game.race.step()
		game.clock += 0.05
		var start := Time.get_ticks_usec()
		game.update_view(0.05)
		game.ui.queue_redraw()
		await process_frame
		if drawn:
			await RenderingServer.frame_post_draw
			calls = maxi(calls, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			triangles = maxi(triangles, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		times.append((Time.get_ticks_usec() - start) / 1000.0)
	times.sort()
	check(hero.finish > 0.0, "la IA termina la carrera")
	print("fotogramas %d, mediana %.2f ms, p95 %.2f ms, peor %.2f ms, llamadas %d, triángulos %d" % [times.size(), times[times.size() / 2], times[int(times.size() * 0.95)], times[-1], calls, triangles])
	unload_current_scene()
	await create_timer(0.35).timeout
