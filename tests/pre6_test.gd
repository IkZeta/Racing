extends "res://tests/harness.gd"

func key(code: int) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	current_scene.focused = true
	current_scene._unhandled_key_input(event)


func pad(code: int) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = code
	event.pressed = true
	current_scene.focused = true
	current_scene._input(event)


func capture(label: String) -> void:
	if OS.get_cmdline_user_args().has("--captures"):
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		check(frame.save_png("res://build/pre6_" + label + ".png") == OK, "captura " + label)


func run() -> void:
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var game = current_scene
	game.set_physics_process(false)
	game.effects.set_muted(true)
	game.show_pad = false
	await capture("inicio")
	game.selected = 1
	game.restart("racing")
	var hero: Dictionary = game.race.racers[0]
	hero.speed = 25.0
	hero.distance = 47.0
	hero.stage = 1
	game.update_view(0.0)
	var base: float = game.camera.fov
	hero.boost = 1.0
	for i in 12:
		game.clock += 1.0 / 60
		game.update_view(1.0 / 60)
	check(game.camera.fov > base + 8.0 and game.camera.fov <= 85.0, "apertura de impulso")
	check(game.impulse_age < 0.3, "anillo inicial")
	await capture("impulso")
	hero.boost = 0.0
	for i in 90:
		game.update_camera(hero, 1.0 / 60)
	check(absf(game.camera.fov - base) < 0.1, "retorno a persecución")
	game.selected = 2
	game.restart("racing")
	hero = game.race.racers[0]
	hero.merge({"distance": 78.0, "lane": 3.8, "speed": 23.0, "stage": 1}, true)
	game.update_view(0.0)
	await capture("orilla")
	hero.merge({"distance": 121.0, "lane": 13.0, "speed": 27.0, "stage": 2}, true)
	game.update_view(0.0)
	check(game.surf_mix == 1 and game.wakes[0].visible, "postura y estela en la laguna")
	await capture("surf")
	game.restart("title")
	key(KEY_J)
	await scene_changed
	check(current_scene.scene_file_path == "res://practice/practice.tscn", "J abre retos")
	await capture("retos")
	pad(JOY_BUTTON_B)
	await scene_changed
	check(current_scene.scene_file_path == "res://main.tscn", "B vuelve al título")
	pad(JOY_BUTTON_DPAD_UP)
	await scene_changed
	check(current_scene.scene_file_path == "res://replay/replay.tscn", "cruceta abre reproductor")
	key(KEY_ESCAPE)
	await scene_changed
	check(current_scene.scene_file_path == "res://main.tscn", "Esc vuelve al título")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(394, 686)
	current_scene.focused = true
	current_scene._input(click)
	await scene_changed
	check(current_scene.scene_file_path == "res://practice/practice.tscn", "ratón abre retos")
	key(KEY_ESCAPE)
	await scene_changed
	check(current_scene.scene_file_path == "res://main.tscn", "Esc vuelve desde retos")
	key(KEY_L)
	await scene_changed
	check(current_scene.scene_file_path == "res://net/lobby.tscn" and current_scene.server == null, "LAN sin servidor al abrir")
	key(KEY_ESCAPE)
	await scene_changed
	check(current_scene.scene_file_path == "res://main.tscn", "volver desde LAN")
	unload_current_scene()
	await create_timer(0.35).timeout
