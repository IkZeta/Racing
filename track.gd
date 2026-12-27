extends Node3D


const LENGTH: = 800
const UP: = Vector3.UP
const WHITE: = Color("fff7dd")
const CORAL: = Color("ff5236")
const NAVY: = Color("203957")
const SAND: = Color("ffcf71")
const MINT: = Color("61f5dd")
const MEADOW: = Color("99cf4a")
const WOOD: = Color("aa633e")

var _rng: = RandomNumberGenerator.new()
var _path: = Curve3D.new()
var _v: = PackedVector3Array()
var _n: = PackedVector3Array()
var _c: = PackedColorArray()
var _clouds: MeshInstance3D
var _material: = StandardMaterial3D.new()

static func zone_at(s: float) -> String:
	var distance := fposmod(s, LENGTH)
	if distance < 200 or distance >= 720:
		return "coast"
	if distance < 380:
		return "cherry"
	if distance < 560:
		return "cave"
	return "volcano"

func _init() -> void :
	_path.bake_interval = 0.4
	for i in range(801):
		var a: = i * TAU / LENGTH
		var x: = 113 * cos(a) + 6 * cos(3 * a) - 2 * cos(5 * a) + 4 * sin(2 * a) - 2 * sin(4 * a)
		var z: = -115 * sin(a) + 7 * (cos(4 * a) - 1) + 6 * sin(3 * a)
		var y: = 4 * (1 - cos(3 * a)) + 2 * (1 - cos(6 * a)) + 3 * sin(a) * sin(a)
		_path.add_point(Vector3(x, y, z))
	var ratio: = LENGTH / _path.get_baked_length()
	for i in range(801):
		_path.set_point_position(i, _path.get_point_position(i) * ratio)

func _center(s: float) -> Vector3:
	return _path.sample_baked(fposmod(s, LENGTH) * _path.get_baked_length() / LENGTH)

func _right(s: float) -> Vector3:
	return (_center(s + 0.7) - _center(s - 0.7)).cross(UP).normalized()

func pos(s: float, lane: float = 0.0) -> Vector3:
	return _center(s) + lane * _right(s)

func _rand(a: float, b: float) -> float:
	return _rng.randf_range(a, b)

func _tri(a: Vector3, b: Vector3, c: Vector3, col: Color, out: = UP) -> void :
	var normal: = (c - a).cross(b - a).normalized()
	_v.append(a)
	if normal.dot(out) < 0:
		_v.append(c)
		_v.append(b)
		normal = - normal
	else:
		_v.append(b)
		_v.append(c)
	for i in 3:
		_n.append(normal)
		_c.append(col)

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, out: = UP) -> void :
	_tri(a, b, c, col, out)
	_tri(a, c, d, col, out)

func _finish(label: String) -> MeshInstance3D:
	var arrays: = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _v
	arrays[Mesh.ARRAY_NORMAL] = _n
	arrays[Mesh.ARRAY_COLOR] = _c
	var m: = MeshInstance3D.new()
	m.mesh = ArrayMesh.new()
	m.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	m.material_override = _material
	m.name = label
	add_child(m)
	_v = PackedVector3Array()
	_n = PackedVector3Array()
	_c = PackedColorArray()
	return m

func _pole(a: Vector3, b: Vector3, r: float, t: float, col: Color, count: = 6) -> void :
	var dir: = (b - a).normalized()
	var x: = dir.cross(Vector3.RIGHT if absf(dir.x) < 0.85 else Vector3.FORWARD).normalized()
	var z: = x.cross(dir)
	var prev: = x
	for i in range(1, count + 1):
		var angle: = TAU * i / count
		var next: = x * cos(angle) + z * sin(angle)
		_tri(a + r * prev, a + r * next, b + t * next, col, prev + next)
		if t > 0.0:
			_tri(a + r * prev, b + t * next, b + t * prev, col, prev + next)
			_tri(b, b + t * prev, b + t * next, col, dir)
		prev = next

