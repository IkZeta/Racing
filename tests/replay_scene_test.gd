extends "res://tests/harness.gd"
# Reproductor en escena: controles, cambio de corredor, saltos y final.
const Sim = preload("res://world/sim.gd")
const Tape = preload("res://replay/tape.gd")
const FOLDER := "user://prueba_reproductor"
var game


func key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		game._unhandled_key_input(event)


func click(point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = point
	game._input(event)


func pad(button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	game._input(event)


func frames(count: int) -> void:
	for i in count:
		game._physics_process(1.0 / 60.0)


func capture(label: String) -> void:
	if OS.get_cmdline_user_args().has("--captures"):
		game.ui.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png("res://build/%s.png" % label) == OK, "captura " + label)


func run() -> void:
	time_limit = 180.0
	# Archivo con unos pasos de una persona. El resto lo completa la IA.
	Tape.folder = FOLDER
	var sim := Sim.new(4, 1, 9)
	var tape = Tape.begin(sim)
	for i in 400:
		var order := {"steer": 0.0, "throttle": 1.0}
		sim.step({0: order})
		tape.add(sim, {0: order})
	check(tape.save(FOLDER) != "" and Tape.saved(FOLDER).size() >= 1, "repetición guardada")
	game = load("res://replay/replay.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.effects.set_muted(true)
	game.focused = true
	check(game.file == Tape.saved(FOLDER)[-1], "abre la más reciente")
	await process_frame
	while not game.playback.ready:
		frames(1)
	var playback = game.playback
	check(game.phase == "racing" and game.notice.is_empty(), "empieza sola y sin avisos: " + game.notice)
	frames(60)
	check(playback.position() == 60, "1× avanza un paso por fotograma")
	key(KEY_3)
	frames(60)
	check(playback.position() == 180, "2× avanza dos")
	key(KEY_1)
	frames(41)
	check(playback.position() in [200, 201], "0,5× avanza medio: %d" % playback.position())
	key(KEY_SPACE)
	var at: int = playback.position()
	frames(30)
	check(game.phase == "paused" and playback.position() == at, "pausa")
	key(KEY_PERIOD)
	check(playback.position() == at + 1, "un paso adelante")
	key(KEY_RIGHT)
	check(playback.position() == at + 301, "cinco segundos adelante")
	click(game.Overlay.BAR.get_center())
	check(absi(playback.position() - playback.total / 2) <= 1 and game.phase == "paused", "clic en la línea de tiempo")
	for hero in 6:
		var r: Dictionary = playback.race.racers[hero]
		check(game.hero == hero and game.race.racers[0].character == r.character and game.race.racers[0].pos == r.pos, "vista del corredor %d" % hero)
		check(game.actors[r.character].visible, "modelo visible %d" % hero)
		key(KEY_D)
	await capture("repeticion")
	click(game.Overlay.row_rect(0).get_center())
	check(playback.race.rank_of(game.hero) == 1, "clic en el primero")
	pad(JOY_BUTTON_A)
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	check(game.phase == "racing" and game.speed == 1.0, "mando")
	var first: int = playback.finishes.find_key(playback.finishes.values().min())
	game.watch(first)
	game.seek(playback.finishes[first] - 5)
	frames(30)
	check(game.phase == "racing" and game.race.racers[0].finish > 0.0, "sigue tras la llegada")
	game.seek(playback.total - 3)
	frames(10)
	check(game.phase == "paused" and playback.position() == playback.total, "se detiene al final")
	check(not game.open_file("user://nada.rafaga") and game.notice.contains("nada") and game.playback == playback, "archivo ausente")
	game.queue_free()
	await create_timer(0.25).timeout
