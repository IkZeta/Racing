extends Node3D


const Race = preload("res://race.gd")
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
var _pattern: ImageTexture
var _foliage := preload("res://foliage.gd").new()
var _balloons: MeshInstance3D
var _petals: MeshInstance3D
var _sparks: MeshInstance3D
var _current: ShaderMaterial
var _surf: ShaderMaterial
var _buoys: MeshInstance3D
const LandscapeReflection = preload("res://landscape_reflection.gd")
var _weather := 0.0
var _mirror: LandscapeReflection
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

func sea_pos(s: float, lane: float) -> Vector3:
	return pos(s, lane) - UP * Race.sea_drop(s)


func floor_pos(s: float, lane: float) -> Vector3:
	return pos(s, lane) + UP * Race.floor_offset(s, lane)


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

func _finish(label: String, uv := PackedVector2Array()) -> MeshInstance3D:
	var arrays: = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _v
	if not uv.is_empty():
		arrays[Mesh.ARRAY_TEX_UV] = uv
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

func _asphalt() -> void:
	# La carretera permanece abierta de extremo a extremo.
	for i in range(0, LENGTH, 2):
		var tint := Color("344255",0.91)
		match zone_at(i):
			"cherry": tint = Color("493953", 0.91)
			"cave": tint = Color("292b54", 0.0)
			"volcano": tint = Color("453338", 0.0)
		_quad(pos(i,-6), pos(i,6), pos(i+2,6), pos(i+2,-6), tint)
	var surface := _finish("Asphalt")
	# Textura de ruido repetible para el asfalto, la vegetación, el agua y las nubes.
	var generator := RandomNumberGenerator.new()
	generator.seed = 539
	var data := PackedByteArray()
	data.resize(128 * 128)
	for i in data.size():
		data[i] = generator.randi() & 255
	var noise := Image.create_from_data(128, 128, false, Image.FORMAT_R8, data)
	noise.generate_mipmaps()
	var wet := ShaderMaterial.new()
	wet.shader = Shader.new()
	wet.shader.code = """
shader_type spatial;
render_mode specular_disabled;
uniform sampler2D pattern : repeat_enable, filter_linear_mipmap;
uniform sampler2D landscape : filter_linear, repeat_disable;
uniform float reflection_weight = 0.0;
varying vec2 ground;
void vertex() {
	ground = VERTEX.xz;
}
float sample_field(vec2 p) {
	return texture(pattern, p / 128.0).r;
}
void fragment() {
	float grain = sample_field(ground * 26.0);
	float chips = sample_field(ground * 4.1);
	float field = sample_field(ground * 0.44) * 0.7 + sample_field(ground * 1.24) * 0.22 + chips * 0.08;
	float pool = smoothstep(0.426, 0.555, field) * COLOR.a;
	vec3 base = COLOR.rgb * (0.61 + 0.19 * grain + 0.13 * chips + 0.16 * field);
	vec2 mirror_uv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y);
	mirror_uv += vec2(chips - 0.5, grain - 0.5) * vec2(0.009, 0.012);
	vec3 reflected = texture(landscape, mirror_uv).rgb;
	vec3 sky = mix(vec3(0.24,0.61,0.86), reflected, reflection_weight);
	float grazing = 1.0 - clamp(dot(VIEW, NORMAL), 0.0, 1.0);
	float sheen = (pool * 0.88 + 0.12 * COLOR.a) * (0.69 + grazing * 0.31);
	base *= 1.0 - 0.38 * smoothstep(0.335,0.46,field) * COLOR.a;
	ALBEDO = base * (1.0 - sheen) + sky * sheen * 0.27;
	EMISSION = sky * sheen * 0.72;
	ROUGHNESS = 0.9;
}
"""
	_pattern = ImageTexture.create_from_image(noise)
	wet.set_shader_parameter("pattern", _pattern)
	surface.material_override = wet

func _flower_banks() -> void:
	var patches := RandomNumberGenerator.new()
	patches.seed = 316
	for i in range(-80, 380):
		var cherry := i >= 200
		for side in [-1, 1]:
			if (side == 1 and i >= 60 and i < 196) or (side == -1 and i >= 216 and i < 360):
				continue
			var edge := 6.72
			var axis := _right(i)
			var forward := UP.cross(axis)
			var hue := Color("91386c") if cherry else Color("1b6951")
			var tips := Color("ffd2dc") if cherry else Color("d3f754")
			for band in 3:
				var lane := edge + band * 0.79 + patches.randf_range(0.0,0.65)
				var root := pos(i, side * lane) - UP * 0.045
				for j in 9:
					var foot := root + forward * patches.randf_range(-0.54,0.54)
					var tip := foot + UP * patches.randf_range(0.17,0.55) + axis * patches.randf_range(-0.23,0.23)
					var tint := hue.lerp(tips,patches.randf_range(0.3,1.0))
					var blade := axis.rotated(UP,patches.randf_range(-1.3,1.3))*patches.randf_range(0.04,0.094)
					_tri(foot - blade,foot + blade,tip,tint,-forward)
					for k in range(_v.size()-3,_v.size()):
						if _v[k] != tip:
							_c[k] = hue
							_c[k].a = 0.0
					if j == 0 and patches.randf() < 0.27:
						_puff(tip, Vector3(0.115,0.084,0.115), WHITE if i % 3 else SAND, 4)
	var banks := _finish("FlowerBanks")
	banks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_paint(banks, """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D pattern : repeat_enable, filter_linear_mipmap;
varying vec2 world;
void vertex() {
	world = VERTEX.xz;
	float wind = sin(world.x*0.61+world.y*0.92+TIME*2.7);
	VERTEX.xz += vec2(0.064,0.047)*wind*COLOR.a;
}
void fragment() {
	float patches = texture(pattern,world*0.0045).r;
	NORMAL = (VIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz;
	ALBEDO = COLOR.rgb * (0.48 + 0.42*patches);
	EMISSION = COLOR.rgb * (0.075+0.12*COLOR.a);
}
""")