func _puff(p: Vector3, r: Vector3, col: Color, count: = 6) -> void :
	var last: = Vector3.RIGHT * r
	for i in range(1, count + 1):
		var a: = TAU * i / count
		var edge: = Vector3(cos(a), 0, sin(a)) * r
		var top: = UP * r.y
		var mid: = edge * 0.68 + top * 0.7
		var prev: = last * 0.68 + top * 0.7
		_tri(p - top * 0.75, p + last, p + edge, col, last + edge - top)
		_quad(p + last, p + edge, p + mid, p + prev, col, last + edge)
		_tri(p + mid, p + prev, p + top, col, top)
		last = edge

func _stripe(s: float, d: float, l: float, r: float, col: Color, h: = 0.0) -> void :
	var y: = UP * h
	_quad(pos(s, l) + y, pos(s, r) + y, pos(s + d, r) + y, pos(s + d, l) + y, col)

func _road() -> void :
	for i in range(0, LENGTH, 2):
		var zone := zone_at(i)
		var verge := MEADOW
		var road := Color("434f68")
		match zone:
			"cherry":
				verge = Color("ef9cb6")
				road = Color("644e68")
			"cave":
				verge = Color("463878")
				road = Color("292b54")
			"volcano":
				verge = Color("613745")
				road = Color("453338")
		var p: = pos(i)
		var q: = pos(i + 2)
		var u: = _right(i)
		var v: = _right(i + 2)
		_quad(p - 6 * u, p + 6 * u, q + 6 * v, q - 6 * v, road)
		for side in [-1, 1]:
			var a: Vector3 = side * u
			var b: Vector3 = side * v
			_quad(p + 6 * a, p + 6.6 * a, q + 6.6 * b, q + 6 * b, WHITE if i % 4 == 0 else CORAL)
			_quad(p + 6.6 * a, p + 11 * a, q + 11 * b, q + 6.6 * b, verge)
			_quad(p + 11 * a, p + 15 * a - UP * 0.8, q + 15 * b - UP * 0.8, q + 11 * b, verge.darkened(0.18))
			_stripe(i, 2, side * 5.58, side * 5.75, WHITE, 0.015)
			if i % 6 == 2:
				_stripe(i, 2, side * 2.85, side * 2.95, Color("bcc8ce"), 0.014)
		var p1: = p + 15 * u - UP * 0.8
		var q1: = q + 15 * v - UP * 0.8
		var p2: = p1 + 3 * u
		var q2: = q1 + 3 * v
		p2.y = -7
		q2.y = -7
		_quad(p1, p2, q2, q1, Color("8d7568").darkened(_rand(0, 0.1)), u)
		_quad(p2, p2 + 5 * u - 2 * UP, q2 + 5 * v - 2 * UP, q2, SAND)
		_tri(p - 15 * u - UP * 0.8, Vector3(0, 4, 0), q - 15 * v - UP * 0.8, Color("70b756"))
		if i % 4 == 0:
			for side in [1, -1]:
				if side == -1 and i % 100 > 32:
					continue
				var post: = pos(i, side * 7.2)
				var end: = pos(i + 4, side * 7.2)
				_pole(post - UP * 0.15, post + UP, 0.13, 0.11, WOOD, 4)
				_pole(post + UP * 0.73, end + UP * 0.73, 0.1, 0.1, WHITE, 5)
				_pole(post + UP * 0.39, end + UP * 0.39, 0.075, 0.075, WHITE, 4)
	for i in 20:
		for j in 3:
			_stripe(j * 0.6 - 0.9, 0.6, i * 0.6 - 6, i * 0.6 - 5.4, WHITE if (i + j) % 2 == 0 else NAVY, 0.03)
	for side in [-1, 1]:
		var edge: = pos(0, 6.85 * side)
		_pole(edge, edge + UP * 8, 0.42, 0.29, NAVY)
		_pole(edge + UP * 0.3, edge + UP * 3.2, 0.46, 0.42, CORAL)
		_pole(edge + UP * 3.2, edge + UP * 3.45, 0.43, 0.43, WHITE)
		_pole(edge + UP * 6.8, edge + UP * 8 - 2.0 * side * _right(0), 0.26, 0.26, MINT)
	_pole(pos(0, -7.3) + 8 * UP, pos(0, 7.3) + 8 * UP, 0.44, 0.44, CORAL, 8)
	for i in 22:
		var x: = -6.6 + i * 0.6
		_tri(pos(0, x) + 7.7 * UP, pos(0, x + 0.6) + 7.7 * UP, pos(0, x + 0.3) + 7.0 * UP, [WHITE, MINT, SAND][i % 3], Vector3.BACK)
	for turn in [49, 202, 430, 597, 751]:
		for i in 3:
			_marker(turn + i * 6)

