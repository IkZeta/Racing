extends SceneTree
# Tiempo de cada ruta completa por especie, carreras de rivales y mapa. Uso:
# godot --headless --audio-driver Dummy --quit-after 5 --script tests/world/bench.gd -- PARTE ...
const Sim = preload("res://world/sim.gd")
const Map = preload("res://world/map.gd")


# Fuerza una ruta en cada mitad y devuelve el corredor al terminar.
static func forced(character: int, south: int, north: int, limit := 120.0) -> Dictionary:
	var sim := Sim.new(character, 2)
	var r: Dictionary = sim.racers[0]
	sim.racers = [r]
	r.brain.route = Map.SOUTH[south][0]
	r.brain.line = Map.SOUTH[south][1]
	r.brain.next = 1
	var crossed := false
	var rescues := 0
	while r.finish == 0.0 and sim.elapsed < limit:
		sim.step()
		for event in sim.events:
			rescues += int(event.kind == "rescue")
		if r.brain.half == 1 and not crossed:
			crossed = true
			r.brain.route = Map.NORTH[north][0]
			r.brain.line = Map.NORTH[north][1]
			r.brain.next = 0
	r.rescues = rescues
	return r


# Partes independientes, para lanzarlas a la vez: map RUTA, routes A B, races NIVEL CARRERAS.
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	match args[0]:
		"map": _paint(args[1])
		"routes": _routes(int(args[1]), int(args[2]))
		"races": _races(int(args[1]), int(args[2]))
	quit()


func _routes(first: int, last: int) -> void:
	for character in range(first, last):
		var line := "%2d " % character
		for k in Map.SOUTH.size():
			if Map.SOUTH[k][0] in Map.routes_for(character, 1):
				var r := forced(character, k, k)
				line += " %s%d %.1f%s %s" % [Map.SOUTH[k][0], k, r.finish, "" if r.rescues == 0 else " RESCATES %d" % r.rescues, r.pos.round() if r.finish == 0.0 else ""]
		print(line)


func _races(level: int, count: int) -> void:
	var wins := {}
	var spread := []
	var used := {}
	var start := Time.get_ticks_msec()
	var ticks := 0
	for n in count:
		var sim := Sim.new(n, level, n + 1)
		while sim.elapsed < 90.0 and sim.racers.any(func(r): return r.finish == 0.0):
			sim.step()
			ticks += 1
		var times := sim.racers.map(func(r): return r.finish)
		spread.append("%.0f-%.0f" % [times.min(), times.max()])
		for i in 12:
			var r: Dictionary = sim.racers[i]
			if r.finish == 0.0:
				print("SIN LLEGAR semilla %d especie %d %s %s modo '%s' y %.1f aire %.2f velocidad %.1f" % [n + 1, r.character, r.brain.route, r.pos, r.mode, r.y, r.breath, r.speed], r.brain)
			if sim.rank_of(i) == 1:
				wins[sim.racers[i].character] = wins.get(sim.racers[i].character, 0) + 1
			for key in sim.racers[i].used:
				used[key] = used.get(key, 0) + 1
	print("nivel ", level, " victorias ", wins, " tiempos ", spread, " rutas ", used,
		" ms/paso %.2f" % (float(Time.get_ticks_msec() - start) / ticks))


func _paint(path: String) -> void:
	var size := Vector2(Map.COLS, Map.ROWS) * Map.CELL
	var image := Image.create(int(size.x), int(size.y), false, Image.FORMAT_RGB8)
	var mark := func(p: Vector2, width: int, tint: Color) -> void:
		image.fill_rect(Rect2i(int(p.x - Map.ORIGIN.x) - width / 2, int(size.y - p.y + Map.ORIGIN.y) - width / 2, width, width), tint)
	for x in int(size.x):
		for y in int(size.y):
			var p := Map.ORIGIN + Vector2(x, size.y - 1 - y)
			var spot := Map.probe(p)
			var tint: Color = [Color("6fae4c"), Color("2f8fe0"), Color("f2541b"), Color("b9f5e2"), Color("75675f")][int(spot.x)]
			if int(spot.x) == Map.WATER:
				tint = tint.lerp(Color("5fd6e8"), smoothstep(-26.0, 0.0, Map.shore(p)))
			else:
				# Sombreado del relieve con luz del noroeste.
				var slope := spot.y - Map.probe(p + Vector2(3, -3)).y
				tint = tint.lightened(clampf(spot.y / 170.0, 0.0, 0.6)) * clampf(1.0 - slope * 0.09, 0.55, 1.3)
			image.set_pixel(x, y, tint)
	for line in Map.wires():
		for k in line.size() - 1:
			for m in 20:
				var q: Vector3 = line[k].lerp(line[k + 1], m / 20.0)
				mark.call(Vector2(q.x, q.z), 2, Color("fff04a"))
	for leg in Map.SOUTH + Map.NORTH:
		for s in range(0, int(Map.length_of(leg[1])), 5):
			mark.call(Map.along(leg[1], s), 3, Map.ROUTES[leg[0]].color)
	for s in int(Map.NORTH[0][1][0].distance_to(Map.NORTH[1][1][0])) / 5:
		mark.call(Map.NORTH[0][1][0].move_toward(Map.NORTH[1][1][0], s * 5.0), 3, Map.ROUTES.land.color)
	var route := Map.highway()
	for meter in ceili(Map.length_of(route)):
		mark.call(Map.along(route, meter), 5, Color("2b3c58"))
	for item in Map.items():
		mark.call(item.at, 4, {"orb": Color.YELLOW, "pad": Color.CYAN, "rock": Color.BLACK, "ring": Color.MAGENTA}[item.kind])
	for item in Map.solids():
		mark.call(item.at, 8, {"house": Color("e8623f"), "mill": Color.WHITE, "lighthouse": Color("d9152b")}[item.kind])
	image.save_png(path)