func _road() -> void :
	for i in range(0, LENGTH, 2):
		var zone := zone_at(i)
		var verge := MEADOW
		var curb := Color("108ca1")
		var trim := WHITE
		var rail := WHITE
		match zone:
			"cherry":
				verge = Color("ef9cb6")
				curb = Color("d13862")
				trim = Color("ffdbad")
				rail = Color("cf4145")
			"cave":
				verge = Color("463878")
				curb = Color("794acb")
				trim = Color("69efff")
				rail = Color("2c2364")
			"volcano":
				verge = Color("613745")
				curb = Color("ad2918")
				trim = Color("ffbc45")
				rail = Color("3b263c")
		var p: = pos(i)
		var q: = pos(i + 2)
		var u: = _right(i)
		var v: = _right(i + 2)
		var lagoon := i >= 60 and i < 196
		var fork := i >= 216 and i < 360
		for side in [-1, 1]:
			var a: Vector3 = side * u
			var b: Vector3 = side * v
			if fork and side == -1:
				_stripe(i, 2, -5.83, -5.57, Color("ffd889"), 0.02)
				continue
			if lagoon and side == 1:
				_stripe(i, 2, 5.57, 5.83, MINT, 0.02)
				if i % 12 == 0:
					_stripe(i, 2, 2.85, 2.95, WHITE, 0.017)
				continue
			_quad(p + 6 * a, p + 6.6 * a, q + 6.6 * b, q + 6 * b, trim if i % 4 == 0 else curb)
			_quad(p + 6.6 * a, p + 11 * a, q + 11 * b, q + 6.6 * b, verge)
			_quad(p + 11 * a, p + 15 * a - UP * 0.8, q + 15 * b - UP * 0.8, q + 11 * b, verge.darkened(0.18))
			_stripe(i, 2, side * 5.58, side * 5.75, trim, 0.015)
			if i % 6 == 2:
				_stripe(i, 2, side * 2.85, side * 2.95, Color("bcc8ce"), 0.014)
		var p1 := p + 15 * u - UP * 0.8
		var q1 := q + 15 * v - UP * 0.8
		if lagoon:
			p1 = sea_pos(i, Race.right_edge(i) + 10.0)
			q1 = sea_pos(i + 2, Race.right_edge(i + 2) + 10.0)
		var p2: = p1 + 3 * u
		var q2: = q1 + 3 * v
		p2.y = -7
		q2.y = -7
		_quad(p1, p2, q2, q1, Color("8d7568").darkened(_rand(0, 0.1)), u)
		_quad(p2, p2 + 5 * u - 2 * UP, q2 + 5 * v - 2 * UP, q2, SAND)
		if fork:
			_tri(floor_pos(i, -25), Vector3(0, 4, 0), floor_pos(i + 2, -25), Color("70b756"))
		else:
			_tri(p - 15 * u - UP * 0.8, Vector3(0, 4, 0), q - 15 * v - UP * 0.8, Color("70b756"))
		if not lagoon and i % 4 == 0:
			for side in [1, -1]:
				if side == -1 and (fork or i % 100 > 32):
					continue
				var post: = pos(i, side * 7.2)
				var end: = pos(i + 4, side * 7.2)
				_pole(post - UP * 0.15, post + UP, 0.13, 0.11, WOOD, 4)
				_pole(post + UP * 0.73, end + UP * 0.73, 0.1, 0.1, rail, 5)
				_pole(post + UP * 0.39, end + UP * 0.39, 0.075, 0.075, rail, 4)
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
		_crown(b, Vector3(0.31, 0.29, 0.31) * h, col.lerp(high, _rand(0, 0.52)))
	_crown(p + UP * h * 0.86, Vector3(0.4, 0.34, 0.4) * h, col.lerp(high, 0.74))


func _crown(center: Vector3, radii: Vector3, tint: Color) -> void:
	var start := _v.size()
	_foliage.crown(center, radii, tint)
	_puff(center, radii * 0.94, tint, 9)
	for i in 5:
		var angle := TAU * i / 5 + center.x
		var sprig := Vector3(cos(angle) * 0.76, 0.2 * sin(angle * 2.0), sin(angle) * 0.76)
		_puff(center + sprig * radii, radii * 0.42, tint.lerp(WHITE, 0.08), 5)
	# Funde las ramas en un solo volumen conservando pequeñas sombras locales.
	for i in range(start, _v.size()):
		var radial := (_v[i] - center).normalized()
		_n[i] = _n[i].lerp(radial, 0.78).normalized()
		_c[i] = _c[i].darkened(clampf(0.13 - radial.y * 0.21, 0.0, 0.34))


func _tower(p: Vector3) -> void :
	for i in 6:
		_pole(p + UP * i * 3, p + UP * (i + 1) * 3, 3.8 - i * 0.3, 3.5 - i * 0.3, CORAL if i % 2 else WHITE, 12)
	_pole(p + 18 * UP, p + 19 * UP, 3.2, 3.2, NAVY, 12)
	_pole(p + 19 * UP, p + 22 * UP, 1.9, 1.9, Color("ffe16d"), 12)
	_pole(p + 22 * UP, p + 25 * UP, 3, 0, CORAL, 12)
	_pole(p + 24 * UP, p + 27 * UP, 0.15, 0.15, NAVY)
	for i in 10:
		var rail := Vector3.RIGHT.rotated(UP, i * TAU / 10)
		var next := rail.rotated(UP, TAU / 10)
		var foot := p + rail * 3 + UP * 19
		_pole(foot, foot + UP, 0.075, 0.075, NAVY, 4)
		_pole(foot + UP, p + next * 3 + UP * 20, 0.08, 0.08, NAVY, 4)
		var post := p + rail * 1.92 + UP * 19
		_pole(post, post + UP * 3, 0.1, 0.1, NAVY, 4)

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
				if side == -1 and i >= 216 and i < 360:
					continue
				_tree(pos(i, side * _rand(9, 11)), _rand(8, 13), true)
			continue
		if zone != "coast":
			continue
		if i % 56 < 40:
			_tree(pos(i, -_rand(10.3, 12.7)), _rand(4.0, 8.0))
		if i >= 196 and i < 200:
			_tree(pos(i, 11.8), _rand(4, 7))
		for side in [-1, 1]:
			if side == 1 and i >= 56 and i < 196:
				continue
			var p: = pos(i + _rand(0, 4), side * _rand(10.3 if i >= 77 and i < 182 else 8.5, 10.8))
			_puff(p, Vector3(1.7, 1.3, 1.9) * _rand(0.5, 1.5), Color("589d39"))
			_puff(p + Vector3(0.6, 0.4, 0.7), Vector3(1, 1, 1), Color("95cf42"))
			for j in 5:
				var fl: = pos(i + _rand(0, 7), side * _rand(6.78, 8.2))
				if i >= 77 and i < 182:
					fl += side * _right(i) * 2.4
				_puff(fl + 0.11 * UP, Vector3(0.13, 0.22, 0.13), [SAND, WHITE, CORAL][j % 3], 4)
	for i in range(0, LENGTH, 21):
		var p: = pos(i, - _rand(48 if i >= 196 and i < 380 else 28, 55))

		if _path.get_closest_point(p).distance_to(p) < 26.0:
			continue
		_puff(p - UP * 4, Vector3(17, _rand(9, 24), 17), Color("559c68"), 8)
		if i % 3 == 0:
			_puff(p + UP * 2, Vector3(15, 9, 15), Color("97c942"), 7)
	for i in [138, 175]:
		_mill(pos(i, -18), _right(i))
	for i in [46, 735]:
		var p: = pos(i, 32)
		p.y = -8
		_pole(p, p + UP * 9, 17, 11, Color("987768"), 9)
		_pole(p + UP * 9, p + UP * 10, 11, 10, MEADOW, 9)
		for j in 8:
			var radial := Vector3.RIGHT.rotated(UP, TAU * j / 8)
			_puff(p + radial * 12 + UP * 4, Vector3(6,5,6), Color("567d79"))
			_puff(p + radial * 11 + UP * 7, Vector3(5,3,5), Color("86c63d"))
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

