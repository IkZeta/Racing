extends RefCounted

const Race = preload("res://race.gd")
const UP := Vector3.UP
const RED := Color("bd2439")
const INK := Color("412339")
const GOLD := Color("ffcb6d")
const ROCK := Color("735670")
const PETAL := Color("ffd2df")
const BRIDGE_IN := 270
const BRIDGE_OUT := 306
const FLAGS := [Color("e8354a"), Color("ffd06a"), Color("fff0e2"), Color("2fb7a8"), Color("8a5bc4")]
# Arcos de banderines entre los dos caminos, lejos de los pórticos de 266 y 291.
const FESTOONS := [247,277, 301, 326]
# Luz filtrada por las copas. Dos lecturas de la tabla compartida, giradas
# entre sí para ocultar la rejilla. A distancia los mipmaps la suavizan.
const DAPPLE := """
float dapple(sampler2D tex, vec2 at, float time) {
	at += 0.24 * vec2(sin(time*0.71 + at.y*0.15), cos(time*0.57 + at.x*0.17));
	float crowns = texture(tex, at*0.0019).r;
	float leaves = texture(tex, vec2(at.x*0.8-at.y*0.6, at.x*0.6+at.y*0.8)*0.0068).r;
	return smoothstep(0.43, 0.59, crowns*0.42 + leaves*0.58);
}
"""


static func build(t) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9068
	_banks(t)
	_deck(t)
	_stream(t)
	_rails(t)
	_grove(t)
	_gate(t)
	_plant(t, rng)
	t._finish("PuenteDeLaLuna")
	_lanterns(t)
	_petals(t, rng)
	_bunting(t)
	_road_light(t)
	_shafts(t)
	_gusts(t)


# Ambas márgenes comparten límites de simulación. La vía izquierda se abre
# sobre tierra y sube con la pista, sin desplazar la carretera de la derecha.
static func _outer(s: float) -> float:
	return -6.0 - 16.0 * Race.branch_width(s)


static func _inner(s: float) -> float:
	return -6.0 - 6.0 * Race.branch_island(s)


static func _surface(t, s: float, across: float) -> Vector3:
	return t.floor_pos(s, lerpf(_outer(s), _inner(s), across))


static func _bank(t, s: float, left: float, right: float, next_left: float, next_right: float, col: Color) -> void:
	var a: Vector3 = t.floor_pos(s, left)
	var b: Vector3 = t.floor_pos(s, right)
	var c: Vector3 = t.floor_pos(s + 2.0, next_right)
	var d: Vector3 = t.floor_pos(s + 2.0, next_left)
	if left < right:
		t._tri(a, b, c, col)
	if next_left < next_right:
		t._tri(a, c, d, col)


static func _banks(t) -> void:
	for s in range(216, 360, 2):
		if s >= BRIDGE_IN and s < BRIDGE_OUT:
			continue
		_bank(t, s, -25.0, _outer(s), -25.0, _outer(s+2), Color("c36783"))
		_bank(t, s, _inner(s), -6.0, _inner(s+2), -6.0, Color("a0506f"))
		var bands := [0.0, 0.032, 0.17, 0.5, 0.83, 0.968, 1.0]
		var colors := [GOLD, Color("b76e58"), Color("d98b60"), Color("d98b60"), Color("b76e58"), GOLD]
		for j in colors.size():
			var a := _surface(t, s, bands[j])
			var b := _surface(t, s, bands[j+1])
			var c := _surface(t, s+2, bands[j+1])
			var d := _surface(t, s+2, bands[j])
			if s > 216:
				t._tri(a, b, c, colors[j])
			if s < 358:
				t._tri(a, c, d, colors[j])
	var earth: MeshInstance3D = t._finish("SenderoFlorido")
	t._paint(earth, """
shader_type spatial;
render_mode specular_disabled;
uniform sampler2D pattern : repeat_enable, filter_linear_mipmap;
varying vec2 p;
""" + DAPPLE + """
void vertex() { p = VERTEX.xz; }
void fragment() {
	float soil = texture(pattern,p*0.012).r;
	float gravel = texture(pattern,p*0.153).r;
	float petals = smoothstep(0.82,0.96,texture(pattern,p*0.045).r);
	ALBEDO = mix(COLOR.rgb*(0.68+0.39*soil+0.23*gravel),vec3(1.0,0.64,0.73),petals);
	ALBEDO *= mix(vec3(0.58,0.53,0.74), vec3(1.16,1.08,0.95), dapple(pattern, p, TIME));
	ROUGHNESS = 0.92;
}
""")


