extends RefCounted

# Detalle visual de la bahía. Todas las cotas se toman de la pista para
# conservar el borde de la carretera y la línea del agua en las dos rampas.
const Race = preload("res://race.gd")
const UP := Vector3.UP
const FOAM := Color("e6ffff")
const BASALT := Color("527480")
const LIMESTONE := Color("b1aba0")
const REEF := Color("366679")
const LEAF := Color("268957")
const SUN := Color("b3de44")


static func build(t) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 63157
	_wall(t, rng)
	# s, distancia desde las boyas, alto sobre el agua, radio del islote.
	var stacks := [Vector4(89, 15, 5, 6), Vector4(122, 21, 12, 9),
		Vector4(128, 12, 4, 4), Vector4(165, 21, 9, 8), Vector4(187, 14, 4, 5)]
	for stack in stacks:
		_islet(t, stack)
	for s in [106, 151]:
		_arch(t, s, 0.68 if s == 106 else 1.0)
	var rock: MeshInstance3D = t._finish("Farallones")
	# Moteado de la roca y líneas naturales de sedimentación. Se reutiliza
	# la textura de ruido ya cargada para el asfalto y el mar.
	t._paint(rock, """
shader_type spatial;
render_mode specular_disabled;
uniform sampler2D pattern : repeat_enable, filter_linear_mipmap;
varying vec3 p;
void vertex() { p = VERTEX; }
void fragment() {
	vec2 uv = vec2(p.x*0.77+p.z*0.58, p.y);
	float cracks = texture(pattern,uv*vec2(0.019,0.041)).r;
	float grain = texture(pattern,(uv+p.zy*0.31)*0.14).r;
	float bed = sin(uv.y*8.6+uv.x*0.37+cracks*1.6);
	float band = smoothstep(0.81,0.98,bed)*0.10;
	ALBEDO = COLOR.rgb*(0.78+0.21*cracks+0.19*grain+band);
	ROUGHNESS = 0.88;
}
""")
	_plants(t, rng)
	for stack in stacks:
		var top := _top(t, stack)
		_palm(t, top, stack.w * 0.69, stack.x)
		_palm(t, top - t._right(stack.x) * stack.w * 0.41, stack.w * 0.43, stack.x + 2.6)
	t._finish("Palmitos").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for s in [99, 137]:
		_cascade(t, s, rng)
	var falls: MeshInstance3D = t._finish("Cascadas")
	falls.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	t._paint(falls, """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D pattern : repeat_enable, filter_linear_mipmap;
varying vec3 p;
void vertex() { p = VERTEX; }
void fragment() {
	vec2 stream = vec2((p.x+p.z)*20.0, p.y*1.7 + TIME*9.0);
	float streak = texture(pattern, stream/128.0).r;
	ALBEDO = mix(COLOR.rgb, vec3(0.92,1.0,1.0), smoothstep(0.45,0.85,streak)*0.85);
}
""")


static func _wall(t, rng: RandomNumberGenerator) -> void:
	var previous: Array[Vector3] = []
	var beds := [Color("81be44"), LIMESTONE, Color("857e79"), Color("c3b294"), BASALT, REEF]
	for s in range(60, 197, 2):
		var lip: Vector3 = t.pos(s, Race.SHORE)
		var tide: Vector3 = t.sea_pos(s, Race.SHORE)
		var out: Vector3 = t._right(s)
		var foot := tide - UP * 0.42
		var section: Array[Vector3] = [lip]
		for depth in [0.07, 0.26, 0.39, 0.47, 0.82, 1.0]:
			var amount := float(depth) + rng.randf_range(-0.02, 0.02)
			var protrusion := rng.randf_range(0.04, 0.26) + amount * 0.14
			section.append(lip.lerp(foot, amount) + out * protrusion)
		if not previous.is_empty():
			for j in beds.size():
				var tint: Color = beds[j].darkened(rng.randf_range(0.0, 0.12))
				t._quad(previous[j], section[j], section[j+1], previous[j+1], tint, out)
		previous = section
		if s % 6 == 0 and lip.y > tide.y + 1.0:
			t._puff(tide + out * 0.16, Vector3(0.37, 0.51, 0.37), BASALT, 5)


