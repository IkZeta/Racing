extends "res://tests/harness.gd"
# Recorrido de la carrera: calzada, bordes y campo de visión en puntos fijos.
# Con --captures guarda esas vistas en build/. Solo en el escritorio aislado de tests/windows.
const Map = preload("res://world/map.gd")
const Cup = preload("res://world/cup.gd")
# Sector y parte recorrida.
const VIEWS := [[1, 0.6], [2, 0.5], [5, 0.5], [6, 0.35], [7, 0.4], [8, 0.4], [9, 0.5], [10, 0.4], [13, 0.5], [14, 0.4],
	[15, 0.4], [16, 0.5], [17, 0.4], [18, 0.4], [19, 0.4], [22, 0.5], [23, 0.4]]


func view(game, label: String, at: Vector2, heading: float, state := {}) -> void:
	game.selected = 1
	game.restart("racing")
	var hero: Dictionary = game.race.racers[0]
	hero.merge({"pos": at, "heading": heading, "speed": 24.0, "y": Map.probe(at).y, "stage": 1}, true)
	hero.merge(state, true)
	game.update_view(0.0)
	for i in 30:
		game.clock += 1.0 / 60
		game.update_view(1.0 / 60)
	game.ui.queue_redraw()
	if OS.get_cmdline_user_args().has("--captures"):
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png("res://build/ruta_%s.png" % label) == OK, "captura " + label)


# La carrera va por asfalto y el terreno no asoma por encima.
func _surface(game) -> void:
	var ways := [Map.highway()] + Map.PAVED.map(func(line): return Map.rounded(line))
	var total := 0
	var paved := 0
	for line in Cup.legs:
		for s in range(0, int(Map.length_of(line)), 5):
			var p := Map.along(line, s)
			total += 1
			paved += int(ways.any(func(way): return Map.line_distance(way, p) < Map.PAVED_HALF))
	check(paved > total * 0.95, "la carrera va por asfalto: %d de %d puntos" % [paved, total])
	var samples := 0
	var low := {}
	var flood := -INF
	for i in Map.PAVED.size():
		var strip: Array = game.scenery.get_node("Paved%d" % i).mesh.surface_get_arrays(0)
		var corners: PackedVector3Array = strip[Mesh.ARRAY_VERTEX]
		var order: PackedInt32Array = strip[Mesh.ARRAY_INDEX]
		for t in range(0, order.size(), 3):
			var q := (corners[order[t]] + corners[order[t + 1]] + corners[order[t + 2]]) / 3.0
			var p := Vector2(q.x, -q.z)
			var ground := Map.probe(p, true)
			samples += 1
			if int(ground.x) == Map.WATER:
				var g := (p - Map.ORIGIN) / Map.CELL
				flood = maxf(flood, Map._pick(Map._top, int(g.y) * (Map.COLS + 1) + int(g.x), g.x - int(g.x), g.y - int(g.y)) - q.y)
			elif q.y < ground.y - 0.15: # Pliegues del arcén, sin efecto a la vista.
				var spot := "%d:%s" % [i, (p / 12.0).floor() * 12.0]
				low[spot] = maxf(low.get(spot, 0.0), ground.y - q.y)
	print("asfalto tapado: ", low, ", agua sobre el tablero: %.2f m" % flood)
	check(low.is_empty(), "%d zonas de asfalto tapadas de %d caras" % [low.size(), samples])


# El impulso abre el campo de visión, y el ajuste de cámara lo anula.
func _lens(game) -> void:
	var seen := []
	for zoom in [1, 0]:
		for boost in [0.0, 1.0]:
			game.settings.values.zoom = zoom
			game.restart("racing")
			game.race.racers[0].merge({"speed": 24.0, "boost": boost}, true)
			game.impulse_age = 9.0
			for i in 90:
				game.update_view(1.0 / 60)
			seen.append(game.camera.fov)
	game.settings.values.zoom = 1
	print("campo de visión: ", seen)
	check(absf(seen[0] - 64.0) < 1.0 and absf(seen[1] - seen[0] - 15.0) < 1.0, "el impulso abre la vista")
	check(absf(seen[3] - seen[2]) < 0.1, "sin zoom de impulso la vista no cambia")


func run() -> void:
	time_limit = 100.0
	change_scene_to_file("res://world/world.tscn")
	await scene_changed
	var game = current_scene
	game.set_physics_process(false)
	game.set_process_input(false)
	game.show_pad = false
	game.effects.set_muted(true)
	for i in 20:
		await process_frame
	_surface(game)
	_lens(game)
	for item in VIEWS:
		var line: Array = Cup.legs[item[0]]
		var s: float = Cup.lengths[item[0]] * item[1]
		var at := Map.along(line, s)
		await view(game, "%02d_%s" % [item[0], Cup.NAMES[item[0]].to_lower().replace(" ", "_")], at, Map.bearing(at, Map.along(line, s + 12.0)), {"gate": item[0]})
	unload_current_scene()
	await create_timer(0.35).timeout