func _marker(s: float) -> void :
	var base: = pos(s, 8.35)
	var outward: = _right(s).rotated(UP, 0.65)
	var face: = outward.cross(UP)
	var center: = base + 2.25 * UP
	_pole(base, center, 0.086, 0.086, WHITE, 5)
	for i in 2:
		var x: = outward * (1.12 - 0.09 * i)
		var y: = UP * (0.78 - 0.09 * i)
		_quad(center - x - y, center + x - y, center + x + y, center - x + y, WHITE if i == 0 else NAVY, face)
		center += face * 0.025
	for i in [-1, 1]:
		var nose: Vector3 = center + outward * (0.4 * i - 0.45)
		for j in [-1, 1]:
			var tail: Vector3 = nose + outward * 0.53 + UP * j * 0.59
			_quad(nose, nose + outward * 0.44, tail + outward * 0.44, tail, SAND, face)

func _tree(p: Vector3, h: float, pink: = false) -> void :
	var col: = Color("fd8196") if pink else Color("4aaf50")
	var high: = Color("ffbfd4") if pink else Color("a4dd40")
	_pole(p - UP, p + UP * h * 0.8, h * 0.065, h * 0.033, WOOD, 7)
	for i in 3:
		var a: = TAU * i / 3 + 0.5
		var b: = p + Vector3(cos(a) * 0.25, 0.64, sin(a) * 0.25) * h
		_pole(p + UP * 0.33 * h, b, h * 0.04, h * 0.02, WOOD, 5)
		_puff(b, Vector3(0.31, 0.29, 0.31) * h, col.lerp(high, _rand(0, 0.52)), 8)
	_puff(p + UP * h * 0.86, Vector3(0.4, 0.34, 0.4) * h, col.lerp(high, 0.74), 8)

func _tower(p: Vector3) -> void :
	for i in 6:
		_pole(p + UP * i * 3, p + UP * (i + 1) * 3, 3.8 - i * 0.3, 3.5 - i * 0.3, CORAL if i % 2 else WHITE, 12)
	_pole(p + 18 * UP, p + 19 * UP, 3.2, 3.2, NAVY, 12)
	_pole(p + 19 * UP, p + 22 * UP, 1.9, 1.9, Color("ffe16d"), 12)
	_pole(p + 22 * UP, p + 25 * UP, 3, 0, CORAL, 12)
	_pole(p + 24 * UP, p + 27 * UP, 0.15, 0.15, NAVY)

func _mill(p: Vector3, face: Vector3) -> void :
	_pole(p - 3 * UP, p + 10 * UP, 3.7, 1.9, WHITE, 10)
	_pole(p + 10 * UP, p + 14 * UP, 2.8, 0, CORAL, 10)
	var hub: = p + 10 * UP + 3.4 * face
	_pole(p + 10 * UP, hub + face * 0.4, 0.6, 0.6, WOOD)
	for j in 4:
		var axis: = UP.rotated(face, 0.5 + j * PI / 2)
		var tip: = hub + axis * 7.4
		var side: = axis.cross(face)
		_pole(hub, tip, 0.12, 0.08, WOOD, 5)
		var inner: = hub + axis * 2
		_quad(inner, tip, tip + side * 1.6, inner + side * 0.83, WHITE, face)
		_quad(inner, tip, tip + side * 1.6, inner + side * 0.83, WHITE, - face)

