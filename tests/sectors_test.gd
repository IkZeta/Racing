extends "res://tests/harness.gd"

# Mismo encuadre y rivales en las dos versiones. Capturas con:
# godot --resolution 1280x720 --script tests/sectors_test.gd -- --captures
const VIEWS := [["costa", 13.0], ["cerezos", 234.0], ["cristales", 403.0], ["lava", 636.0]]
const FIELD := [
	Vector2(0, 0), Vector2(6.6, 2.9), Vector2(9.4, -3.5),
	Vector2(15.6, 1.1), Vector2(21.3, -2.3), Vector2(28.1, 3.3)
]


func capture(label: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image.get_size() == Vector2i(1280, 720), "resolución 720p")
	check(image.save_png("res://build/%s.png" % label) == OK, "captura " + label)


func run() -> void:
	var save := OS.get_cmdline_user_args().has("--captures")
	if save:
		check(DirAccess.make_dir_recursive_absolute("res://build") == OK, "carpeta de capturas")
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process_input(false)
	game.set_process_unhandled_key_input(false)
	game.show_pad = false
	game.track.set_process(false)
	game.effects.set_muted(true)
	game.selected = 1 # Brasa
	game.restart("racing")
	await process_frame
	for view in VIEWS:
		var distance: float = 2.0 * game.race.LENGTH + view[1]
		for i in game.race.racers.size():
			var r: Dictionary = game.race.racers[i]
			r.speed = 25.0
			r.stage = 2
			r.distance = distance + (FIELD[i].x if i < FIELD.size() else -i * 3.0)
			r.lane = FIELD[i].y if i < FIELD.size() else 0.0
		game.clock = distance / 25.0
		game.race.elapsed = game.clock
		game.update_view(0.0)
		game.update_view(1.0)
		for i in FIELD.size():
			var actor = game.actors[i]
			check(actor.visible and game.camera.is_position_in_frustum(actor.position + Vector3.UP * 0.7),
				"corredor %d visible en %s" % [i, view[0]])
		if save:
			await capture(view[0])
		if view[0] == "cristales":
			# Un rival detrás dispara a Brasa. La alerta y la recarga son visibles.
			var hero: Dictionary = game.race.racers[0]
			game.race._attack(6)
			check(not hero.incoming.is_empty(), "avisar de la ráfaga")
			game.race._resolve_attack(0, 0.18, false)
			game.update_view(0.0)
			if save:
				await capture("amenaza")
			var key := InputEventKey.new()
			key.keycode = KEY_C
			key.pressed = true
			game._unhandled_key_input(key)
			game._physics_process(1.0 / 60.0)
			check(hero.incoming.is_empty() and hero.block_cd > 0.0, "C bloquea una ráfaga")
			check(game.message == "¡Bloqueado!", "mostrar confirmación del bloqueo")
			if save:
				await capture("bloqueo")
			game.restart("racing")
	game.queue_free()
	await process_frame
