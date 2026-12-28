extends SceneTree
# Guarda las escenas de shots.gd del proyecto indicado con --path. Lo usa compare.sh.
# Argumentos tras --: carpeta de salida y, si se quiere, solo algunas escenas.


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var shots = load(get_script().resource_path.get_base_dir().path_join("shots.gd"))
	var args := OS.get_cmdline_user_args()
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.effects.set_muted(true)
	var report := []
	for label in shots.SHOTS:
		if args.size() > 1 and label not in args.slice(1):
			continue
		shots.prepare(game, label)
		for tick in shots.TICKS:
			shots.advance(game, label, tick + 1)
			await process_frame
		await RenderingServer.frame_post_draw
		var data: Dictionary = shots.measure(game, label)
		data.llamadas = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		report.append(data)
		if data.modalidad != shots.MODES.get(label, ""):
			print("ERROR: %s está en modalidad «%s»" % [label, data.modalidad])
		var image := root.get_texture().get_image()
		if image.save_png(args[0].path_join(label + ".png")) != OK:
			print("FALLO al guardar ", label)
			quit(1)
			return
	var file := FileAccess.open(args[0].path_join("escenas.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t", false) + "\n")
	file.close()
	print("ESCENAS ", report.size())
	game.queue_free()
	await create_timer(0.1).timeout
	quit()