static func _top(t, stack: Vector4) -> Vector3:
	var water: Vector3 = t.sea_pos(stack.x, Race.right_edge(stack.x) + stack.y)
	return water + UP * stack.z


static func _islet(t, stack: Vector4) -> void:
	var top := _top(t, stack)
	var r := stack.w
	var foot := Vector3(top.x, -10.0, top.z)
	var shelf := top - UP * stack.z * 0.62
	t._pole(foot, shelf, r * 1.29, r, REEF, 8)
	t._pole(shelf, top, r, r * 0.76, BASALT, 8)
	t._puff(top, Vector3(r * 0.79, 0.83, r * 0.78), SUN, 8)
	for j in 7:
		var ray := Vector3.RIGHT.rotated(UP, TAU * j / 7.0)
		var block := shelf + ray * 0.91 * r
		var cap := block + UP * (0.32 + 0.21 * sin(stack.x + j)) * stack.z
		t._pole(Vector3(block.x, -9.5, block.z), cap, r * 0.52, r * 0.28, BASALT, 6)
		t._puff(cap, Vector3(r * 0.3, 0.62, r * 0.3), SUN.lerp(LEAF, 0.38 + 0.24 * sin(j)), 6)


# Puente natural con la bóveda tallada a distinta altura en cada cara.
static func _arch(t, s: float, size: float) -> void:
	var shore: Vector3 = t._right(s)
	var tangent := UP.cross(shore)
	var side := (tangent + shore * 0.32).normalized()
	var back := side.cross(UP)
	var base: Vector3 = t.sea_pos(s, Race.right_edge(s) + 10.2)
	var prev: Array[Vector3] = []
	for j in 13:
		var angle := PI * j / 12.0
		var y := 3.2 + sin(angle) * 7.0
		var low := base + (side * cos(angle) * 5.2 + UP * y) * size
		var high := base + (side * cos(angle) * 9.6 + UP * (y + 3.7 + 0.71 * sin(j * 2.5))) * size
		var width := back * size * (2.1 + 0.41 * cos(j * 1.63))
		var row: Array[Vector3] = [low - width, low + width, high + width * 0.83, high - width * 0.85]
		if j == 0 or j == 12:
			var center := (low + high) / 2.0
			var foot := Vector3(center.x, -10.0, center.z)
			t._pole(foot, center + UP * size * 0.9, 5.3 * size, 3.55 * size, BASALT, 8)
			t._puff(high, Vector3(3.1, 0.95, 2.3) * size, SUN, 6)
		if not prev.is_empty():
			t._quad(prev[0], row[0], row[1], prev[1], REEF, -UP - side * cos(angle))
			t._quad(prev[1], row[1], row[2], prev[2], BASALT, back)
			t._quad(prev[2], row[2], row[3], prev[3], SUN, UP)
			t._quad(prev[3], row[3], row[0], prev[0], LIMESTONE, -back)
		if j % 2 == 0:
			t._puff(high, Vector3(2.55, 1.1, 2.2) * size, SUN.lerp(LEAF, 0.35 + sin(j) * 0.22))
		prev = row


