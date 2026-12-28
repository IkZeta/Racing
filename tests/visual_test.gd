extends "res://tests/harness.gd"
# Comparador visual sin pantalla: escenas repetibles, modalidades y medida de diferencias.
const Shots = preload("res://tests/visual/shots.gd")
const Diff = preload("res://tests/visual/diff.gd")
var game


func take(label: String) -> Dictionary:
	Shots.prepare(game, label)
	for tick in Shots.TICKS:
		Shots.advance(game, label, tick + 1)
	return Shots.measure(game, label)


func same(a: Dictionary, b: Dictionary, message: String) -> void:
	for key in a:
		check(a[key] == b[key], "%s, %s: %s y %s" % [message, key, a[key], b[key]])


func check_shots() -> void:
	var seen := {}
	for label in Shots.SHOTS:
		var data := take(label)
		seen[label] = data
		check(data.modalidad == Shots.MODES.get(label, ""), "%s en su modalidad: «%s»" % [label, data.modalidad])
		check(data.metros == snappedf(Shots.SHOTS[label].at, 0.001), label + " en su punto del circuito")
		check(data.visible > 0.95 and data.pantalla[3] > 60, "%s con el corredor en pantalla: %s" % [label, data.pantalla])
		check(data.rivales >= 6, "%s con rivales a la vista: %d" % [label, data.rivales])
	check(seen.impulso.fov > seen.carrera.fov + 3.0, "el impulso se captura con el campo abierto")
	check(seen.vuelo.corredor[1] > seen.carrera.corredor[1], "vuelo por encima de la pista")
	# El orden y lo ocurrido antes no cambian una escena.
	for label in ["cable", "carrera", "surf"]:
		same(take(label), seen[label], label + " sale igual al repetirla")
	game.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	same(take("impulso"), seen.impulso, "perder el foco no la cambia")


func check_diff() -> void:
	var a := Image.create(40, 20, false, Image.FORMAT_RGB8)
	a.fill(Color8(100, 100, 100))
	var b := a.duplicate() as Image
	check(Diff.images(a, b).distintos == 0.0, "imágenes iguales")
	b.fill_rect(Rect2i(0, 0, 10, 20), Color8(160, 100, 100))
	b.fill_rect(Rect2i(20, 0, 10, 20), Color8(105, 100, 100))
	var seen: Dictionary = Diff.images(a, b)
	check(is_equal_approx(seen.distintos, 25.0), "un cuarto distinto y lo imperceptible fuera: %s" % seen.distintos)
	check(is_equal_approx(seen.media, 65.0 / 12.0), "diferencia media: %s" % seen.media)
	check(seen.mapa.get_pixel(2, 2).r > 0.5 and seen.mapa.get_pixel(22, 2).r < 0.2, "mapa en rojo donde cambia")
	check(Diff.sheet(a, b, seen.mapa).get_size() == Vector2i(40, 60), "lámina con las tres partes")
	check(Diff.images(a, Image.create(20, 20, false, Image.FORMAT_RGB8)).is_empty(), "tamaños distintos rechazados")
	var data := take("carrera")
	check(Diff.mismatch(data, data.duplicate()) == "", "escenas equivalentes")
	for change in [{"ancho": 1920}, {"semilla": 3}, {"metros": 5.0}, {"modalidad": "air"}]:
		check(Diff.mismatch(data, data.merged(change, true)) != "", "no comparable: %s" % change)


func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.effects.set_muted(true)
	check_shots()
	check_diff()
	game.queue_free()
	await create_timer(0.25).timeout
