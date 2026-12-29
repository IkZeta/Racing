extends RefCounted
# Geometría del mundo abierto. Vector2(este, norte) en metros. Sin nodos ni estado
# de carrera: la comparten la simulación, los rivales, el terreno y el minimapa.
const Race = preload("res://race.gd")
const Affinity = preload("res://affinities.gd")

enum { LAND, WATER, LAVA, WIND, WALL }
const START := Vector2(0, 20)
const GOAL := Vector2(0, 880)
const GOAL_RADIUS := 15.0
const BOUNDS := Rect2(-296, -16, 592, 942)
const RIVER_HALF := 20.0
const LAVA_HALF := 18.0
const WIND_HALF := 10.0
const CAUSEWAY_HALF := 7.0
const WATER_Y := -0.5
const LAVA_Y := -0.4
const TUNNEL_Y := -2.4

# Ruta: nombre, quién puede usarla y color.
const ROUTES := {
	"land": {"name": "CARRETERA", "who": "todos", "color": Color("ffe6a8")},
	"water": {"name": "RÍO", "who": "los de agua", "color": Color("38b6ff")},
	"lava": {"name": "LAVA", "who": "los de fuego", "color": Color("ff5a26")},
	"wind": {"name": "VENDAVAL", "who": "los de viento", "color": Color("a9ffe0")},
	"wire": {"name": "CORRIENTE", "who": "los eléctricos", "color": Color("ffe72e")},
	"air": {"name": "CIELO", "who": "los voladores", "color": Color("f3f7ff")},
	"dig": {"name": "TÚNEL", "who": "los excavadores", "color": Color("c98249")},
}
const ZONE_ROUTE := ["land", "water", "lava", "wind", "dig"]

const RIVER := [Vector2(-70, 110), Vector2(-150, 200), Vector2(-215, 330), Vector2(-225, 480), Vector2(-175, 620), Vector2(-95, 730), Vector2(-60, 800)]
const LAVA_FLOW := [Vector2(80, 120), Vector2(150, 210), Vector2(205, 340), Vector2(200, 480), Vector2(175, 610), Vector2(110, 725), Vector2(60, 800)]
const CANYONS := [
	[Vector2(-10, 235), Vector2(-50, 290), Vector2(40, 370), Vector2(5, 435)],
	[Vector2(0, 500), Vector2(-45, 560), Vector2(45, 640), Vector2(0, 700)],
]
const CABLES := [
	[Vector2(45, 95), Vector2(115, 200), Vector2(120, 330), Vector2(50, 440)],
	[Vector2(-40, 490), Vector2(-120, 600), Vector2(-60, 730), Vector2(-15, 810)],
]
# Macizos: centro, radios y altura. Cierran el paso a pie.
const PEAKS := [
	[Vector2(0, 335), Vector2(105, 85), 34.0],
	[Vector2(0, 600), Vector2(105, 85), 34.0],
	[Vector2(255, 205), Vector2(38, 48), 52.0],
	[Vector2(-262, 690), Vector2(28, 40), 26.0],
]
# Crestas: extremos, media anchura y altura. El río y la lava las atraviesan.
const RIDGES := [
	[Vector2(-85, 560), Vector2(-310, 545), 11.0, 24.0],
	[Vector2(90, 320), Vector2(310, 300), 11.0, 24.0],
]
# Calzadas de piedra: cualquiera cruza por ellas el río o la lava.
const CAUSEWAYS := [
	[Vector2(-255, 465), Vector2(-190, 465)],
	[Vector2(172, 465), Vector2(232, 465)],
]

# Cada mitad va de un extremo a la plaza central, donde se puede cambiar de ruta.
const SOUTH := [
	["land", [Vector2(0, 20), Vector2(-32, 130), Vector2(-120, 255), Vector2(-150, 350), Vector2(-135, 430), Vector2(-50, 468)]],
	["land", [Vector2(0, 20), Vector2(-70, 65), Vector2(-150, 115), Vector2(-245, 270), Vector2(-268, 400), Vector2(-255, 465), Vector2(-185, 465), Vector2(-50, 468)]],
	["water", [Vector2(0, 20), Vector2(-70, 110), Vector2(-150, 200), Vector2(-212, 330), Vector2(-218, 440), Vector2(-185, 475), Vector2(-120, 475)]],
	["lava", [Vector2(0, 20), Vector2(80, 120), Vector2(150, 210), Vector2(203, 340), Vector2(200, 430), Vector2(165, 475), Vector2(110, 475)]],
	["wind", [Vector2(0, 20), Vector2(0, 170), Vector2(-10, 235), Vector2(-46, 292), Vector2(-5, 330), Vector2(35, 370), Vector2(5, 435), Vector2(0, 468)]],
	["wire", [Vector2(0, 20), Vector2(45, 95), Vector2(50, 440), Vector2(20, 468)]],
	["air", [Vector2(0, 20), Vector2(15, 215), Vector2(15, 335), Vector2(5, 468)]],
	["dig", [Vector2(0, 20), Vector2(20, 230), Vector2(10, 335), Vector2(5, 468)]],
]
const NORTH := [
	["land", [Vector2(60, 470), Vector2(135, 515), Vector2(132, 600), Vector2(82, 684), Vector2(35, 730), Vector2(0, 880)]],
	["land", [Vector2(150, 465), Vector2(242, 465), Vector2(250, 560), Vector2(225, 700), Vector2(140, 810), Vector2(0, 880)]],
	["water", [Vector2(-150, 480), Vector2(-218, 505), Vector2(-175, 620), Vector2(-97, 728), Vector2(-60, 800), Vector2(0, 880)]],
	["lava", [Vector2(140, 480), Vector2(194, 505), Vector2(175, 610), Vector2(110, 725), Vector2(60, 800), Vector2(0, 880)]],
	["wind", [Vector2(0, 500), Vector2(-42, 560), Vector2(0, 602), Vector2(42, 642), Vector2(0, 700), Vector2(0, 880)]],
	["wire", [Vector2(-40, 490), Vector2(-15, 810), Vector2(0, 880)]],
	["air", [Vector2(5, 490), Vector2(5, 600), Vector2(0, 880)]],
	["dig", [Vector2(5, 500), Vector2(5, 600), Vector2(0, 880)]],
]