# Compartimos la tabla de ruido con los charcos. Sin texturas externas ni
# capturas de la ventana, incluso con el renderizador de compatibilidad.
func _paint(mesh: MeshInstance3D, source: String) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = source
	mat.set_shader_parameter("pattern", _pattern)
	mesh.material_override = mat


func _summer_sky() -> void:
	# La cúpula envuelve el circuito entero sin alcanzar el plano lejano.
	var dome := SphereMesh.new()
	dome.radius = 540.0
	dome.height = 1080.0
	dome.radial_segments = 32
	dome.rings = 16
	_clouds = MeshInstance3D.new()
	_clouds.mesh = dome
	_clouds.name = "Cumulus"
	_clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_clouds)
	_paint(_clouds, """
shader_type spatial;
render_mode unshaded, cull_front, fog_disabled;
uniform sampler2D pattern : repeat_enable, filter_linear_mipmap;
varying vec3 direction;
void vertex() {
	direction = VERTEX;
}
float field(vec2 p) {
	return texture(pattern, p / 128.0).r;
}
float billows(vec2 p) {
	return field(p)*0.46 + field(p*2.15)*0.27 + field(p*4.3)*0.16 + field(p*9.6)*0.08 + field(p*21.0)*0.03;
}
void fragment() {
	vec3 d = normalize(direction);
	float elevation = max(d.y, 0.0);
	float sun = max(dot(d,normalize(vec3(0.52,0.56,-0.65))),0.0);
	vec3 sky = mix(vec3(0.73,0.93,1.0), vec3(0.055,0.61,0.97), smoothstep(0.0,0.22,elevation));
	sky = mix(sky, vec3(0.025,0.29,0.79), smoothstep(0.13,0.74,elevation));
	vec2 p = d.xz * (1.45 / (elevation+0.13));
	p += vec2(field(p*1.6), field(p*1.9+3.0))*0.54;
	float density = billows(p);
	float light = clamp(0.48 + 4.5*(density-billows(p*0.94+vec2(0.12,0.0))),0.0,1.0);
	vec3 cloud = mix(vec3(0.48,0.73,0.94),vec3(1.0,1.0,0.98),light);
	float rim = 1.0-smoothstep(0.50,0.64,density);
	cloud = mix(cloud,vec3(1.0),rim*0.51);
	float cover = smoothstep(0.48,0.596,density) * smoothstep(0.0,0.12,elevation);
	float mist = smoothstep(0.52,0.77,field(p*vec2(0.7,3.8))*0.74+field(p*4.0)*0.26);
	sky = mix(sky,vec3(0.93,0.99,1.0),mist*0.30);
	ALBEDO = mix(sky,cloud,cover) + vec3(1.0,0.91,0.68)*(0.18*pow(sun,9.0)+0.54*pow(sun,84.0));
}
""")


func _groves() -> void:
	# Luz moteada en el follaje. Dos proyecciones evitan líneas verticales
	# en los flancos de las copas. Mantener planos los troncos y el faro.
	var grove := _finish("Groves")
	_paint(grove, """
shader_type spatial;
render_mode specular_disabled;
uniform sampler2D pattern : repeat_enable, filter_linear_mipmap;
varying vec4 canopy;
void vertex() {
	canopy = vec4(VERTEX.xz, VERTEX.yx) + vec4(VERTEX.yy,VERTEX.zz) * vec4(0.61,-0.83,0.42,0.95);
}
void fragment() {
	float patches = texture(pattern,canopy.xy * (1.7/128.0)).r;
	patches = mix(patches, texture(pattern,canopy.zw * (1.8/128.0)).r, 0.5);
	float leaves = texture(pattern,canopy.zw * (8.5/128.0)).r;
	leaves = mix(leaves, texture(pattern,canopy.xy * (9.0/128.0)).r, 0.5);
	float detail = smoothstep(0.32,0.68,patches*0.47+leaves*0.53);
	float grass = smoothstep(0.0,0.18,COLOR.g - COLOR.r);
	float blossom = smoothstep(0.025,0.11,COLOR.b-COLOR.g)*smoothstep(0.5,0.72,COLOR.r);
	vec3 shade = COLOR.rgb * mix(vec3(0.55,0.79,0.88),vec3(1.23,1.11,0.98),detail);
	ALBEDO = mix(COLOR.rgb,shade,grass);
	ALBEDO *= 1.0 + blossom * (detail - 0.5) * 0.45;
	ROUGHNESS = 0.95;
}
""")


