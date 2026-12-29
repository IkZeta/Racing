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


static func build(t) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9068
	_banks(t)
	_stream(t)
	_deck(t)
	_gate(t)
	_plant(t, rng)
	t._finish("PuenteDeLaLuna")
	_lanterns(t)
	_petals(t, rng)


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
void vertex() { p = VERTEX.xz; }
void fragment() {
	float soil = texture(pattern,p*0.012).r;
	float gravel = texture(pattern,p*0.153).r;
	float petals = smoothstep(0.82,0.96,texture(pattern,p*0.045).r);
	ALBEDO = mix(COLOR.rgb*(0.68+0.39*soil+0.23*gravel),vec3(1.0,0.64,0.73),petals);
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
