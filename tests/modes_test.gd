extends "res://tests/harness.gd"
# Modos desde el título: selector, contrarreloj con fantasma, grabación y escenas.
const Sim = preload("res://world/sim.gd")
const Trial = preload("res://world/trial.gd")
const Tape = preload("res://replay/tape.gd")
const Pilot = preload("res://net/pilot.gd")
const Menu = preload("res://world/runner_menu.gd")
var game


func key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	root.push_input(ev)
	ev.pressed = false
	root.push_input(ev)


func click(point: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = point * Vector2(root.size) / Vector2(1280, 720)
	ev.pressed = true
	root.push_input(ev, false)
	ev.pressed = false
	root.push_input(ev, false)


func ready_scene() -> void:
	game = current_scene
	game.set_physics_process(false)
	game.focused = true
	game.effects.set_muted(true)


# Coloca al jugador en el último tramo para no correr la isla entera.
func skip_ahead(r: Dictionary) -> void:
	r.pos = Sim.Map.HIGHWAY[-2]
	r.y = Sim.Map.probe(r.pos).y
	r.heading = Sim.Map.bearing(r.pos, Sim.Map.GOAL)


func capture(label: String) -> void:
	if OS.get_cmdline_user_args().has("--captures"):
		for i in 3:
			game.ui.queue_redraw()
			await process_frame
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png("res://build/%s.png" % label) == OK, "captura " + label)


func run() -> void:
	Trial.folder = "user://prueba_modos/marcas"
	Tape.folder = "user://prueba_modos/repeticiones"
	root.size = Vector2i(1280, 720)
	change_scene_to_file("res://world/world.tscn")
	await scene_changed
	ready_scene()
	check(game.mode == "race", "empieza en carrera")
	key(KEY_T)
	check(game.mode == "trial", "T cambia de modo")
	click(Menu.MODE.position + Vector2(20, 20))
	click(Menu.MODE.position + Vector2(20, 20))
	check(game.mode == Menu.MODES.keys()[-1], "clic a la izquierda: modo anterior")
	click(Menu.MODE.end - Vector2(20, 20))
	click(Menu.MODE.end - Vector2(20, 20))
	check(game.mode == "trial", "clic a la derecha: modo siguiente")
	await capture("modo_titulo")
	click(Menu.START.get_center())
	check(game.phase == "count" and game.trial.ghost == null and game.tape == null, "contrarreloj sin marca ni grabación")
	game.phase = "racing"
	# Una carrera completa: el récord se comprueba simulando sus órdenes.
	while game.phase == "racing" and game.race.tick < 9000:
		game.advance({0: Pilot.drive(game.race, 0)})
	check(game.phase == "results" and game.trial.new_record, "primera marca: %.2f" % game.race.racers[0].finish)
	game.update_view(1.0 / 60.0)
	await capture("contrarreloj_resultado")
	key(KEY_ENTER)
	check(game.phase == "count" and game.trial.ghost != null and game.ghost_actor != null, "la repetición trae fantasma")
	game.phase = "racing"
	for i in 200:
		game.advance({0: {"steer": 0.0, "throttle": 0.6}})
		if i % 20 == 0:
			game.update_view(1.0 / 60.0)
	game.update_view(1.0 / 60.0)
	check(game.ghost_actor.visible and game.trial.gap(game.race) > 0.0, "fantasma por delante: %+.2f" % game.trial.gap(game.race))
	await capture("contrarreloj")
	game.restart("title")
	check(not game.ghost_actor.visible, "sin fantasma en el título")
	key(KEY_T)
	check(game.mode == "practice", "práctica después de la contrarreloj")
	game.mode = "race"
	key(KEY_ENTER)
	check(game.tape != null, "la carrera se graba")
	game.phase = "racing"
	for i in 5:
		game.advance({0: {"steer": 0.0, "throttle": 1.0}})
	check(game.tape.ticks == 5, "un paso grabado por paso")
	skip_ahead(game.race.racers[0])
	for i in 900:
		if game.phase != "racing":
			break
		game.advance({0: Pilot.drive(game.race, 0)})
	check(game.phase == "results" and Tape.saved(Tape.folder).size() == 1, "se guarda al llegar")
	game.selected = 7
	key(KEY_V)
	await scene_changed
	check(current_scene.scene_file_path == game_path("replay"), "V abre la repetición")
	ready_scene()
	key(KEY_ESCAPE)
	await scene_changed
	ready_scene()
	check(current_scene.scene_file_path == "res://world/world.tscn" and game.selected == 7, "vuelve al título y conserva el corredor")
	for scene in ["lan", "practice"]:
		game.mode = scene
		key(KEY_ENTER)
		await scene_changed
		check(current_scene.scene_file_path == game_path(scene), "abre " + scene)
		ready_scene()
		key(KEY_ESCAPE)
		await scene_changed
		ready_scene()
		check(current_scene.scene_file_path == "res://world/world.tscn" and game.mode == scene, "vuelve de " + scene)
	unload_current_scene()
	await create_timer(0.35).timeout


func game_path(id: String) -> String:
	return load("res://world/world.gd").SCENES[id]
