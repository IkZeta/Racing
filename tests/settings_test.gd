extends "res://tests/harness.gd"

const Settings = preload("res://settings.gd")
var game

func key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	game.focused = true
	ev.pressed = true
	game._unhandled_key_input(ev)
	ev.pressed = false
	game._unhandled_key_input(ev)

func button(code: JoyButton) -> void:
	var ev := InputEventJoypadButton.new()
	game.focused = true
	ev.pressed = true
	ev.button_index = code
	game._input(ev)
	ev.pressed = false
	game._input(ev)

func click(p: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.pressed = true
	ev.position = p
	ev.button_index = MOUSE_BUTTON_LEFT
	game.focused = true
	game._input(ev)

func snap(label: String) -> void:
	if "--captures" in OS.get_cmdline_user_args():
		await process_frame
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png("res://build/pre8_" + label + ".png") == OK,label)

func run() -> void:
	Settings.path = "user://test_settings_%d.cfg" % OS.get_process_id()
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process_input(false)
	game.set_process_unhandled_key_input(false)
	game.set_physics_process(false)
	var menu = game.settings
	key(KEY_F2)
	check(menu.visible, "F2 abre los ajustes")
	await snap("pantalla")
	key(KEY_J)
	key(KEY_L)
	click(Vector2(620,690))
	check(menu.visible and game.phase == "title","el menú bloquea atajos y accesos")
	key(KEY_DOWN)
	key(KEY_LEFT)
	check(menu.draft.resolution == 0,"cambio de resolución")
	if DisplayServer.get_name() != "headless":
		key(KEY_ENTER)
		await create_timer(0.3).timeout
		check(menu.visible and menu.deadline and root.size == Vector2i(960,540),"probar 540p antes de guardar")
		menu.deadline = 1
		menu.tick()
		await create_timer(0.3).timeout
		check(not menu.visible and root.size == Vector2i(1280,720),"reversión automática")
	else:
		key(KEY_ESCAPE)
	click(Settings.TITLE.get_center())
	click(Vector2(640,170))
	for n in 10:
		key(KEY_LEFT)
	check(AudioServer.is_bus_mute(0),"escucha previa")
	key(KEY_ESCAPE)
	check(not AudioServer.is_bus_mute(0) and menu.values.master == 10,"cancelar restaura la mezcla")
	button(JOY_BUTTON_LEFT_STICK)
	button(JOY_BUTTON_RIGHT_SHOULDER)
	button(JOY_BUTTON_DPAD_DOWN)
	button(JOY_BUTTON_DPAD_RIGHT)
	button(JOY_BUTTON_RIGHT_SHOULDER)
	for n in 3:
		button(JOY_BUTTON_DPAD_LEFT)
	await snap("sonido")
	button(JOY_BUTTON_A)
	check(not menu.visible and not game.sun.shadow_enabled and game.phase == "title","mando y exclusividad")
	check(game.effects.sfx.tick.bus == "Rafaga_effects" and game.effects.sfx.step_coast.bus == "Rafaga_steps","buses")
	check(game.effects.wind.bus == "Rafaga_ambient" and game.speed_mix.whoosh.bus == "Rafaga_wind","ambiente y viento")
	game.effects.stop_audio()
	game.queue_free()
	await process_frame
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process_input(false)
	game.set_process_unhandled_key_input(false)
	menu = game.settings
	check(menu.values.master == 7 and not game.sun.shadow_enabled,"persistencia")
	key(KEY_N)
	check(game.free_run, "N activa el rumbo libre")
	button(JOY_BUTTON_B)
	check(not game.free_run,"B cambia la conducción")
	click(Vector2(580,460))
	check(game.free_run,"clic activa el rumbo libre")
	game.restart("racing")
	key(KEY_ESCAPE)
	check(game.phase == "paused","se detiene la carrera")
	click(Settings.PAUSE.get_center())
	check(menu.visible,"clic abre ajustes durante pausa")
	var elapsed: float = game.race.elapsed
	key(KEY_R)
	await process_frame
	check(menu.visible and game.phase=="paused" and game.race.elapsed==elapsed,"pausa sin reinicio, fase %s menú %s tiempo %.3f" % [game.phase,menu.visible,game.race.elapsed])
	click(Settings.BUTTONS[0].get_center())
	click(Settings.BUTTONS[2].get_center())
	check(menu.values == Settings.DEFAULTS and game.sun.shadow_enabled and game.phase=="paused","restaurar y seguir en pausa")
	key(KEY_ESCAPE)
	check(game.phase=="racing","reanudar")
	game.effects.stop_audio()
	game.queue_free()
	await create_timer(0.45).timeout
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.path))
	Settings.path = ""