func _sea() -> void :
	var a: = Vector3(730, -8.6, 730)
	var b: = Vector3(-730, -8.6, 730)
	_quad(a, b, Vector3(-730, -8.6, -730), Vector3(730, -8.6, -730), Color("069fbb"))
	var water := _finish("Ocean")
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_paint(water, """
shader_type spatial;
render_mode unshaded;
uniform sampler2D pattern : repeat_enable, filter_linear_mipmap;
varying vec2 sea;
void vertex() {
	sea = VERTEX.xz;
}
void fragment() {
	vec2 p = sea * vec2(0.008,0.018);
	float swell = texture(pattern,p + vec2(0.0,TIME*0.005)).r;
	float chop = texture(pattern,p.yx*2.4 - vec2(TIME*0.011,0.0)).r;
	float waves = swell * 0.64 + chop*0.36;
	float reef = texture(pattern,sea*0.00055).r;
	vec3 water = mix(vec3(0.01,0.39,0.77),vec3(0.06,0.90,0.84),reef*0.62+waves*0.38);
	float grazing = pow(1.0-clamp(dot(VIEW,NORMAL),0.0,1.0),5.0);
	water = mix(water,vec3(0.42,0.8,1.0),grazing*0.48);
	ALBEDO = mix(water,vec3(0.92,1.0,1.0),smoothstep(0.74,0.90,waves));
}
""")
	for i in 560:
		var p: = pos(_rand(0, 800), _rand(17, 140))
		p.y = -8.56
		var d: = Vector3.RIGHT * _rand(0.7, 5.4)
		var e: = Vector3.FORWARD * _rand(0.2, 0.64)
		_quad(p - d, p + e, p + d, p - e, MINT if i % 3 else WHITE)
	for i in range(0, 800, 37):
		var p: = pos(i, _rand(51, 103))
		p.y = -8.54
		var broadside := (_right(i) + Vector3.FORWARD * 0.35).normalized()
		var axis := broadside.cross(UP)
		var paint := CORAL if i % 2 else Color("009fc9")
		_pole(p, p + UP * 13, 0.12, 0.09, NAVY)
		for j in [-1, 1]:
			var end: Vector3 = axis * j
			var foot := p + UP * 2.2 + end * 0.18
			var boom := end * (4.4 if j > 0 else 3.7)
			var peak := foot + UP * (10.4 if j > 0 else 8.3)
			var cabin := p + UP * 1.7
			_tri(cabin - broadside * 1.45, cabin + broadside * 1.45, p + end * 6 + UP * 1.85, WOOD)
			for side in [-1, 1]:
				var face: Vector3 = broadside * side
				var keel := p + UP * 0.1 + face
				var deck := p + UP * 1.35 + face * 1.45
				_quad(keel, p + end * 4.3, p + end * 6 + UP * 1.5, deck, NAVY, face)
				_quad(deck, p + end * 6 + UP * 1.5, p + end * 6 + UP * 1.85, deck + UP * 0.35, WHITE, face)
				var luff := foot.lerp(peak, 0.15)
				var leech := (foot + boom).lerp(peak, 0.15)
				_quad(foot, foot + boom, leech, luff, paint, face)
				_tri(luff, leech, peak, WHITE, face)
	for i in 22:
		var angle: = TAU * i / 22
		var p: = Vector3(cos(angle), 0, sin(angle)) * _rand(290, 400)
		p.y = -10
		var h: = _rand(24, 92)
		# Escarpes escalonados con vegetación y peñascos secundarios.
		var top := p + UP * h
		var ledge := p + UP * h * 0.73
		_pole(p, ledge, 53, 39, Color("416f89"), 11)
		_pole(ledge, ledge + UP * 3, 39, 36, MEADOW, 11)
		_pole(ledge + Vector3(6,0,6), top, 31, 22, Color("537c88"), 9)
		_puff(top, Vector3(23, 8, 23), Color("95d24c"), 9)
		for k in 5:
			var axis := Vector3.RIGHT.rotated(UP, k * TAU / 5 + i)
			var base := p + axis * 42
			var summit := base + UP * h * (0.45 + 0.18 * sin(k * 3.61 + i))
			_pole(base, summit, 24, 16, Color("418197"), 7)
			_puff(summit, Vector3(17, 7, 17), Color("6dc669"), 7)
			for j in 4:
				var turn := i*1.81 + k*3.1 + j*1.53
				var offset := Vector3(cos(turn),0,sin(turn))*14.0
				var spur := summit + offset + UP*(4.0+sin(turn*7.5)*7.0)
				_pole(base + offset, spur, 11, 6, Color("436c7d"), 6)
				_puff(spur, Vector3(7,4,8), Color("68ad52"), 6)


func build() -> void :
	_rng.seed = 733
	_material.vertex_color_use_as_albedo = true
	_material.vertex_color_is_srgb = true
	_material.roughness = 0.9
	_road()
	var roadside := _finish("Road")
	_asphalt()
	_paint(roadside, """
shader_type spatial;
render_mode specular_disabled;
uniform sampler2D pattern : repeat_enable, filter_linear_mipmap;
varying vec2 world;
void vertex() { world = VERTEX.xz; }
void fragment() {
	float light = texture(pattern,world*0.0019).r;
	float detail = texture(pattern,world*0.039).r;
	float turf = smoothstep(0.10,0.22,COLOR.g-COLOR.r)*smoothstep(0.16,0.32,COLOR.g-COLOR.b);
	vec3 meadow = COLOR.rgb * mix(vec3(0.26,0.52,0.64),vec3(1.0,0.97,0.75),light) * (0.78+detail*0.32);
	ALBEDO = mix(COLOR.rgb,meadow,turf);
}
""")
	_flower_banks()
	_sea()
	var lagoon := _finish("Lagoon")
	lagoon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_paint(lagoon, """
shader_type spatial;
render_mode specular_disabled;
uniform sampler2D pattern : repeat_enable, filter_linear_mipmap;
varying vec3 point;
void vertex() {
	point = VERTEX;
}
void fragment() {
	vec2 cliff = vec2(point.x*0.82+point.z*0.66,point.y);
	float stone = texture(pattern,cliff*vec2(0.0016,0.00052)).r;
	float veins = texture(pattern,cliff*vec2(0.002,0.0038)).r;
	float terrace = fract(point.y*0.096 + stone*0.44 + veins*0.18);
	float ledge = smoothstep(0.66,0.86,terrace)*(1.0-smoothstep(0.9,1.0,terrace));
	float island = smoothstep(188.0,208.0,length(point.xz));
	vec3 rock = COLOR.rgb * (0.53+0.44*stone+0.22*veins+ledge*0.16);
	vec3 vegetation = mix(vec3(0.11,0.45,0.32),vec3(0.55,0.77,0.22),veins);
	float moss = smoothstep(0.63,0.9,stone*0.38 + veins*0.62);
	rock = mix(rock,vegetation,moss*0.73);
	ALBEDO = mix(COLOR.rgb,rock,island);
}
""")
	_land()
	_groves()
	_cave()
	_volcanoes()
	_summer_sky()
	# Semilla independiente de la carretera y los obstáculos.
	_rng.seed = 6021
	_festival()
	_garden()
	_geode()
	_furnace()
	_power_lines()
	_tidal_channel()
	preload("res://coast_art.gd").build(self)
	preload("res://cherry_art.gd").build(self)
	_route_marks()
	add_child(_foliage.bake())
	if DisplayServer.get_name() != "headless" and is_inside_tree():
		_mirror = LandscapeReflection.new()
		_mirror.attach(self)


