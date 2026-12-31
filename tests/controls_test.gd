extends "res://tests/harness.gd"
const Controls = preload("res://controls.gd")
const FOLDER := "user://pruebas_controles"
const FILE := FOLDER + "/controles.json"
var game


func key(code: int, down := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code as Key
	event.pressed = down
	game._unhandled_key_input(event)


func tap(code: int) -> void:
	key(code)
	key(code, false)


func button(code: int, down := true) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = code as JoyButton
	event.pressed = down
	game._input(event)


func press(code: int) -> void:
	button(code)
	button(code, false)


func axis(code: int, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = code as JoyAxis
	event.axis_value = value
	game._input(event)


func click(x: float, y: float) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = Vector2(x, y)
	game._input(event)


func write(text: String) -> void:
	var file := FileAccess.open(FILE, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func clean() -> void:
	for file in ["controles.json", "controles.json.tmp"]:
		if FileAccess.file_exists(FOLDER + "/" + file):
			DirAccess.remove_absolute(FOLDER + "/" + file)


func run() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	clean()
	Controls.path = FILE
	check_maps()
	check_files()
	clean()
	game = load("res://world/world.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.effects.set_muted(true)
	check_keyboard_menu()
	check_pad_menu()
	check_race()
	check_labels()
	game.queue_free()
	await create_timer(0.25).timeout
	clean()
	DirAccess.remove_absolute(FOLDER)


func check_maps() -> void:
	var c = Controls.new()
	for device in Controls.DEVICES:
		check(not Controls._parse(device, JSON.parse_string(JSON.stringify(Controls.DEFAULTS[device]))).is_empty(),
			device + ": los valores originales son válidos")
	check(c.assign("teclado", "jump", KEY_J) == "" and c.maps.teclado.jump == [KEY_J], "tecla libre")
	check(c.assign("teclado", "dash", KEY_F) == "attack" and c.maps.teclado.dash == [KEY_F]
		and c.maps.teclado.attack == [KEY_SHIFT], "tecla ocupada: se intercambian")
	check(c.assign("teclado", "block", KEY_UP) == "run" and c.maps.teclado.run == [KEY_W], "la otra acción conserva su segunda tecla")
	check(c.assign("teclado", "left", KEY_LEFT) == "" and c.maps.teclado.left == [KEY_LEFT], "elegir su propia alternativa")
	for code in Controls.RESERVED.teclado:
		check(c.assign("teclado", "jump", code) == "" and c.maps.teclado.jump == [KEY_J], "tecla reservada %d" % code)
	check(c.maps.mando == Controls.DEFAULTS.mando, "el mando no cambia al tocar el teclado")
	check(Controls.DEFAULTS.teclado.jump == [KEY_SPACE], "los valores originales quedan intactos")
	var again = Controls.new()
	again.load_saved()
	check(again.maps == c.maps, "se guarda y se recupera")
	# Asignaciones al azar: nunca se repite un código ni queda una acción vacía.
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 400:
		c.assign("mando", Controls.ACTIONS[rng.randi() % 9], rng.randi_range(0, 14) if i % 2 else Controls.AXIS + rng.randi_range(0, 11))
		check(not Controls._parse("mando", JSON.parse_string(JSON.stringify(c.maps.mando))).is_empty(), "mapa válido tras %d cambios" % i)
	c.restore_defaults()
	again.load_saved()
	check(again.maps == Controls.DEFAULTS, "restaurar también se guarda")


func check_files() -> void:
	var c = Controls.new()
	c.assign("mando", "jump", JOY_BUTTON_B)
	var good := FileAccess.get_file_as_string(FILE)
	for text in ["", "{", "[]", "null", "{\"version\": 9}", good.replace("\"version\": 1", "\"version\": 2")]:
		write(text)
		c.load_saved()
		check(c.maps == Controls.DEFAULTS, "archivo no válido: %s" % text.left(20))
	for change in [["87", "\"W\""], ["87", "87.5"], ["87", "-3"], ["87", "4194305"], ["87", "83"], ["\"teclado\"", "\"teclas\""], ["87", "1e300"]]:
		check(good.contains(change[0]), "preparar " + change[0])
		write(good.replace(change[0], change[1]))
		c.load_saved()
		check(c.maps.teclado == Controls.DEFAULTS.teclado and c.maps.mando.jump == [JOY_BUTTON_B],
			"teclado dañado con %s, mando conservado" % change[1])


func check_keyboard_menu() -> void:
	tap(KEY_O)
	check(game.controls_menu.visible, "O abre los controles")
	tap(KEY_RIGHT)
	tap(KEY_LEFT)
	check(game.selected == 0 and game.controls_menu.column == 0, "el menú de fondo no recibe las teclas")
	for i in 4:
		tap(KEY_DOWN)
	tap(KEY_ENTER)
	check(game.controls_menu.capturing and game.phase == "title", "Enter escucha la nueva tecla")
	tap(KEY_R)
	check(game.controls_menu.capturing and game.controls.maps.teclado.jump == [KEY_SPACE], "una tecla reservada sigue escuchando")
	tap(KEY_ESCAPE)
	check(game.controls_menu.visible and not game.controls_menu.capturing, "Esc cancela sin cerrar")
	tap(KEY_ENTER)
	tap(KEY_J)
	check(game.controls.maps.teclado.jump == [KEY_J], "nueva tecla de salto")
	click(600, 172 + 40 * 7 + 20)
	check(game.controls_menu.capturing and game.controls_menu.row == 7, "selección con ratón")
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(not game.controls_menu.capturing, "cambiar de ventana cancela")
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	tap(KEY_ENTER)
	tap(KEY_J)
	check(game.controls.maps.teclado.evolve == [KEY_J] and game.controls.maps.teclado.jump == [KEY_E], "intercambio desde el menú")
	tap(KEY_ESCAPE)
	check(not game.controls_menu.visible and game.phase == "title", "Esc vuelve al inicio sin salir del juego")


func check_pad_menu() -> void:
	press(JOY_BUTTON_BACK)
	check(game.controls_menu.visible and game.controls_menu.column == 1, "BACK abre la columna del mando")
	axis(JOY_AXIS_LEFT_Y, 0.9)
	axis(JOY_AXIS_LEFT_Y, 1.0)
	check(game.controls_menu.row == 0, "un stick ya inclinado no mueve al abrir")
	axis(JOY_AXIS_LEFT_Y, 0.0)
	for i in 5:
		axis(JOY_AXIS_LEFT_Y, 0.9)
		axis(JOY_AXIS_LEFT_Y, 0.0)
	check(game.controls_menu.row == 5, "el stick recorre las filas")
	axis(JOY_AXIS_TRIGGER_LEFT, 0.9)
	press(JOY_BUTTON_A)
	axis(JOY_AXIS_TRIGGER_LEFT, 0.95)
	check(game.controls_menu.capturing, "un gatillo ya pulsado no se asigna solo")
	axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	axis(JOY_AXIS_TRIGGER_LEFT, 0.9)
	axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	check(not game.controls_menu.capturing and game.controls.action_of("mando", Controls.axis_code(JOY_AXIS_TRIGGER_LEFT, 1.0)) == "dash"
		and game.controls.maps.mando.brake == [JOY_BUTTON_RIGHT_SHOULDER], "impulso en LT, freno en RB")
	press(JOY_BUTTON_B)
	check(not game.controls_menu.visible, "B cierra")


func check_race() -> void:
	# Teclado: E salta, J evoluciona. Mando: LT impulsa, RB frena.
	game.restart("racing")
	key(KEY_SPACE)
	check(not game.command().has("jump"), "la tecla antigua ya no salta")
	key(KEY_E)
	key(KEY_J)
	var cmd: Dictionary = game.command()
	check(cmd.get("jump", false) and cmd.get("evolve", false), "las nuevas funcionan en carrera")
	axis(JOY_AXIS_TRIGGER_LEFT, 0.4)
	check(not game.command().has("dash"), "medio gatillo no impulsa")
	axis(JOY_AXIS_TRIGGER_LEFT, 0.8)
	check(game.command().get("dash", false), "el gatillo impulsa")
	axis(JOY_AXIS_TRIGGER_LEFT, 0.9)
	check(not game.command().has("dash"), "una sola vez mientras se mantiene")
	axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	check(game.command().throttle == 1.0, "acelera con RT")
	button(JOY_BUTTON_RIGHT_SHOULDER)
	check(game.command().throttle == 0.0, "frena con RB")
	button(JOY_BUTTON_RIGHT_SHOULDER, false)
	# Acelerar con un botón y girar con el otro stick.
	game.controls.assign("mando", "run", JOY_BUTTON_B)
	game.controls.assign("mando", "left", Controls.axis_code(JOY_AXIS_RIGHT_X, -1.0))
	game.controls.assign("mando", "right", Controls.axis_code(JOY_AXIS_RIGHT_X, 1.0))
	axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	button(JOY_BUTTON_B)
	axis(JOY_AXIS_LEFT_X, 1.0)
	axis(JOY_AXIS_RIGHT_X, -0.6)
	cmd = game.command()
	check(cmd.throttle == 1.0 and is_equal_approx(cmd.steer, -0.5), "acelerador en B y giro en el stick derecho")
	game.restart("title")
	button(JOY_BUTTON_B, false)
	axis(JOY_AXIS_LEFT_X, 0.0)
	axis(JOY_AXIS_RIGHT_X, 0.0)
	button(JOY_BUTTON_B)
	press(JOY_BUTTON_A)
	check(game.phase == "count" and game.command().throttle == 1.0, "se puede preparar la salida con el nuevo acelerador")
	game.restart("title")


func check_labels() -> void:
	check(game.controls.label("jump", false) == "E" and game.controls.label("dash", true) == "LT", "rótulos nuevos")
	check(game.controls.steer_label(true) == "STICK 2" and game.controls.steer_label(false) == "A / D", "rótulo de giro")
	for device in Controls.DEVICES:
		for action in Controls.ACTIONS:
			for code in Controls.DEFAULTS[device][action]:
				var label := Controls.code_name(device, code)
				check(label != "" and Array(label.split("")).all(func(c): return c in "←→↑↓" or game.ui.BOLD.has_char(c.unicode_at(0)) and game.ui.SPEED.has_char(c.unicode_at(0))), "se puede leer " + label)
	check(game.ui.fit("RETROCESO", 15, 50) < 15 and game.ui.fit("C", 15, 50) == 15, "los nombres largos caben en su placa")
	tap(KEY_O)
	click(700, 172 + 40 * 9 + 20)
	check(game.controls.maps == Controls.DEFAULTS and game.controls_menu.visible, "restaurar desde el menú")
	click(700, 172 + 40 * 10 + 20)
	check(not game.controls_menu.visible, "volver con el ratón")