static func _plants(t, rng: RandomNumberGenerator) -> void:
	for s in range(66, 192, 3):
		var lip: Vector3 = t.pos(s, Race.SHORE)
		var tide: Vector3 = t.sea_pos(s, Race.SHORE)
		if lip.y - tide.y < 0.8 or absf(s - 99) < 3.0 or absf(s - 137) < 3.0:
			continue
		var out: Vector3 = t._right(s)
		var along := UP.cross(out)
		# Enredaderas que se descuelgan por el talud sin bloquear el salto.
		var tuft := lip + out * 0.18 - UP * 0.11
		t._puff(tuft, Vector3(0.37, 0.29, 0.37), SUN, 5)
		for j in 3:
			var root := tuft + along * (j - 1) * 0.31 + out * 0.14
			var end := root + out * 0.13 - UP * rng.randf_range(0.44, 1.8)
			t._tri(root - along * 0.15, root + along * 0.15, end, LEAF, out)
			for k in 5:
				var pos := root.lerp(end, k * 0.17)
				var leaf := along * (0.25 if k % 2 == 0 else -0.25)
				var shade := LEAF.lerp(SUN, rng.randf_range(0.11, 0.79))
				t._tri(pos + UP * 0.11, pos + out * 0.05 + leaf, pos - UP * 0.24, shade, out)
	for s in range(39, 193, 5):
		var root: Vector3 = t.pos(s, -rng.randf_range(7.7, 9.2))
		var r := rng.randf_range(0.66, 1.41)
		t._puff(root, Vector3(1.11, 0.52, 1.32) * r, LIMESTONE, 6)
		t._puff(root + UP * 0.36 * r, Vector3(0.92, 0.37, 1.01) * r, LEAF, 6)
		for i in 8:
			var dir := Vector3.RIGHT.rotated(UP, TAU * i / 8.0)
			var base := root + dir * 0.41 * r
			var wing := dir.cross(UP) * 0.23
			var tip := root + (dir * 1.05 + UP * rng.randf_range(0.51, 1.2)) * r
			var tint := LEAF.lerp(SUN, rng.randf())
			t._tri(base - wing, tip, base + wing, tint, UP)
			if i % 3 == 0:
				t._puff(tip, Vector3(0.13, 0.2, 0.13), Color("ff7550") if i == 0 else Color("ffca4f"), 4)


static func _palm(t, foot: Vector3, height: float, phase: float) -> void:
	var lean := Vector3.RIGHT.rotated(UP, phase) * height * 0.24
	var crown := foot + UP * height + lean
	var elbow := foot.lerp(crown, 0.42) - lean * 0.41
	t._pole(foot, elbow, height * 0.061, height * 0.047, Color("83513a"))
	t._pole(elbow, crown, height * 0.047, height * 0.029, Color("bc8550"))
	for j in 9:
		var ray := Vector3.RIGHT.rotated(UP, TAU * j / 9.0 + phase)
		var span := ray.cross(UP) * height * 0.094
		var mid := crown + (ray * 0.24 + UP * (0.18 + 0.05 * sin(j))) * height
		var tip := crown + (ray * 0.53 - UP * (0.09 + 0.16 * sin(j))) * height
		for sign_side in [-1, 1]:
			var edge: Vector3 = mid + span * sign_side - UP * 0.069 * height
			var tint := SUN if sign_side < 0 else LEAF
			for normal in [UP, -UP]:
				t._tri(crown, mid, edge, tint, normal)
				t._tri(mid, edge, tip, tint, normal)


static func _cascade(t, s: float, rng: RandomNumberGenerator) -> void:
	var out: Vector3 = t._right(s)
	var tangent := UP.cross(out)
	for i in 9:
		var at := s + (i - 4) * 0.31
		var lip: Vector3 = t.pos(at, Race.SHORE)
		var foot: Vector3 = t.sea_pos(at, Race.SHORE)
		if lip.y - foot.y < 1.0:
			continue
		var source := lip - UP * 0.08 + out * 0.07
		var bend := source + out * 0.33 - UP * 0.22
		var mist := foot + out * rng.randf_range(0.46, 0.55)
		var width := tangent * rng.randf_range(0.17, 0.23)
		var tint := Color("40bfde").lerp(FOAM, rng.randf_range(0.05, 0.7))
		t._quad(source - width, source + width, bend + width, bend - width, FOAM, out)
		t._quad(bend - width, bend + width, mist + width, mist - width, tint, out)
		t._puff(mist, Vector3(0.23, rng.randf_range(0.12, 0.51), 0.23), FOAM, 5)
		for j in 3:
			var drop := mist + UP * rng.randf_range(0.15, 0.82) + width * rng.randf_range(-1, 1)
			t._puff(drop, Vector3(0.041, 0.063, 0.041), FOAM, 3)