func reflect_landscape(camera: Camera3D, meters: float, lane: float) -> void:
	if not _mirror:
		return
	# Plano tangente bajo el piloto. Transición continua al bajar al canal.
	var s := fposmod(meters, LENGTH)
	var across := _right(s)
	var coast := smoothstep(5.5, 9.0, lane)
	var here := pos(s) - UP * Race.sea_drop(s) * coast
	var ahead := pos(s+2) - UP * Race.sea_drop(s+2) * coast
	var behind := pos(s-2) - UP * Race.sea_drop(s-2) * coast
	var plane := Plane(across.cross(ahead-behind).normalized(), here)
	var visibility := 1.0 - smoothstep(364.0, 382.0, s) + smoothstep(695.0, 721.0, s)
	_mirror.follow(camera, plane, visibility)


func _process(delta: float) -> void :
	if _clouds:
		_clouds.rotate_y(delta * 0.0025)
		_weather += delta
		_current.set_shader_parameter("clock", _weather)
		_surf.set_shader_parameter("clock", _weather)
		_buoys.position.y = sin(_weather * 3.8) * 0.058
		_balloons.position.y = sin(_weather * 0.62) * 0.7
		_petals.position = Vector3(sin(_weather * 1.15), sin(_weather * 1.7) * 0.33, cos(_weather * 0.8))
		_sparks.position = Vector3(0, sin(_weather * 2.8) * 0.42, cos(_weather * 1.9) * 0.33)


# El color de faroles, vetas y brasas sigue siendo legible dentro de las sombras.
# Se agrupan por sector para que el motor pueda descartar los que quedan fuera.
func _luminous(label: String) -> MeshInstance3D:
	var mesh := _finish(label)
	var glow: StandardMaterial3D = _material.duplicate()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material_override = glow
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh


func _festival() -> void:
	# Banderines de regata y palmeras en la costa.
	for s in [22, 746, 775]:
		for side in [-1, 1]:
			var foot := pos(s, side * (8.4 if s in [104, 151] else 7.8))
			_pole(foot, foot + UP * 9.4, 0.17, 0.11, NAVY)
			_puff(foot + UP * 9.5, Vector3.ONE * 0.25, SAND)
		for j in 18:
			var half := 8.4 if s in [104, 151] else 7.8
			var x := (j - 9) * half / 9.0
			var a := pos(s, x) + UP * (7.5 + 0.024 * x * x)
			var b := pos(s, x + half / 9) + UP * (7.5 + 0.024 * pow(x + half / 9, 2))
			_pole(a, b, 0.038, 0.038, NAVY, 3)
			var tip := (a + b) * 0.5 - UP * (0.82 if j % 2 else 1.14)
			var col: Color = [CORAL, WHITE, MINT, SAND][j % 4]
			_tri(a, b, tip, col, _right(s).cross(UP))
			_tri(a, b, tip, col, -_right(s).cross(UP))
	for s in [12, 28, 54, 731, 758, 784]:
		var p := pos(s, 10.1)
		var crown := p + UP * _rand(5.2, 8.6) - _right(s) * 1.45
		var elbow := p.lerp(crown, 0.55) + _right(s) * 0.4
		_pole(p, elbow, 0.32, 0.23, WOOD)
		_pole(elbow, crown, 0.23, 0.16, Color("d58b49"))
		for j in 9:
			var dir := Vector3.RIGHT.rotated(UP, j * TAU / 9.0 + s)
			var width := dir.cross(UP) * 0.63
			var middle := crown + dir * 1.75 + UP * _rand(0.35, 1.0)
			var tip := crown + dir * 3.5 - UP * _rand(0.45, 1.7)
			for side in [-1, 1]:
				var edge: Vector3 = middle + side * width - UP * 0.3
				var tint := Color("18a468") if side > 0 else Color("8ed742")
				_tri(crown, middle, edge, tint)
				_tri(middle, edge, tip, tint)
				_tri(crown, middle, edge, tint, -UP)
				_tri(middle, edge, tip, tint, -UP)
	_finish("Regatta")
	for s in [51, 96, 115, 153, 170, 735, 759, 798]:
		var center := pos(s, _rand(16, 33)) + UP * _rand(9, 18)
		if s >= 90 and s < 190:
			center += _right(s) * 55.0 + UP * 15.0
		var color: Color = [CORAL, Color("18c8c0"), Color("ffad21")][s % 3]
		_balloon(center, _rand(3.2, 5.4), color)
	_balloons = _finish("Balloons")
	_balloons.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _balloon(center: Vector3, radius: float, tint: Color) -> void:
	# Perfil de la envolvente desde la boca a la corona.
	var profile := [Vector2(0.22, -1.32), Vector2(0.84, -0.5), Vector2(1, 0.08),
		Vector2(0.86, 0.56), Vector2(0.53, 0.91), Vector2(0.04, 1.05)]
	for j in 12:
		var u := Vector3.RIGHT.rotated(UP, j * TAU / 12)
		var v := Vector3.RIGHT.rotated(UP, (j + 1) * TAU / 12)
		for i in range(1, profile.size()):
			var a: Vector2 = profile[i - 1] * radius
			var b: Vector2 = profile[i] * radius
			_quad(center + u * a.x + UP * a.y, center + v * a.x + UP * a.y,
				center + v * b.x + UP * b.y, center + u * b.x + UP * b.y,
				tint if j % 2 else WHITE, u + v)
		if j % 3 == 0:
			_pole(center + radius * (u * 0.21 - UP * 1.3),
				center + radius * (u * 0.15 - UP * 1.65), 0.046, 0.046, WOOD, 3)
	_pole(center - UP * radius * 1.89, center - UP * radius * 1.64,
		radius * 0.17, radius * 0.21, WOOD, 6)