static func _water(t, s: float, lane: float) -> Vector3:
	return t.pos(s, lane) - UP * 0.5


static func _stream(t) -> void:
	for s in range(BRIDGE_IN, BRIDGE_OUT, 2):
		t._quad(_water(t,s,-25), _water(t,s,-6), _water(t,s+2,-6), _water(t,s+2,-25), Color.WHITE)
	var brook: MeshInstance3D = t._finish("Arroyo")
	brook.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	t._paint(brook, """
shader_type spatial;
render_mode unshaded;
uniform sampler2D pattern : repeat_enable, filter_linear_mipmap;
varying vec2 p;
void vertex() { p = VERTEX.xz; }
void fragment() {
	vec2 current = vec2(p.x*0.46+p.y, p.x-p.y*0.46);
	float ripple = texture(pattern, (current*vec2(2.0,8.0) + vec2(TIME, TIME*2.7))/128.0).r;
	vec3 water = mix(vec3(0.013,0.31,0.35), vec3(0.09,0.76,0.66), ripple);
	ALBEDO = mix(water, vec3(1.0,0.94,0.88), smoothstep(0.76,0.90,ripple));
}
""")
	# Muros de las riberas y estribos hasta el lecho.
	for s in range(BRIDGE_IN, BRIDGE_OUT, 2):
		for lane in [-25, -6]:
			var a: Vector3 = t.floor_pos(s, lane)
			var b: Vector3 = t.floor_pos(s+2, lane)
			var inward: Vector3 = t._right(s) * (1 if lane == -25 else -1)
			t._quad(a, b, _water(t,s+2,lane), _water(t,s,lane), ROCK, inward)
			var stone := _water(t,s,lane) + inward * 0.48
			t._puff(stone, Vector3(0.73, 0.68, 0.94), ROCK.lightened(0.13), 5)
			t._puff(stone + UP * 0.41, Vector3(0.53, 0.37, 0.61), Color("84b85f"), 5)
	for s in [BRIDGE_IN, BRIDGE_OUT]:
		var inward: Vector3 = UP.cross(t._right(s)) * (1 if s == BRIDGE_IN else -1)
		for lane in range(-25, -6):
			t._quad(t.floor_pos(s,lane), t.floor_pos(s,lane+1), _water(t,s,lane+1), _water(t,s,lane), ROCK, inward)


static func _deck(t) -> void:
	# La línea de sombra forma parte de cada tabla, sin caras superpuestas.
	for j in (BRIDGE_OUT - BRIDGE_IN) * 2:
		var s := BRIDGE_IN + j * 0.5
		var tint := Color("974139").lerp(Color("cb5842"), 0.5 + 0.47 * sin(j * 4.7))
		var a: Vector3 = t.floor_pos(s, -22.6)
		var b: Vector3 = t.floor_pos(s, -11.4)
		var c: Vector3 = t.floor_pos(s+0.5, -11.4)
		var d: Vector3 = t.floor_pos(s+0.5, -22.6)
		t._quad(a,b,b.lerp(c,0.94),a.lerp(d,0.94),tint)
		t._quad(a.lerp(d,0.94),b.lerp(c,0.94),c,d,INK)
		t._quad(a,d,d-UP*0.42,a-UP*0.42,RED,-t._right(s))
		t._quad(b,c,c-UP*0.42,b-UP*0.42,RED,t._right(s))
	t._paint(t._finish("TablasDelPuente"), """
shader_type spatial;
render_mode specular_disabled;
uniform sampler2D pattern : repeat_enable, filter_linear_mipmap;
varying vec2 p;
""" + DAPPLE + """
void vertex() { p = VERTEX.xz; }
void fragment() {
	float grain = texture(pattern, p*0.11).r;
	ALBEDO = COLOR.rgb * (0.86 + 0.28*grain);
	ALBEDO *= mix(vec3(0.60,0.54,0.74), vec3(1.18,1.08,0.93), dapple(pattern, p, TIME));
	ROUGHNESS = 0.9;
}
""")