static var _river := smooth(RIVER)
static var _lava := smooth(LAVA_FLOW)
static var _canyons := [smooth(CANYONS[0]), smooth(CANYONS[1])]
static var _wires := []


# Recorta las esquinas una vez, conservando los extremos.
static func smooth(points: Array) -> PackedVector2Array:
	var line := PackedVector2Array([points[0]])
	for i in points.size() - 1:
		if i > 0:
			line.append(points[i].lerp(points[i + 1], 0.25))
		if i < points.size() - 2:
			line.append(points[i].lerp(points[i + 1], 0.75))
	line.append(points[-1])
	return line


static func river() -> PackedVector2Array:
	return _river


static func lava() -> PackedVector2Array:
	return _lava


static func canyons() -> Array:
	return _canyons


static func line_distance(line: PackedVector2Array, p: Vector2) -> float:
	var best := INF
	for i in line.size() - 1:
		best = minf(best, p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])))
	return sqrt(best)


static func length_of(line) -> float:
	var total := 0.0
	for i in line.size() - 1:
		total += line[i].distance_to(line[i + 1])
	return total


static func world(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, -p.y)


static func direction(heading: float) -> Vector2:
	return Vector2(sin(heading), cos(heading))


static func bearing(from: Vector2, to: Vector2) -> float:
	return atan2(to.x - from.x, to.y - from.y)


static func on_causeway(p: Vector2) -> bool:
	return CAUSEWAYS.any(func(c): return absf(p.y - c[0].y) <= CAUSEWAY_HALF and p.x >= c[0].x and p.x <= c[1].x)


# Zona y altura del suelo. raw da el cauce sin agua ni calzadas, para la malla.
static func probe(p: Vector2, raw := false) -> Vector2:
	var channel := INF
	var fluid := LAND
	if p.x < 0.0:
		channel = line_distance(_river, p) - RIVER_HALF
		fluid = WATER
	else:
		channel = line_distance(_lava, p) - LAVA_HALF
		fluid = LAVA
	if channel < 0.0:
		if raw:
			return Vector2(fluid, -2.6 * smoothstep(0.0, 5.0, -channel))
		if on_causeway(p):
			return Vector2(LAND, 0.25)
		return Vector2(fluid, WATER_Y if fluid == WATER else LAVA_Y)
	if not raw and on_causeway(p):
		return Vector2(LAND, 0.25)
	var relief := 0.0
	var massif := -1
	for i in PEAKS.size():
		var peak: Array = PEAKS[i]
		var q: Vector2 = (p - peak[0]) / peak[1]
		var r := q.length()
		if r < 1.0:
			relief = maxf(relief, peak[2] * smoothstep(0.0, 0.42, 1.0 - r) * (0.92 + 0.08 * sin(p.x * 0.13) * sin(p.y * 0.11)))
			massif = i
	var ridge := false
	for item in RIDGES:
		var gap: float = p.distance_to(Geometry2D.get_closest_point_to_segment(p, item[0], item[1]))
		if gap < item[2]:
			ridge = true
			relief = maxf(relief, item[3] * smoothstep(0.0, 0.75, 1.0 - gap / item[2]) * smoothstep(0.0, 14.0, channel))
	if massif < 0 and not ridge:
		var calm := smoothstep(4.0, 30.0, channel) * smoothstep(40.0, 80.0, p.distance_to(GOAL)) * smoothstep(20.0, 60.0, p.distance_to(START))
		return Vector2(LAND, 1.1 * sin(p.x * 0.031) * sin(p.y * 0.027) * calm)
	if massif in [0, 1]:
		var canyon := line_distance(_canyons[massif], p)
		if canyon < WIND_HALF:
			return Vector2(WIND, 0.0)
		relief *= smoothstep(WIND_HALF, WIND_HALF + 13.0, canyon)
	return Vector2(WALL, relief)