func _garden() -> void:
	const INK := Color("381e38")
	const RED := Color("d92526")
	# Pórticos de madera lacada. El dintel más bajo deja libre la trayectoria del salto.
	for s in [209, 291, 366]:
		var apex := pos(s) + UP * 9.4
		var right := _right(s)
		_pole(apex - right * 10, apex + right * 10, 0.41, 0.41, RED, 8)
		_pole(apex - right * 10 + UP * 0.42, apex + right * 10 + UP * 0.42, 0.27, 0.27, INK)
		_pole(apex - right * 8.6 - UP * 1.4, apex + right * 8.6 - UP * 1.4, 0.24, 0.24, RED)
		_pole(apex - UP * 1.3, apex, 0.52, 0.52, SAND, 4)
		for side in [-1, 1]:
			var edge: Vector3 = right * side
			var foot := pos(s, side * 7.7)
			_pole(foot, apex + edge * 7.1, 0.42, 0.29, RED, 8)
			_pole(foot, foot + UP, 0.51, 0.49, INK, 8)
			_pole(foot + UP, foot + UP * 1.19, 0.49, 0.49, SAND, 8)
			_pole(apex + edge * 10 + UP * 0.42, apex + edge * 11.6 + UP, 0.28, 0.16, INK)
	for s in range(201, 378, 6):
		for side in [-1, 1]:
			if side == -1 and s >= 216 and s < 360:
				continue
			var bed := pos(s, side * 8.9)
			_puff(bed, Vector3(1.6, 1.1, 2.4), Color("984669"))
			_puff(bed + UP * 0.42, Vector3(1.36, 0.92, 1.75), Color("f05a9e"))
			if s % 12 == 9:
				var p := pos(s, side * 7.4)
				_pole(p, p + 3.65 * UP, 0.13, 0.11, INK, 5)
				_pole(p + 3.6 * UP, p + 4.07 * UP, 0.73, 0.07, INK)
				_pole(p + 2.32 * UP, p + 2.5 * UP, 0.47, 0.47, INK)
	_finish("VermilionGates")
	for s in range(201, 378, 12):
		for side in [-1, 1]:
			if side == -1 and s >= 216 and s < 360:
				continue
			var light := pos(s, side * 7.4) + UP * 3.04
			_puff(light, Vector3(0.55, 0.71, 0.55), Color("ff7f45"), 8)
			_pole(light - UP * 0.25, light + UP * 0.25, 0.56, 0.56, Color("ffefac"), 8)
	_luminous("Lanterns")
	for s in range(200, 378, 2):
		for j in 9:
			var p := pos(s + _rand(0, 2), _rand(-8, 8)) + UP * _rand(0.55, 7.5)
			var u := _right(s).rotated(UP, _rand(-0.88, 0.88)) * _rand(0.035, 0.11)
			var v := UP * _rand(0.04, 0.1) + u * _rand(-1, 1)
			_quad(p - u, p + v, p + u, p - v, Color("ffe6f4") if j % 3 else Color("ff87b3"), u.cross(UP))
	_petals = _luminous("Petals")


func _geode() -> void:
	# Los arcos siguen la sección de la cueva sin cruzar la vía.
	for s in [383, 420, 438, 456, 505, 546]:
		var right := _right(s)
		var center := pos(s)
		var prev := center + right * 8.45
		var tint := Color("63f5ff") if s % 3 else Color("cf9fff")
		for i in range(1, 13):
			var angle := PI * i / 12.0
			var point := center + right * cos(angle) * 8.45 + UP * sin(angle) * 9.4
			_pole(prev, point, 0.105, 0.105, tint, 4)
			if i in [3, 6, 9]:
				_pole(point, point + UP * 0.62, 0.45, 0.0, WHITE, 4)
				_pole(point, point - UP * 0.83, 0.45, 0.0, tint, 4)
			prev = point
	for s in range(380, 560, 2):
		for side in [-1, 1]:
			var tint := Color("59ddff") if (s + side * 40) % 70 > 20 else Color("aa7bff")
			_stripe(s, 2, side * 6.65, side * 6.82, tint, 0.035)
			if s % 6 == 2:
				var base := pos(s, side * 8.9) + UP * _rand(1.35, 3.6)
				var axis: Vector3 = _right(s) * side * _rand(-0.9, 0.9)
				_pole(base, base + UP * 1.25 + axis, 0.32, 0, tint, 4)
				_pole(base, base - UP * 0.95 - axis, 0.32, 0, Color("566fff"), 4)
			var star := pos(s, side * _rand(6.7, 8.9)) + UP * _rand(1.4, 6.0)
			var x := _right(s) * _rand(0.13, 0.29)
			var y := UP * x.length() * 1.6
			var face := x.cross(UP)
			_quad(star - x, star + y * 0.18, star + x, star - y * 0.18, WHITE, face)
			_quad(star - y, star + x * 0.22, star + y, star - x * 0.22, tint, face)
	_luminous("GeodeArches")


func _furnace() -> void:
	# Lenguas de lava irregulares sobre la roca, con un núcleo más claro.
	for s in range(560, 720, 2):
		for side in [-1, 1]:
			_stripe(s, 2, side * 7.36, side * 9.87, Color("f33516"), 0.04)
			var offset := 8.42 + sin(s * 0.49) * 0.32
			var next := 8.42 + sin((s + 2) * 0.49) * 0.32
			_quad(pos(s, side * (offset - 0.4)) + UP * 0.07, pos(s, side * (offset + 0.4)) + UP * 0.07,
				pos(s + 2, side * (next + 0.4)) + UP * 0.07, pos(s + 2, side * (next - 0.4)) + UP * 0.07, Color("ffbc32"))
			if (s + side * 6) % 24 == 0:
				var p := pos(s, side * 8.6)
				for j in 4:
					var v: Vector3 = _right(s) * side * _rand(0.0, 0.9) + UP * _rand(1.0, 3.3)
					var root := p.lerp(pos(s + 1.85, side * 8.45), j / 3.0)
					_pole(root, root + v, 0.45, 0, Color("ff5623"), 5)
					_pole(root, root + v * 0.58, 0.49, 0, Color("ffce46"), 5)
	_luminous("LavaStreams")
	for s in range(560, 720):
		for side in [-1, 1]:
			for i in 2:
				var p := pos(s, side * _rand(7.7, 9.1)) + UP * _rand(0.62, 6.4)
				var u := _right(s) * _rand(0.03, 0.095)
				var v := UP * _rand(0.08, 0.25) + u
				_quad(p - u, p + v, p + u, p - v, Color("ff7b32") if i else Color("ffeb75"), u.cross(UP))
	_sparks = _luminous("Embers")