func _land() -> void :
	for i in range(0, LENGTH, 7):
		var zone := zone_at(i)
		if zone == "cherry":
			for side in [-1, 1]:
				_tree(pos(i, side * _rand(9, 11)), _rand(8, 13), true)
				for j in 18:
					var petal := pos(i + _rand(0, 7), side * _rand(1, 8)) + UP * _rand(0.12, 6)
					var axis := Vector3.RIGHT.rotated(UP, _rand(0, TAU)) * 0.09
					_tri(petal - axis, petal + axis, petal + UP * 0.12, Color("ffd8ec"), _right(i).cross(UP))
			continue
		if zone != "coast":
			continue
		if i % 56 < 40:
			_tree(pos(i, -_rand(10.3, 12.7)), _rand(4.0, 8.0))
		if i > 120 and i < 200:
			_tree(pos(i, 11.8), _rand(4, 7))
		for side in [-1, 1]:
			var p: = pos(i + _rand(0, 4), side * _rand(8.5, 10.8))
			_puff(p, Vector3(1.7, 1.3, 1.9) * _rand(0.5, 1.5), Color("589d39"))
			_puff(p + Vector3(0.6, 0.4, 0.7), Vector3(1, 1, 1), Color("95cf42"))
			for j in 5:
				var fl: = pos(i + _rand(0, 7), side * _rand(6.78, 8.2))
				_puff(fl + 0.11 * UP, Vector3(0.13, 0.22, 0.13), [SAND, WHITE, CORAL][j % 3], 4)
	for i in range(0, LENGTH, 21):
		var p: = pos(i, - _rand(28, 52))

		if _path.get_closest_point(p).distance_to(p) < 26.0:
			continue
		_puff(p - UP * 4, Vector3(17, _rand(9, 24), 17), Color("559c68"), 8)
		if i % 3 == 0:
			_puff(p + UP * 2, Vector3(15, 9, 15), Color("97c942"), 7)
	for i in [138, 175]:
		_mill(pos(i, -18), _right(i))
	for i in [68, 735]:
		var p: = pos(i, 32)
		p.y = -8
		_pole(p, p + UP * 9, 17, 11, Color("987768"), 9)
		_pole(p + UP * 9, p + UP * 10, 11, 10, MEADOW, 9)
		_tower(p + 10 * UP)
		_tree(p + Vector3(5, 10, 3), 5.0)

# Bake the tunnel in cross sections so the roof follows both slope and bend.
func _cave() -> void:
	var previous: Array[Vector3] = []
	for s in range(380, 561, 5):
		var ring: Array[Vector3] = []
		var center := pos(s)
		var right := _right(s)
		for j in 9:
			var angle := PI * j / 8.0
			var offset := right * cos(angle) * 11.5 + UP * sin(angle) * 12.5
			var point := center + offset * _rand(0.94, 1.08) - UP
			ring.append(point)
			if not previous.is_empty() and j > 0:
				var rock := Color("342953").lerp(Color("51448a"), _rand(0, 1))
				_quad(previous[j - 1], previous[j], point, ring[j - 1], rock, -offset)
		previous = ring
		if s % 10 == 0:
			_puff(center + UP * 13, Vector3(12, 4, 8), Color("48426b"), 8)
			for side in [-1, 1]:
				_puff(center + right * 13 * side + UP * 3, Vector3(5, 10, 7), Color("544673"), 7)
	_finish("CrystalTunnel")
	for s in range(380, 560, 6):
		for side in [-1, 1]:
			var base := pos(s, side * 8.9) - UP * 0.3
			for i in 3:
				var axis := UP * _rand(2, 6) + _right(s) * (i - 1) * 1.4
				var tint: Color = [Color("56e8ff"), Color("aa7cff"), Color("458cf6")][i]
				_pole(base, base + axis * 0.72, 0.57, 0.42, tint, 5)
				_pole(base + axis * 0.72, base + axis, 0.42, 0, tint.lightened(0.45), 5)
			var roof := pos(s, side * 4.5) + UP * 12
			_pole(roof, roof - UP * _rand(3, 5), 0.9, 0, Color("6dc5ff"), 5)
	_finish("Prisms")