static func _rails(t) -> void:
	for lane in [-22.38, -11.62]:
		for s in range(BRIDGE_IN, BRIDGE_OUT+1, 3):
			var post: Vector3 = t.floor_pos(s,lane)
			var foot := _water(t,s,lane)
			t._pole(foot, post, 0.24, 0.18, INK)
			t._pole(post, post+UP*1.22, 0.13, 0.11, RED, 5)
			t._pole(post+UP*1.22, post+UP*1.32, 0.18, 0.12, GOLD)
			if s < BRIDGE_OUT:
				var end: Vector3 = t.floor_pos(s+3, lane)
				t._pole(post+UP*1.05, end+UP*1.05, 0.12, 0.12, RED, 6)
				t._pole(post+UP*0.42, end+UP*0.42, 0.065, 0.065, RED, 4)
				t._pole(post+UP*0.11, end+UP*0.11, 0.11, 0.11, INK, 4)


# Portal curvo de doble nervio con luna dorada. Los pies quedan a ambos
# lados de la calzada, antes de la primera tabla.
static func _gate(t) -> void:
	var root: Vector3 = t.floor_pos(266, -17)
	var right: Vector3 = t._right(266)
	var front := right.cross(UP)
	for side in [-1, 1]:
		var foot: Vector3 = root + right * 6.05 * side
		t._pole(foot-UP*2.3, foot+UP*5.2, 0.47, 0.35, RED, 8)
		t._pole(foot-UP*2.3, foot+UP*0.86, 0.56, 0.54, INK, 8)
		t._pole(foot+UP*0.86, foot+UP*1.04, 0.56, 0.54, GOLD, 8)
	var last := root + right * 6.05 + UP * 5.2
	for i in range(1,17):
		var angle := i * PI / 16.0
		var point := root + right * cos(angle) * 6.05 + UP * (5.2 + sin(angle) * 5.5)
		t._pole(last, point, 0.39, 0.39, RED, 8)
		t._pole(last+UP, point+UP, 0.21, 0.21, INK, 6)
		t._pole(last+front*0.39, point+front*0.39, 0.083, 0.083, GOLD, 4)
		if i % 2 == 0:
			t._pole(point, point+UP, 0.16, 0.16, GOLD, 5)
		last = point
	var moon := root + UP * 10.77 + front * 0.45
	t._pole(moon, moon+front*0.15, 1.11, 1.11, GOLD, 16)
	t._pole(moon+front*0.15, moon+front*0.18, 0.95, 0.95, INK, 16)
	for i in 5:
		var axis := UP.rotated(front, TAU * i / 5.0)
		var p := moon + front * 0.21 + axis * 0.48
		var edge := axis.cross(front) * 0.25
		t._quad(p-axis*0.39,p+edge,p+axis*0.39,p-edge,PETAL,front)


static func _plant(t, rng: RandomNumberGenerator) -> void:
	var state: int = t._rng.state
	for s in [226, 239, 251, 261, 310, 321, 333, 349]:
		t._tree(t.floor_pos(s,-24.4), rng.randf_range(7.5, 11.4), true)
	for s in [262, 314]:
		t._tree(t.floor_pos(s,-9.0), 9.0, true)
	for s in range(220, 359, 3):
		if s >= BRIDGE_IN and s <= BRIDGE_OUT:
			continue
		var root: Vector3 = t.floor_pos(s, -23.8)
		t._puff(root, Vector3(1.11, 0.77, 1.65), Color("803950"), 5)
		t._puff(root+UP*0.49, Vector3(0.85, 0.57, 1.36), Color("f86f9d"), 5)
		if Race.branch_island(s) >= 0.51:
			var lane := (_inner(s) - 6.0) * 0.5
			var rock: Vector3 = t.floor_pos(s,lane)
			t._puff(rock, Vector3(0.98, 0.77, 1.14), ROCK, 6)
			t._puff(rock+UP*0.56, Vector3(0.92, 0.42, 0.98), Color("e75388"), 6)
	t._rng.state = state
	for lane in [-22.38, -11.62]:
		for s in range(BRIDGE_IN, BRIDGE_OUT+1, 9):
			var post: Vector3 = t.floor_pos(s,lane)
			t._pole(post+UP*1.28,post+UP*2.15,0.07,0.07,INK,5)
			t._pole(post+UP*2.11,post+UP*2.24,0.31,0.41,INK)
			t._pole(post+UP*3.13,post+UP*3.53,0.56,0.05,INK)