# Torres de celosía. El borde interior de las zapatas queda fuera del arcén.
func _pylon(s: float, side: float) -> void:
	var right := _right(s)
	var fwd := right.cross(UP)
	var foot := sea_pos(s, 24.0) if s == 165 and side > 0 else pos(s, side * 8.85)
	var steel := Color("7096b2")
	var edge := Color("b9d7e2")
	var corners := [right+fwd, right-fwd, -right-fwd, -right+fwd]
	var ring: Array[Vector3] = []
	for v in corners:
		var base: Vector3 = foot + v * 1.26
		_pole(base - UP*0.4, base + UP*0.69, 0.41, 0.31, NAVY, 5)
		_pole(base + UP*0.69, base + UP*0.92, 0.32, 0.28, SAND, 5)
		ring.append(base + UP*0.92)
	for level in 4:
		var next: Array[Vector3] = []
		for v in corners:
			next.append(foot + UP * (2.8 + level*1.74) + v * (1.01 - level*0.187))
		for i in 4:
			var j := (i+1)%4
			_pole(ring[i], next[i], 0.114, 0.088, NAVY, 4)
			_pole(next[i], next[j], 0.087, 0.087, steel, 4)
			_pole(ring[i], next[j], 0.066, 0.066, edge, 3)
			_pole(ring[j], next[i], 0.066, 0.066, steel, 3)
		ring = next
	# Dos vigas abiertas con diagonales y cadenas de aisladores de porcelana.
	var fork := foot + UP*8.02
	for sign_x in [-1, 1]:
		var axis: Vector3 = right * sign_x
		var tip := fork + axis*3.35 + UP*3.35
		var heel := fork + axis*0.44
		var inner := fork + UP*0.98
		_pole(heel, tip, 0.165, 0.11, NAVY, 5)
		_pole(inner, tip + UP*0.51, 0.14, 0.09, steel, 5)
		for j in 4:
			var a := heel.lerp(tip,j*0.25)
			var b := inner.lerp(tip + UP*0.51, j*0.25)
			_pole(a, b, 0.065, 0.065, edge, 3)
			_pole(b, heel.lerp(tip,(j+1)*0.25), 0.068, 0.068, steel, 3)
		var pin := tip + axis*0.4
		_pole(tip - axis*0.45, pin + axis*0.19, 0.142, 0.142, CORAL)
		_pole(pin, pin-UP*1.28, 0.081, 0.081, NAVY, 4)
		for j in 4:
			var disk := pin - UP*(0.24 + j*0.23)
			_pole(disk,disk+UP*0.14,0.218,0.124,MINT if j%2 else WHITE)
		if sign_x == -side:
			_pole(pin-UP*1.28,pos(s)+UP*3.2,0.043,0.043,NAVY,4)
		var beacon := tip + UP*0.51
		_puff(beacon, Vector3.ONE*0.22, CORAL)


func _hook_sign(s: float, side: float) -> void:
	var p := pos(s,side*6.92)
	var x := _right(s)
	var face := UP.cross(x)
	_pole(p,p+UP*2.7,0.115,0.09,NAVY)
	var center := p+UP*2.78
	for layer in 2:
		var c := center + face*0.025*layer
		var r := 1.12 - 0.15*layer
		_quad(c-UP*r,c+x*r,c+UP*r,c-x*r,SAND if layer==0 else NAVY,face)
	# Rayo quebrado sobre el rombo y chevrones de entrada en la calzada.
	var b := center + face*0.06
	_quad(b+UP*0.63,b+x*0.33+UP*0.63,b-x*0.04,b-x*0.36-UP*0.09,MINT,face)
	_tri(b+x*0.33+UP*0.13,b-x*0.23,b-x*0.21-UP*0.65,MINT,face)
	for i in 3:
		var d := s - 5 + i*2
		var h := UP*0.046
		_quad(pos(d,side*1.46)+h,pos(d+0.59,side*1.46)+h,
			pos(d+1.38)+h,pos(d+0.79)+h,MINT)


