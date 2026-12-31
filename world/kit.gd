extends Node3D
# Piezas de malla por código que comparten los adornos de la isla: postes, copas,
# globos, molinos, veleros y palmeras. Cada pieza se acumula y _finish la hornea.

const UP := Vector3.UP
const WHITE := Color("fff7dd")
const CORAL := Color("ff5236")
const NAVY := Color("203957")
const WOOD := Color("aa633e")
const LEAF := Color("268957")
const SUN := Color("b3de44")
const TEAK := Color("c08a55")
const WIND := Vector3(0.8, 0, 0.6)

var _rng := RandomNumberGenerator.new()
var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _pattern: ImageTexture
var _foliage := preload("res://foliage.gd").new()
var _material := StandardMaterial3D.new()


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


# Compartimos la tabla de ruido con los charcos. Sin texturas externas ni
# capturas de la ventana, incluso con el renderizador de compatibilidad.
func _paint(mesh: MeshInstance3D, source: String) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = source
	mat.set_shader_parameter("pattern", _pattern)
	mesh.material_override = mat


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


func _sailboat(k: float, index: int) -> void:
	var at := Vector3.ZERO
	var bow := Vector3.FORWARD
	var beam := bow.cross(UP)
	var lee := beam if beam.dot(WIND) > 0.0 else -beam
	var paint: Color = [Color("ff5236"), Color("009fc9"), Color("ffb52b"), Color("12a88f")][index % 4]
	var hull: Color = NAVY if index % 3 == 1 else WHITE
	# Cuadernas: posición a lo largo, media manga y altura de la borda.
	var frames := [Vector3(-5.2, 1.05, 1.25), Vector3(-3.4, 1.5, 1.15), Vector3(-1.0, 1.72, 1.12),
		Vector3(1.4, 1.55, 1.2), Vector3(3.6, 0.95, 1.4), Vector3(5.9, 0.04, 1.75)]
	var bands := [Color("a8432f"), paint, hull, TEAK]
	var last := []
	for frame in frames:
		var mid: Vector3 = at + bow * frame.x * k
		var rows := []
		for side in [-1, 1]:
			var wide: Vector3 = beam * side * frame.y * k
			rows.append([mid - UP * 0.55 * k, mid + wide * 0.76 + UP * 0.16 * k,
				mid + wide * 0.8 + UP * 0.36 * k, mid + wide + UP * frame.z * k,
				mid + wide * 1.03 + UP * (frame.z + 0.14) * k])
		for j in 4:
			if last.is_empty():
				_quad(rows[0][j], rows[1][j], rows[1][j+1], rows[0][j+1], bands[j], -bow)
				continue
			for i in 2:
				_quad(last[i][j], rows[i][j], rows[i][j+1], last[i][j+1], bands[j], beam * (i * 2 - 1))
		if not last.is_empty():
			_quad(last[0][3], rows[0][3], rows[1][3], last[1][3], TEAK.lightened(0.18))
		last = rows
	# Cabina con ventanas y tripulación de tamaño humano, común a toda la flota.
	var low := UP * 0.85 * k
	var aft := at + (UP * 1.95 - bow * 1.5) * k
	var fore := at + (UP * 1.8 + bow * 1.7) * k
	var half := beam * 0.82 * k
	for side in [-1, 1]:
		var wall: Vector3 = half * side
		var a := aft + wall
		var b := fore + wall * 0.7
		_quad(a - low, b - low, b, a, WHITE, wall)
		for j in 3:
			var pane: Vector3 = a.lerp(b, 0.2 + j * 0.27) + wall * 0.05 - UP * 0.35 * k
			var x := (b - a).normalized() * 0.27 * k
			var y := UP * 0.13 * k
			_quad(pane - x - y, pane + x - y, pane + x + y, pane - x + y, NAVY, wall)
	_quad(aft - half, aft + half, fore + half * 0.7, fore - half * 0.7, WHITE.darkened(0.06))
	_quad(aft - half - low, aft + half - low, aft + half, aft - half, TEAK, -bow)
	_quad(fore - half * 0.7 - low, fore + half * 0.7 - low, fore + half * 0.7, fore - half * 0.7, WHITE, bow)
	for j in 2:
		var seat := at + (bow * (-2.7 - j * 1.25) + beam * (0.62 - j * 1.1) + UP * 1.12) * k
		_pole(seat, seat + UP * 0.95, 0.27, 0.2, paint if j == 0 else SUN, 5)
		_puff(seat + UP * 1.18, Vector3.ONE * 0.2, Color("a9694a"), 5)
	# Los barcos grandes llevan un segundo palo a popa.
	var step := at + bow * 0.7 * k
	_rig(step, bow, lee, k, 12.5, 4.6, paint)
	if k > 1.12:
		_rig(at - bow * 3.3 * k, bow, lee, k, 8.2, 1.9, paint)
	var head := step + UP * 12.0 * k
	var stem := at + (bow * 5.8 + UP * 1.8) * k
	_sail(stem, stem.lerp(head, 0.94), at + (bow * 1.0 + lee + UP * 2.3) * k, lee * 0.75 * k, WHITE, paint)
	var stays := [stem, at + (UP * 1.3 - bow * 5.1) * k,
		at + (bow * 0.4 + beam * 1.6 + UP * 1.2) * k, at + (bow * 0.4 - beam * 1.6 + UP * 1.2) * k]
	for stay in stays:
		_pole(stay, head, 0.025 * k, 0.025 * k, NAVY, 3)
	var flag := head + UP * 0.75 * k
	_tri(flag, flag - UP * 0.5 * k, flag + (WIND * 1.5 - UP * 0.3) * k, paint, beam)