static func _lanterns(t) -> void:
	for lane in [-22.38, -11.62]:
		for s in range(BRIDGE_IN, BRIDGE_OUT+1, 9):
			var center: Vector3 = t.floor_pos(s,lane) + UP * 2.67
			t._puff(center, Vector3(0.37,0.58,0.37), Color("ff7048"), 8)
			t._pole(center-UP*0.21, center+UP*0.21, 0.385, 0.385, Color("ffe6ac"), 8)
	t._luminous("GuiasDePapel")


static func _petals(t, rng: RandomNumberGenerator) -> void:
	for s in range(224, 354):
		for j in 4:
			var p := _surface(t, s + rng.randf(), rng.randf_range(0.04, 0.96))
			p += UP * rng.randf_range(0.43, 6.4)
			var u := Vector3.RIGHT.rotated(UP, rng.randf() * TAU) * rng.randf_range(0.04,0.12)
			var v := UP * rng.randf_range(0.041, 0.125) + u * rng.randf_range(-0.88, 0.88)
			t._quad(p-u, p+v, p+u, p-v, PETAL if j else Color("ff8fb7"), u.cross(UP))
	var petals: MeshInstance3D = t._finish("PetalosDelPuente")
	petals.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	petals.extra_cull_margin = 1.1
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;
void vertex() {
	float phase = TIME*1.8 + VERTEX.x*0.32 + VERTEX.z*0.21;
	VERTEX.x += 0.96*sin(phase);
	VERTEX.z += 0.42*cos(phase*0.7);
	VERTEX.y += 0.29*sin(phase*1.5);
}
void fragment() { ALBEDO = COLOR.rgb; }
"""
	petals.material_override = mat


# Arboleda lejana de pocas caras. Pierde contraste hacia el interior de la
# isla para separar el puente del fondo.
static func _grove(t) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7407
	for row in 2:
		for s in range(222 + row * 5, 358, 10):
			var edge: Vector3 = t.floor_pos(s + rng.randf_range(-2, 2), -25)
			var inland := Vector3(0, 4, 0) - edge
			var root := edge + inland * ((8.0 + row * 9.0 + rng.randf() * 3.0) / inland.length())
			var h := rng.randf_range(9.0, 12.0) + row * 3.5
			var haze := 0.22 + row * 0.26
			var tint := Color("ee7f9f").lerp(Color("ffc4d5"), rng.randf()).lerp(Color("cfc4ea"), haze)
			t._pole(root - UP, root + UP * h * 0.72, h * 0.045, h * 0.025, Color("70455a").lerp(Color("a99bc4"), haze), 5)
			for j in 3:
				var side := Vector3.RIGHT.rotated(UP, TAU * j / 3.0 + s) * h * 0.22
				t._puff(root + side + UP * h * (0.66 + 0.11 * j), Vector3(0.33, 0.23, 0.33) * h, tint.lightened(j * 0.06), 7)


# UV.x es la distancia normalizada a la cuerda y UV.y la fase del viento.
# Las cuerdas y los mástiles quedan en cero y no se mueven.
static func _tag(t, uv: Array[Vector2], top := 0.0, drop := 0.0, phase := 0.0) -> void:
	for i in range(uv.size(), t._v.size()):
		uv.append(Vector2(clampf((top - t._v[i].y) / drop, 0.0, 1.0) if drop > 0.0 else 0.0, phase))


static func _garland(t, uv: Array[Vector2], a: Vector3, b: Vector3, sag: float, count: int, size: Vector2, across: Vector3) -> void:
	var last := a
	var face := across.cross(UP)
	for i in count:
		var f := (i + 1.0) / count
		var next := a.lerp(b, f) - UP * sag * 4.0 * f * (1.0 - f)
		t._pole(last, next, 0.032, 0.032, INK, 3)
		_tag(t, uv)
		var top := (last + next) * 0.5
		var half := across * size.x * 0.5
		var mid := top - UP * size.y * 0.5
		var tint: Color = FLAGS[i % FLAGS.size()]
		t._quad(top - half, top + half, mid + half * 0.56, mid - half * 0.56, tint, face)
		t._tri(mid - half * 0.56, mid + half * 0.56, top - UP * size.y, tint, face)
		_tag(t, uv, top.y, size.y, i * 0.83 + a.x)
		last = next


static func _mast(t, uv: Array[Vector2], foot: Vector3, top: Vector3) -> void:
	t._pole(foot, top, 0.17, 0.1, RED, 6)
	t._pole(top, top + UP * 0.5, 0.2, 0.0, GOLD, 6)
	_tag(t, uv)


# Los arcos cruzan por encima del techo de vuelo de 9 m. Las guirnaldas bajas
# recorren el exterior de las barandillas y miran hacia quien se acerca.
static func _bunting(t) -> void:
	var uv: Array[Vector2] = []
	for s in FESTOONS:
		var right: Vector3 = t._right(s)
		var tops: Array[Vector3] = []
		for lane in [-23.4, -9.0, 8.1]:
			var top: Vector3 = t.pos(s, lane) + UP * (15.6 if lane < 0.0 else 14.2)
			_mast(t, uv, t.pos(s, lane) - UP * 0.8, top)
			tops.append(top)
		_garland(t, uv, tops[0], tops[1], 0.9, 15, Vector2(0.68, 1.05), right)
		_garland(t, uv, tops[1], tops[2], 1.0, 17, Vector2(0.68, 1.05), right)
	for lane in [-22.95, -11.05]:
		var last := Vector3.ZERO
		for s in range(BRIDGE_IN, BRIDGE_OUT + 1, 9):
			var top: Vector3 = t.floor_pos(s, lane) + UP * 4.9
			_mast(t, uv, _water(t, s, lane), top)
			if s > BRIDGE_IN:
				var across: Vector3 = (t._right(s) * 0.75 + (top - last).normalized() * 0.66).normalized()
				_garland(t, uv, last, top, 0.65, 10, Vector2(0.46, 0.7), across)
			last = top
	var flags: MeshInstance3D = t._finish("Guirnaldas", PackedVector2Array(uv))
	flags.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flags.extra_cull_margin = 0.5
	t._paint(flags, """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
