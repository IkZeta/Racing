extends "res://tests/harness.gd"
# Selector de la isla. Inyecta clics en píxeles de ventana, antes del estiramiento.
const Menu = preload("res://world/runner_menu.gd")
const Hud = preload("res://hud.gd")
const Map = preload("res://world/map.gd")
var game
var paints := {}


# Lee las etiquetas que se mandan al HUD sin depender de una captura ni de los GLB.
class Readout extends "res://hud.gd":
	var pages := []

	func _draw():
		pages.clear()
		for id in NAMES.size():
			pages.append({"labels": [], "faces": []})
			Menu._selection(self, id)

	func text_at(_x, _y, value, _px, _color = WHITE, _font = BOLD, _border = 0):
		pages.back().labels.append(value)

	func portrait(p, _at := Vector2.ZERO, _size := 1.0):
		pages.back().faces.append(Vector2i(p.character, p.stage))


func profiles() -> void:
	var readout := Readout.new()
	readout.game = game
	root.add_child(readout)
	await process_frame
	await process_frame
	check(readout.pages.size() == 12, "una ficha por corredor")
	for id in readout.pages.size():
		var page: Dictionary = readout.pages[id]
		var labels: Array = page.labels
		check(page.faces == [Vector2i(id, 0), Vector2i(id, 1), Vector2i(id, 2)], "tres retratos de " + Hud.NAMES[id])
		for stage in 3:
			check(Hud.FORMS[stage].capitalize() in labels and game.ui.type_label(id, stage) in labels, "forma y afinidad %d / %d" % [id, stage])
		for route in Map.ROUTES:
			var label: String = Map.ROUTES[route].name.capitalize()
			var open: bool = route in Map.routes_for(id, 1)
			var later: bool = route in Map.routes_for(id, 2) and not open
			check((label in labels) == open and (("+ " + label) in labels) == later, "%s / %s" % [Hud.NAMES[id], label])
	readout.queue_free()


func key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	root.push_input(ev)
	ev.pressed = false
	root.push_input(ev)


func button(code: JoyButton) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = code
	ev.pressed = true
	root.push_input(ev)
	ev.pressed = false
	root.push_input(ev)


func axis(code: JoyAxis, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = code
	ev.axis_value = value
	root.push_input(ev)


func click(point: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = point * Vector2(root.size) / Vector2(1280, 720)
	ev.pressed = true
	root.push_input(ev, false)
	ev.pressed = false
	root.push_input(ev, false)


func draw() -> void:
	for i in 3:
		game.ui.queue_redraw()
		await process_frame


func grid(resolution: Vector2i) -> void:
	root.size = resolution
	await draw()
	var bounds := Rect2(Vector2.ZERO, Vector2(resolution))
	var stretch := root.get_final_transform()
	check(stretch * game.ui.size == bounds.size, "lienzo ajustado a %s" % resolution)
	var areas := [Menu.DETAILS, Menu.START, Menu.LEVELS, Menu.MAP_BUTTON, Menu.EXIT]
	for id in 12:
		var rect := Menu.card(id)
		areas.append(rect.grow(6))
		click(rect.get_center())
		check(game.selected == id and game.race.racers[0].character == id, "clic en %s a %s" % [Hud.NAMES[id], resolution])
		await draw()
		check(game.ui._pieces.selection.key == id, "la ficha sigue a " + Hud.NAMES[id])
	for rect in areas:
		check(bounds.encloses(stretch * rect), "área visible a %s" % resolution)
		for other in areas:
			check(rect == other or not rect.intersects(other), "sin solape entre %s y %s" % [rect, other])
	click(Menu.card(0).end + Vector2(5, 5))
	check(game.selected == 11 and game.phase == "title", "el hueco no selecciona")
	print("12 tarjetas y clics a ", resolution)


func start_check(device: String) -> void:
	var hero: Dictionary = game.race.racers[0]
	check(game.phase == "count" and game.pending == 3.0, device + " inicia la cuenta completa")
	check(hero.character == 5 and hero.stage == 1 and game.race.difficulty == 2, device + " sale con Chispa juvenil en difícil")
	await draw()
	for id in paints:
		check(not game.ui._pieces[id].node.visible, device + " oculta " + id)
	game.restart("title")
	await draw()
	check(game.selected == 5 and game.ui._pieces.selection.node.visible, "al volver se conserva la selección")


func run() -> void:
	change_scene_to_file("res://world/world.tscn")
	await scene_changed
	game = current_scene
	game.set_physics_process(false)
	game.focused = true
	game.effects.set_muted(true)
	await profiles()
	await draw()
	for id in ["roster", "selection", "menu_bar"]:
		paints[id] = 0
		game.ui._pieces[id].node.draw.connect(func(): paints[id] += 1)
	await draw()
	check(paints.values().max() == 0, "no se repinta el menú en reposo")
	key(KEY_UP)
	await draw()
	check(game.selected == 8 and paints.selection == 1 and paints.roster == 0, "subir solo repinta la ficha y el marco")
	key(KEY_LEFT)
	check(game.selected == 11, "volver por la misma fila")
	button(JOY_BUTTON_DPAD_RIGHT)
	button(JOY_BUTTON_DPAD_DOWN)
	check(game.selected == 0 and game.show_pad, "cruceta en dos ejes")
	axis(JOY_AXIS_LEFT_Y, 0.9)
	axis(JOY_AXIS_LEFT_X, 0.85)
	axis(JOY_AXIS_LEFT_Y, 0.0)
	axis(JOY_AXIS_LEFT_X, 0.92)
	check(game.selected == 4, "una selección por inclinación, también en diagonal")
	axis(JOY_AXIS_LEFT_X, 0.0)
	axis(JOY_AXIS_LEFT_X, 0.8)
	axis(JOY_AXIS_LEFT_X, 0.0)
	button(JOY_BUTTON_RIGHT_SHOULDER)
	button(JOY_BUTTON_A)
	await start_check("mando")

	for resolution in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		await grid(resolution)
		click(Menu.level(0).get_center())
		check(game.difficulty == 0, "clic en fácil")
		click(Menu.level(2).get_center())
		click(Menu.card(5).get_center())
		click(Menu.MAP_BUTTON.get_center())
		await draw()
		check(game.show_map and not game.ui._pieces.roster.node.visible, "el mapa sustituye a la rejilla")
		click(Menu.card(0).get_center())
		check(game.selected == 5, "las tarjetas ocultas no capturan clics")
		click(Menu.PREVIOUS.get_center())
		click(Menu.PREVIOUS.get_center())
		check(game.selected == 3, "la vista del mapa también permite recorrer las filas")
		key(KEY_RIGHT)
		button(JOY_BUTTON_DPAD_RIGHT)
		check(game.selected == 5, "cambiar de corredor en el mapa con teclado y mando")
		click(Menu.EXIT.get_center())
		check(not game.show_map, "volver con ratón")
		click(Menu.START.get_center())
		await start_check("ratón")

	button(JOY_BUTTON_Y)
	check(game.show_map, "mapa con mando")
	button(JOY_BUTTON_B)
	check(not game.show_map, "volver con mando")
	key(KEY_TAB)
	check(game.show_map, "mapa con teclado")
	key(KEY_ESCAPE)
	key(KEY_W)
	key(KEY_A)
	check(game.selected == 0 and not game.show_map, "volver y navegar con WASD")
	key(KEY_DOWN)
	key(KEY_RIGHT)
	key(KEY_ENTER)
	await start_check("teclado")
	unload_current_scene()
	await create_timer(0.35).timeout