func _rig(step: Vector3, bow: Vector3, lee: Vector3, k: float, height: float, boom: float, paint: Color) -> void:
	_pole(step + UP * k, step + UP * (height + 0.3) * k, 0.11 * k, 0.06 * k, TEAK, 5)
	var tack := step + (UP * 2.75 - bow * 0.12) * k
	var clew := tack + (lee * 0.24 - bow) * boom * k
	_pole(tack, clew, 0.075 * k, 0.055 * k, TEAK, 4)
	_sail(tack + UP * 0.1 * k, step + UP * height * k, clew + UP * 0.1 * k, lee * boom * 0.15 * k, WHITE, paint)


# Vela triangular abombada por paños, con dos franjas de color.
func _sail(tack: Vector3, head: Vector3, clew: Vector3, belly: Vector3, cloth: Color, stripe: Color) -> void:
	var prev: Array[Vector3] = []
	for i in 7:
		var v := i / 6.0
		var row: Array[Vector3] = []
		for j in 5:
			var u := j / 4.0
			var point := tack.lerp(head, v).lerp(clew.lerp(head, v), u)
			row.append(point + belly * sin(PI * u) * (1.0 - v) * (0.55 + 0.9 * v))
		if i > 0:
			var tint := stripe if i in [2, 3] else cloth
			for j in 4:
				var shade := tint.darkened(0.035 * ((i + j) % 2))
				if i == 6:
					_tri(prev[j], prev[j+1], row[j], shade, belly)
				else:
					_quad(prev[j], prev[j+1], row[j+1], row[j], shade, belly)
		prev = row


func _palm(foot: Vector3, height: float, phase: float) -> void:
	var lean := Vector3.RIGHT.rotated(UP, phase) * height * 0.24
	var crown := foot + UP * height + lean
	var elbow := foot.lerp(crown, 0.42) - lean * 0.41
	_pole(foot, elbow, height * 0.061, height * 0.047, Color("83513a"))
	_pole(elbow, crown, height * 0.047, height * 0.029, Color("bc8550"))
	for j in 9:
		var ray := Vector3.RIGHT.rotated(UP, TAU * j / 9.0 + phase)
		var span := ray.cross(UP) * height * 0.094
		var mid := crown + (ray * 0.24 + UP * (0.18 + 0.05 * sin(j))) * height
		var tip := crown + (ray * 0.53 - UP * (0.09 + 0.16 * sin(j))) * height
		for sign_side in [-1, 1]:
			var edge: Vector3 = mid + span * sign_side - UP * 0.069 * height
			var tint := SUN if sign_side < 0 else LEAF
			for normal in [UP, -UP]:
				_tri(crown, mid, edge, tint, normal)
				_tri(mid, edge, tip, tint, normal)