void vertex() {
	float gust = 0.62 + 0.38*sin(TIME*0.83 + VERTEX.x*0.07);
	float wave = sin(TIME*4.1 + UV.y - UV.x*1.9);
	VERTEX += NORMAL * UV.x * gust * (0.14 + 0.2*wave);
	VERTEX.y += UV.x * UV.x * gust * 0.09;
}
void fragment() {
	ALBEDO = COLOR.rgb;
	// La tela deja pasar parte de la luz.
	EMISSION = COLOR.rgb * 0.26 * step(0.001, UV.x);
	ROUGHNESS = 0.95;
}
""")


# El asfalto es una malla común a toda la pista. Una sola capa sobre el tramo
# del bosque evita cambiar su material en las otras zonas.
static func _road_light(t) -> void:
	var lift := UP * 0.03
	for s in range(204, 374, 2):
		var fade := smoothstep(202.0, 226.0, s) * (1.0 - smoothstep(350.0, 374.0, s))
		t._quad(t.pos(s, -6) + lift, t.pos(s, 6) + lift, t.pos(s+2, 6) + lift, t.pos(s+2, -6) + lift, Color(fade, 0, 0))
	var light: MeshInstance3D = t._finish("LuzMoteada")
	light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	t._paint(light, """
shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;
uniform sampler2D pattern : repeat_enable, filter_linear_mipmap;
varying vec2 p;
""" + DAPPLE + """
void vertex() { p = VERTEX.xz; }
void fragment() {
	float light = dapple(pattern, p, TIME);
	ALBEDO = mix(vec3(0.05,0.025,0.10), vec3(1.0,0.72,0.55), light);
	ALPHA = mix(0.40, 0.13, light) * COLOR.r;
}
""")
	# Por debajo de la sombra de contacto de los corredores.
	light.material_override.render_priority = -1


# Haces paralelos en los márgenes y la isleta. Nunca atraviesan los caminos.
static func _shafts(t) -> void:
	var uv: Array[Vector2] = []
	for i in 12:
		var s := 232 + i * 10
		var lane: float = [-24.6, -8.2, 13.4][i % 3]
		if i % 3 == 1 and Race.branch_island(s) < 0.9:
			continue
		var foot: Vector3 = t.floor_pos(s, lane)
		var right: Vector3 = t._right(s)
		var top := foot + UP * 13.0 - right * 2.4
		var half := right * 0.85
		var ends := [foot - half, foot + half, top + half * 0.7, top - half * 0.7]
		var corners := [Vector2(0,0), Vector2(1,0), Vector2(1,1), Vector2(0,1)]
		for j in [0, 1, 2, 0, 2, 3]:
			t._v.append(ends[j])
			t._n.append(right.cross(UP))
			t._c.append(Color("ffdca8"))
			uv.append(corners[j])
	var shafts: MeshInstance3D = t._finish("HacesDeLuz", PackedVector2Array(uv))
	shafts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	t._paint(shafts, """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