static func zone(p: Vector2) -> int:
	return int(probe(p).x)


# La línea principal enlaza las dos mitades sin exigir puertas intermedias.
static func highway() -> PackedVector2Array:
	var controls: Array = SOUTH[0][1] + NORTH[0][1]
	# Redondear solo 12 m alrededor de cada esquina conserva la trazada de la IA.
	var line := PackedVector2Array([START])
	for i in range(1, controls.size()-1):
		var pivot: Vector2 = controls[i]
		var a := pivot.move_toward(controls[i-1], 12.0)
		var b := pivot.move_toward(controls[i+1], 12.0)
		for j in 9:
			var u := j / 8.0
			line.append(a.lerp(pivot,u).lerp(pivot.lerp(b,u),u))
	line.append(GOAL)
	return line


# Rutas abiertas a una especie. El segundo tipo de la forma adulta añade las suyas.
static func routes_for(character: int, stage: int) -> Array:
	var kinds := Affinity.types(Race.ELEMENTS[character], character, maxi(stage, 1))
	var travel: String = Race.travel_kind(character)
	var open := ["land"]
	if Affinity.WATER in kinds:
		open.append("water")
	if Affinity.FIRE in kinds:
		open.append("lava")
	if Affinity.WIND in kinds:
		open.append("wind")
	if Affinity.ELECTRIC in kinds:
		open.append("wire")
	if travel in ["air", "dig"]:
		open.append(travel)
	return open


# Cables elevados: puntos cada 20 m, por encima del relieve cercano.
static func wires() -> Array:
	if _wires.is_empty():
		for cable in CABLES:
			var curve := smooth(cable)
			var total := length_of(curve)
			var count := ceili(total / 20.0)
			var spots := PackedVector2Array()
			for i in count + 1:
				spots.append(along(curve, total * i / count))
			var floors := []
			for p in spots:
				floors.append(maxf(0.0, probe(p).y))
			var line := PackedVector3Array()
			for i in spots.size():
				var top: float = floors[i]
				for k in range(maxi(0, i - 1), mini(floors.size(), i + 2)):
					top = maxf(top, floors[k])
				line.append(Vector3(spots[i].x, top + (4.0 if i in [0, spots.size() - 1] else 7.0), spots[i].y))
			_wires.append(line)
	return _wires


static func along(line, s: float) -> Vector2:
	for i in line.size() - 1:
		var step: float = line[i].distance_to(line[i + 1])
		if s <= step:
			return line[i].lerp(line[i + 1], s / step)
		s -= step
	return line[-1]


# Punto del cable (este, altura, norte) a una distancia del principio, medida en planta.
static func wire_point(index: int, s: float) -> Vector3:
	var line: PackedVector3Array = wires()[index]
	for i in line.size() - 1:
		var step := Vector2(line[i].x, line[i].z).distance_to(Vector2(line[i + 1].x, line[i + 1].z))
		if s <= step:
			return line[i].lerp(line[i + 1], maxf(0.0, s) / step)
		s -= step
	return line[-1]


static func wire_length(index: int) -> float:
	var flat := PackedVector2Array()
	for p in wires()[index]:
		flat.append(Vector2(p.x, p.z))
	return length_of(flat)


# Cable más próximo en planta: índice, distancia al cable y posición a lo largo.
static func nearest_wire(p: Vector2) -> Dictionary:
	var best := {"index": -1, "gap": INF, "s": 0.0}
	for index in wires().size():
		var line: PackedVector3Array = wires()[index]
		var s := 0.0
		for i in line.size() - 1:
			var a := Vector2(line[i].x, line[i].z)
			var b := Vector2(line[i + 1].x, line[i + 1].z)
			var near := Geometry2D.get_closest_point_to_segment(p, a, b)
			if near.distance_to(p) < best.gap:
				best = {"index": index, "gap": near.distance_to(p), "s": s + a.distance_to(near)}
			s += a.distance_to(b)
	return best


# Objetos del mundo. Los aros solo sirven en vuelo.
static func items() -> Array:
	var list := []
	for leg in SOUTH + NORTH:
		var kind: String = leg[0]
		if kind in ["wire", "dig"]:
			continue
		var line: Array = leg[1]
		var total := length_of(line)
		if kind == "air":
			var peak: Vector2 = line[2] if line[1].y < 300 else line[1]
			list.append({"kind": "ring", "at": peak, "y": 42.0})
			continue
		var s := 60.0
		var n := 0
		while s < total - 30.0:
			var at := along(line, s)
			var ahead := (along(line, s + 2.0) - at).normalized()
			var side := Vector2(ahead.y, -ahead.x)
			var type: String = ["orb", "pad", "orb", "rock"][n % 4] if kind == "land" else ["orb", "orb", "pad"][n % 3]
			var spot: Vector2 = at + side * [0.0, 2.5, -2.5][n % 3]
			var here := zone(spot)
			if here != WALL and (type != "rock" or here == LAND):
				list.append({"kind": type, "at": spot, "y": probe(spot).y, "heading": atan2(ahead.x, ahead.y)})
			s += 42.0
			n += 1
	return list
