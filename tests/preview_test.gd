extends "res://tests/harness.gd"

var game


func key(code, down := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	game._unhandled_key_input(event)


func button(code, down := true) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = code
	event.pressed = down
	game._input(event)


func click(point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = point
	game._input(event)


func screen_bounds() -> Rect2:
	var actor = game.actors[0]
	var rect := Rect2(game.camera.unproject_position(actor.position), Vector2.ZERO)
	for part in actor.find_children("*", "MeshInstance3D", true, false):
		if not part.is_visible_in_tree():
			continue
		for vertex in part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			rect = rect.expand(game.camera.unproject_position(part.to_global(vertex)))
	return rect


func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.effects.set_muted(true)
	check(game.preview_stage == 0, "la primera vista muestra la cría")
	key(KEY_V)
	key(KEY_V)
	key(KEY_V, false)
	check(game.preview_stage == 1, "V avanza una etapa por pulsación")
	button(JOY_BUTTON_Y)
	button(JOY_BUTTON_Y)
	button(JOY_BUTTON_Y, false)
	check(game.preview_stage == 2 and game.show_pad, "Y muestra la adulta")
	check(not game.command().has("evolve"), "la vista previa no solicita una evolución")
	key(KEY_V)
	key(KEY_V, false)
	check(game.preview_stage == 0, "después de la adulta se muestra la cría")

	var hud = game.Hud
	for id in 12:
		var first_height := 0.0
		for stage in 3:
			var view: Rect2 = hud.FORMS_RECT
			var x: float = view.position.x + (stage + 0.5) * hud.FORM_WIDTH
			click(Vector2(x, view.get_center().y))
			var label := "corredor %d, etapa %d" % [id, stage]
			check(game.preview_stage == stage and game.selected == id, "clic en " + label)
			check(game.race.racers[0].stage == 0, "la simulación conserva la cría en " + label)
			var bounds := screen_bounds()
			check(bounds.position.y > hud.LEVELS_RECT.end.y + 10 and bounds.end.y < hud.RUNNER_RECT.position.y,
				"vista entre los paneles de " + label + " " + str(bounds))
			if stage == 0:
				first_height = bounds.size.y
			else:
				check(bounds.size.y > first_height, "crece en la vista previa de " + label)
		click(hud.RUNNER_RECT.get_center() + Vector2(165, 0))
		check(game.preview_stage == 2, "comparar adultos al cambiar de corredor")

	button(JOY_BUTTON_A)
	check(game.phase == "count" and game.preview_stage == 0, "salir de la vista adulta al iniciar")
	check(game.race.racers.all(func(r): return r.stage == 0), "todos salen como crías")
	game.phase = "racing"
	for stage in [1, 2]:
		game.race.racers[0].energy = 100.0
		button(JOY_BUTTON_Y)
		button(JOY_BUTTON_Y, false)
		game._physics_process(1.0 / 60.0)
		check(game.race.racers[0].stage == stage and game.message.contains(hud.FORMS[stage]),
			"Y evoluciona y muestra el nombre de la etapa en carrera")
	game.queue_free()
	await create_timer(0.25).timeout
