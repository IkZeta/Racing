extends "res://tests/harness.gd"

var game

func key(code, down := true, echo := false):
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = down
	ev.echo = echo
	game._unhandled_key_input(ev)

func button(code, down := true):
	var ev := InputEventJoypadButton.new()
	ev.button_index = code
	ev.pressed = down
	game._input(ev)

func axis(code, value):
	var ev := InputEventJoypadMotion.new()
	ev.axis = code
	ev.axis_value = value
	game._input(ev)

func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.effects.set_muted(true)
	check(game.difficulty == game.Race.Ai.NORMAL, "normal por defecto")
	key(KEY_Q)
	key(KEY_Q, false)
	check(game.difficulty == game.Race.Ai.EASY, "Q baja la dificultad")
	button(JOY_BUTTON_LEFT_SHOULDER)
	button(JOY_BUTTON_LEFT_SHOULDER, false)
	check(game.difficulty == game.Race.Ai.HARD, "LB recorre los tres niveles")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(1010, 90)
	game._input(click)
	check(game.difficulty == game.Race.Ai.NORMAL, "selección con ratón")
	key(KEY_E)
	key(KEY_E, false)
	axis(JOY_AXIS_LEFT_X, 0.8)
	axis(JOY_AXIS_LEFT_X, 0.9)
	check(game.selected == 1 and game.show_pad, "selección única por inclinación")
	axis(JOY_AXIS_LEFT_X, 0.0)
	button(JOY_BUTTON_DPAD_LEFT)
	button(JOY_BUTTON_DPAD_LEFT, false)
	check(game.selected == 0, "cruceta")
	button(JOY_BUTTON_A)
	button(JOY_BUTTON_A, false)
	game._physics_process(0.25)
	check(game.race.difficulty == game.Race.Ai.HARD, "la carrera conserva la dificultad al cambiar de personaje")
	var remaining = game.pending
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	game.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	key(KEY_ESCAPE)
	game._physics_process(1.0)
	check(game.phase == "paused" and game.pending == remaining, "cuenta congelada sin foco")
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(game.phase == "paused", "volver a la ventana no reanuda")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE, false)
	check(not game.show_pad and game.phase == "count" and game.pending == remaining, "Esc continúa la cuenta")
	for i in 166:
		game._physics_process(1.0 / 60)
	check(game.phase == "racing", "iniciar con A")
	axis(JOY_AXIS_LEFT_X, -0.6)
	axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	var cmd = game.command()
	check(is_equal_approx(cmd.steer, -0.5) and cmd.throttle == 1.0, "dirección y aceleración")
	axis(JOY_AXIS_TRIGGER_LEFT, 0.8)
	check(game.command().throttle == 0, "freno prioritario")
	for code in game.PAD_ACTIONS:
		button(code)
		var action = game.PAD_ACTIONS[code]
		check(game.command().get(action, false), action)
		button(code)
		check(not game.command().has(action), "sin repetición de " + action)
		button(code, false)
	key(KEY_SPACE)
	key(KEY_W)
	game.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	var elapsed = game.race.elapsed
	game._physics_process(1.0)
	check(game.phase == "paused" and game.race.elapsed == elapsed, "carrera congelada")
	game.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	key(KEY_ESCAPE)
	key(KEY_ESCAPE, false)
	key(KEY_SPACE, true, true)
	cmd = game.command()
	check(game.phase == "racing" and cmd.steer == 0 and cmd.throttle == 0 and not cmd.has("jump"), "sin entradas pendientes")
	game.race.racers[0].stun = 0.01
	button(JOY_BUTTON_X)
	key(KEY_E)
	game._physics_process(1.0 / 60)
	check(game.message != "Sin objetivo vulnerable" and game.presses.is_empty(), "sin ataque ni aviso durante aturdimiento")
	button(JOY_BUTTON_X)
	key(KEY_E, true, true)
	cmd = game.command()
	check(not cmd.has("attack") and not cmd.has("evolve"), "sin acciones diferidas")
	button(JOY_BUTTON_X, false)
	button(JOY_BUTTON_X)
	key(KEY_F)
	check(game.command().attack and not game.command().has("attack"), "flancos simultáneos se consumen una sola vez")
	button(JOY_BUTTON_START)
	button(JOY_BUTTON_START, false)
	check(game.phase == "paused", "Start pausa")
	button(JOY_BUTTON_START)
	button(JOY_BUTTON_START, false)
	check(game.phase == "racing", "Start reanuda")
	button(JOY_BUTTON_BACK)
	check(game.phase == "count", "Back repite")
	game.phase = "results"
	button(JOY_BUTTON_A)
	check(game.phase == "count", "A repite desde resultados")
	game.restart("racing")
	key(KEY_W)
	key(KEY_D)
	cmd = game.command()
	check(cmd.throttle == 1 and cmd.steer == 1, "teclado después de usar el mando")
	key(KEY_S)
	check(game.command().throttle == 0, "S frena con W pulsada")
	key(KEY_W, false)
	key(KEY_S, false)
	key(KEY_D, false)
	cmd = game.command()
	check(cmd.steer == 0 and cmd.throttle == 0, "soltar dirección y acelerador")
	game.queue_free()
	await create_timer(0.25).timeout
