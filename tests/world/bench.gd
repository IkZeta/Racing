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
	var image := Image.create(600, 960, false, Image.FORMAT_RGB8)
	for x in 600:
		for y in 960:
			var spot := Map.probe(Vector2(x - 300, 930 - y))
			var tint: Color = [Color("6fae4c"), Color("2f8fe0"), Color("f2541b"), Color("b9f5e2"), Color("75675f")][int(spot.x)]
			image.set_pixel(x, y, tint.lightened(clampf(spot.y / 60.0, 0.0, 0.5)))
	for leg in Map.SOUTH + Map.NORTH:
		var total := Map.length_of(leg[1])
		var s := 0.0
		while s < total:
			var p := Map.along(leg[1], s)
			image.fill_rect(Rect2i(int(p.x) + 299, 929 - int(p.y), 3, 3), Map.ROUTES[leg[0]].color)
			s += 5.0
	var connector: Vector2 = Map.NORTH[0][1][0]
	var end: Vector2 = Map.NORTH[1][1][0]
	for m in range(0,int(connector.distance_to(end)),5):
		var q := connector.move_toward(end,m)
		image.fill_rect(Rect2i(int(q.x)+299,929-int(q.y),3,3),Map.ROUTES.land.color)
	var route := Map.highway()
	for meter in ceili(Map.length_of(route)):
		var p := Map.along(route,meter)
		image.fill_rect(Rect2i(int(p.x)+298,928-int(p.y),5,5),Color("2b3c58"))
	for item in Map.items():
		image.fill_rect(Rect2i(int(item.at.x) + 298, 928 - int(item.at.y), 4, 4), {"orb": Color.YELLOW, "pad": Color.CYAN, "rock": Color.BLACK, "ring": Color.MAGENTA}[item.kind])
	image.save_png(path)