func _power_lines() -> void:
	var spans := [Vector2i(30,165),Vector2i(610,760)]
	for span in spans:
		for s in [span.x, span.y]:
			for side in [-1,1]:
				_pylon(s,side)
	_finish("Torres")
	for span in spans:
		for side in [-1,1]:
			_hook_sign(span.x,side)
	_luminous("Enganche")
	# Se codifica la distancia longitudinal en el rojo para mover los pulsos
	# siguiendo las curvas de la pista. Los dos tramos se dibujan en una llamada.
	for span in spans:
		for s in range(span.x,span.y):
			var count := _v.size()
			var a := pos(s)+UP*3.2
			var b := pos(s+1)+UP*3.2
			_pole(a,b,0.073,0.073,WHITE,6)
			for i in range(count,_v.size()):
				_c[i] = Color(((s-span.x) + (1.0 if _v[i].distance_squared_to(b)<0.1 else 0.0))/160.0,0,0)
	var cable := _finish("Cable")
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded;
uniform float clock;
varying float meters;
void vertex() {
	meters = COLOR.r * 160.0;
}
void fragment() {
	// El cable puede pasar por la cámara al seguir la línea central.
	if (length(VERTEX) < 3.0) { discard; }
	float phase = fract(meters * 0.125 - clock * 1.9);
	float spark = smoothstep(0.65, 1.0, phase);
	float rim = smoothstep(0.0, 0.55, abs(dot(NORMAL, VIEW)));
	vec3 core = mix(vec3(0.03,0.85,1.0), vec3(1.0,1.0,0.78), spark);
	ALBEDO = mix(vec3(0.02,0.13,0.40),core,rim);
}
"""
	_current = ShaderMaterial.new()
	_current.shader = shader
	cable.material_override = _current
	cable.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# El agua comparte las secciones de dos metros de la carretera. Las UV en
# metros permiten mover la espuma sin desplazar la superficie física.
func _tidal_channel() -> void:
	var uv := PackedVector2Array()
	for s in range(60,196,2):
		var a := sea_pos(s, Race.SHORE)
		var b := sea_pos(s, Race.right_edge(s) + 10.0)
		var c := sea_pos(s + 2, Race.right_edge(s + 2) + 10.0)
		var d := sea_pos(s + 2, Race.SHORE)
		_quad(a,b,c,d,WHITE)
		for j in range(_v.size()-6,_v.size()):
			var vertex := _v[j]
			var along := s if vertex == a or vertex == b else s + 2
			uv.append(Vector2(0.0 if vertex == a or vertex == d else Race.right_edge(along) + 4.0, along))
	var water := _finish("Canal",uv)
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded;
uniform float clock;
uniform sampler2D landscape : filter_linear, repeat_disable;
uniform float reflection_weight = 0.0;
uniform sampler2D pattern : repeat_enable, filter_linear_mipmap;
void fragment() {
	vec2 p = UV;
	vec2 drift = vec2(0.0,clock*0.012);
	float wide = texture(pattern,p*vec2(0.013,0.026)+drift).r;
	float fine = texture(pattern,p*vec2(0.052,0.14)-drift).r;
	p += (wide-0.5)*0.43;
	float crest = sin(p.y*4.4 + p.x*1.3 + clock*2.7);
	float ripple = sin(p.y*8.6 - p.x*3.2 - clock*3.1 + crest);
	float swell = sin(p.x*2.1 + p.y*0.63 + clock*1.8);
	float wave = crest*0.26 + ripple*0.14 + swell*0.24 + (wide-0.5)*0.58 + (fine-0.5)*0.27;
	vec3 normal = normalize(vec3(swell*0.072,1.0,wave*0.14));
	vec3 eye = mat3(INV_VIEW_MATRIX) * VIEW;
	vec3 ray = reflect(-eye, normal);
	// Cielo estilizado y nubes reflejadas sin leer el búfer de pantalla.
	vec2 sky = ray.xz * (4.0 / max(0.25, ray.y + 0.22));
	float cloud = sin(sky.x + clock*0.16) + cos(sky.y) + 0.5*sin(2.4*sky.x + sky.y);
	float fresnel = pow(1.0-clamp(dot(eye,normal),0.0,1.0),3.0);
	vec3 deep = vec3(0.014,0.44,0.76);
	vec3 shallow = vec3(0.025,0.86,0.78);
	vec3 sea = mix(deep,shallow,0.12 + 0.59*(1.0-smoothstep(0.0,12.0,p.x)) + 0.2*wave);
	vec3 reflection = mix(vec3(0.13,0.64,1.0),vec3(0.89,1.0,1.0),smoothstep(0.85,1.56,cloud));
	vec2 distortion = vec2(wave, swell*0.36 + ripple*0.24) * vec2(0.033,0.052);
	vec2 mirror_uv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + distortion;
	reflection = mix(reflection,texture(landscape,mirror_uv).rgb,reflection_weight*0.94);
	sea = mix(sea,reflection,0.23 + 0.56*fresnel);
	// Espuma en la orilla de la carretera.
	float edge = min(p.x, min(p.y-60.0,196.0-p.y));
	float foam = 1.0-smoothstep(0.18,0.51,edge+0.38*wave);
	float shimmer = smoothstep(0.60,0.81,wave) * smoothstep(0.29,0.70,fine);
	sea += vec3(0.04,0.14,0.16)*(fine-0.5);
	ALBEDO = mix(sea, vec3(0.89,1.0,0.99), max(foam,shimmer));
}
"""
	_surf = ShaderMaterial.new()
	_surf.shader = shader
	_surf.set_shader_parameter("pattern", _pattern)
	water.material_override = _surf
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for s in range(66,196,6):
		var p := sea_pos(s, Race.right_edge(s) + 0.64)
		var tint := CORAL if s >= 150 else Color("ffc332")
		_pole(p-UP*0.31,p+UP*0.19,0.24,0.45,NAVY,8)
		_pole(p+UP*0.19,p+UP*0.51,0.45,0.32,tint,8)
		_pole(p+UP*0.51,p+UP*0.64,0.32,0.27,WHITE,8)
		_pole(p+UP*0.64,p+UP*0.93,0.27,0.13,tint,8)
		_puff(p+UP,Vector3.ONE*0.136,WHITE)
	_buoys = _finish("Boyas")

# Flechas y arcos visibles desde los dos caminos. Los anillos aéreos se puntúan en Race.
func _route_marks() -> void:
	for s in [66, 75, 84, 93, 102, 111, 120, 225, 233]:
		var side := -1.0 if s > 200 else 1.0
		var axis := _right(s) * side
		var ahead := (pos(s + 1) - pos(s)).normalized()
		for j in 2:
			var at := pos(s, side * (3.3 + j * 1.05)) + UP * 0.065
			for sign_y in [-1, 1]:
				var end: Vector3 = at + ahead * sign_y * 0.86
				var tint := MINT if side > 0 else Color("ffc366")
				_quad(at+axis*0.68, end, end-axis*0.36, at+axis*0.32, tint)
	# El semicírculo marca los 3,6 m a cada lado donde se activa el impulso de surf.
	for gate in Race.BAY_ORBS:
		var origin := sea_pos(gate.x, gate.y)
		var side := _right(gate.x)
		for j in 36:
			var a := PI * j / 36.0
			var b := PI * (j+1) / 36.0
			var p := origin + (side * cos(a) + UP * sin(a)) * 3.6
			var q := origin + (side * cos(b) + UP * sin(b)) * 3.6
			_pole(p, q, 0.065, 0.065, WHITE if j % 9 < 3 else Color("42f9ef"), 5)
			if j % 9 < 6:
				_pole(origin + (p-origin)*1.055, origin + (q-origin)*1.055, 0.025, 0.025, SAND, 4)
	for point in Race.SKY_GATES:
		var middle: Vector3 = floor_pos(point.x, point.y) + UP * point.z
		var across := _right(point.x)
		for j in 32:
			var ang := j * TAU / 32.0
			var end := (j + 1) * TAU / 32.0
			var p := middle + (across * cos(ang) + UP * sin(ang)) * 2.45
			var q := middle + (across * cos(end) + UP * sin(end)) * 2.45
			_pole(p, q, 0.092, 0.092, WHITE if j % 8 < 2 else Color("ffac13"), 5)
	_luminous("PasosDeViento")