func _volcanoes() -> void:
	for s in range(560, 720, 4):
		for side in [-1, 1]:
			var base := pos(s, side * _rand(9.8, 12))
			_pole(base - UP * 2, base + UP * _rand(0.6, 4.0), 2.2, 1.6, Color("392c42"))
			_stripe(s, 4, side * 7.5, side * 8.9, Color("ff4815"), 0.08)
			_stripe(s, 4, side * 7.9, side * 8.3, Color("ffc038"), 0.1)
	for s in [574, 640, 703]:
		var base := pos(s, 56)
		base.y = -10
		var height := _rand(42, 60)
		var peak := base + UP * height
		_pole(base, peak, 34, 8, Color("562e40"), 14)
		_pole(peak, peak + UP * 2, 8.2, 7, Color("ff5917"), 14)
		for j in 12:
			var radial := Vector3.RIGHT.rotated(UP, j * TAU / 12)
			var start := peak + radial * 8
			var end := base + radial * 34
			_pole(start, start.lerp(end, _rand(0.3, 0.95)), 1.5, 0.15, Color("ff811f"))
			var ember := peak + radial * _rand(1, 8) + UP * _rand(3, 18)
			_puff(ember, Vector3(0.7, 1.4, 0.7), SAND, 4)
		for j in 5:
			var smoke := peak + UP * (10 + j * 7) + Vector3.RIGHT * j * j
			_puff(smoke, Vector3.ONE * (5 + j * 2), Color("60506a").lightened(j * 0.09), 7)
	_finish("Calderas")

func _sea() -> void :
	var a: = Vector3(730, -8.6, 730)
	var b: = Vector3(-730, -8.6, 730)
	_quad(a, b, Vector3(-730, -8.6, -730), Vector3(730, -8.6, -730), Color("069fbb"))
	for i in 560:
		var p: = pos(_rand(0, 800), _rand(17, 140))
		p.y = -8.56
		var d: = Vector3.RIGHT * _rand(0.7, 5.4)
		var e: = Vector3.FORWARD * _rand(0.2, 0.64)
		_quad(p - d, p + e, p + d, p - e, MINT if i % 3 else WHITE)
	for i in range(0, 800, 37):
		var p: = pos(i, _rand(51, 103))
		p.y = -8.54
		_pole(p, p + UP, 3.8, 4.7, WOOD, 8)
		_pole(p, p + UP * 11, 0.13, 0.11, WHITE)
		var side: = (_right(i) + Vector3.FORWARD * 0.35).normalized().cross(UP)
		for j in [-1, 1]:
			var end: Vector3 = side * j
			var foot: = p + UP * 1.7
			_tri(foot, foot + UP * 8, foot + end * 4, WHITE, _right(i) * j)
			_tri(foot, foot + UP * 8, foot + end * 4, WHITE, - _right(i) * j)
			_tri(foot, foot + end * 4, foot + end * 2 - UP * 0.6, CORAL, _right(i) * j)
	for i in 22:
		var angle: = TAU * i / 22
		var p: = Vector3(cos(angle), 0, sin(angle)) * _rand(290, 400)
		p.y = -10
		var h: = _rand(24, 92)
		_pole(p, p + UP * h, 55, 18, Color("23738a"), 8)
		_pole(p + UP * h, p + UP * (h + 9), 18, 6, Color("8fc795"), 8)
		_pole(p + Vector3(39, 0, 9), p + Vector3(39, h * 0.5, 9), 34, 11, Color("328795"), 7)

func build() -> void :
	_rng.seed = 733
	_material.vertex_color_use_as_albedo = true
	_material.vertex_color_is_srgb = true
	_material.roughness = 0.9
	_road()
	_finish("Road")
	_sea()
	_finish("Lagoon").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_land()
	_finish("Groves")
	_cave()
	_volcanoes()
	for i in 48:
		var angle: = TAU * i / 48
		var p: = Vector3(cos(angle), 0, sin(angle)) * _rand(145, 355)
		p.y = _rand(49, 109)
		for j in 5:
			var offset: = Vector3(8 * j, 0, 0).rotated(UP, - angle + PI * 0.5)
			_puff(p + offset, Vector3(15, _rand(6, 16), 15), Color("fffefd"), 7)
	_clouds = _finish("Cumulus")
	_clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _process(delta: float) -> void :
	if _clouds:
		_clouds.rotate_y(delta * 0.006)