void fragment() {
	float edge = sin(UV.x*PI);
	float ends = smoothstep(0.0,0.22,UV.y) * (1.0-smoothstep(0.45,1.0,UV.y));
	// Se apaga al acercarse para no velar la cámara.
	float near = smoothstep(4.0, 13.0, -VERTEX.z);
	ALBEDO = COLOR.rgb;
	ALPHA = edge*edge*ends*near*(0.17 + 0.04*sin(TIME*0.6 + UV.y*3.0));
}
""")


# Cada pétalo guarda su centro en VERTEX, la esquina en UV y la fase en el alfa.
# Todo el recorrido se calcula en la GPU con una llamada de dibujo.
static func _gusts(t) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7419
	var uv: Array[Vector2] = []
	for i in 420:
		var s := rng.randf_range(218, 356)
		var lane := rng.randf_range(-23, 8)
		var center: Vector3 = t.floor_pos(s, lane) + UP * rng.randf_range(0.5, 7.5)
		var size := rng.randf_range(0.06, 0.13)
		var tint := PETAL if i % 3 else Color("ff8fb7")
		tint.a = rng.randf()
		var corners := [Vector2(-1,0), Vector2(0,0.62), Vector2(1,0), Vector2(0,-0.62)]
		for j in [0, 1, 2, 0, 2, 3]:
			t._v.append(center)
			t._n.append(UP)
			t._c.append(tint)
			uv.append(corners[j] * size)
	var gusts: MeshInstance3D = t._finish("RafagasDePetalos", PackedVector2Array(uv))
	gusts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gusts.extra_cull_margin = 13.0
	t._paint(gusts, """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform vec3 wind;
void vertex() {
	float phase = COLOR.a;
	float travel = fract(TIME*0.17 + phase);
	vec3 center = VERTEX + wind * (travel-0.5) * 22.0;
	center.y += sin(travel*TAU*1.5 + phase*31.0) * 0.38;
	// Frentes que recorren el bosque, con calma entre ellos.
	float front = smoothstep(-0.15, 0.65, sin(dot(center.xz, wind.xz)*0.11 - TIME*0.9));
	float size = front * smoothstep(0.0,0.12,travel) * (1.0-smoothstep(0.88,1.0,travel));
	// Los pétalos se encogen junto a la cámara y no tapan la trazada.
	size *= smoothstep(2.0, 5.0, length((MODELVIEW_MATRIX*vec4(center,1.0)).xyz));
	float spin = TIME*(2.4 + phase*2.0) + phase*40.0;
	vec3 u = vec3(cos(spin), 0.35*sin(spin*0.7), sin(spin));
	vec3 v = normalize(vec3(-sin(spin)*0.6, 1.0, cos(spin)*0.6));
	VERTEX = center + (u*UV.x + v*UV.y) * size;
}
void fragment() { ALBEDO = COLOR.rgb; }
""")
	var across: Vector3 = t._right(288)
	gusts.material_override.set_shader_parameter("wind", (across.cross(UP) * 0.5 - across).normalized())
