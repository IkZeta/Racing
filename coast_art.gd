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
const NAVY := Color("203957")
const CANVAS := Color("fff7dd")
const TEAK := Color("c08a55")
const WIND := Vector3(0.8, 0, 0.6)
const SEA_LEVEL := -8.6
# Margen libre entre las boyas y cualquier espuma de los islotes.
const FOAM_GAP := 1.3
# s, distancia lateral, escala y rumbo. De la orilla del canal al horizonte.
const FLEET := [Vector4(70, 53, 0.62, 0.25), Vector4(101, 66, 0.85, -0.35),
	Vector4(143, 62, 0.7, 2.8), Vector4(181, 55, 0.6, 0.5),
	Vector4(84, 84, 1.15, 2.6), Vector4(119, 90, 1.3, 0.2), Vector4(160, 86, 1.1, -0.4),
	Vector4(62, 108, 1.0, 0.7), Vector4(107, 113, 1.45, 3.0), Vector4(173, 109, 1.2, 2.5)]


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
	_headland_rocks(t)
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
	float pockets = texture(pattern,uv*vec2(0.006,0.008)).r;
	float moss = smoothstep(0.57,0.77,pockets*0.68 + cracks*0.24 + grain*0.08);
	vec3 rock = COLOR.rgb*(0.60+0.34*cracks+0.21*grain+band);
	ALBEDO = mix(rock,vec3(0.18,0.43,0.09)*(0.65+0.55*grain),moss*0.84);
	ROUGHNESS = 0.88;
}
""")
	# Copa sobre la bahía para que el faro sea reconocible en la aproximación.
	t._tower(_top(t, stacks[3]) + UP * 0.3)
	t._finish("FaroDelCanal")
	_plants(t, rng)
	for stack in stacks:
		var top := _top(t, stack)
		if stack.x == 165:
			continue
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
	_fleet(t)
	_breakers(t, stacks)


static func _boat_axis(t, boat: Vector4) -> Vector3:
	var out: Vector3 = t._right(boat.x)
	return UP.cross(out) * cos(boat.w) + out * sin(boat.w)


static func _boat_pos(t, boat: Vector4) -> Vector3:
	var at: Vector3 = t.pos(boat.x, boat.y)
	at.y = SEA_LEVEL
	return at


# Toda la flota comparte una malla y otra las estelas. UV.x guarda la fase del
# oleaje para que cada casco cabecee por separado sin nodos ni proceso.
static func _fleet(t) -> void:
	var uv := PackedVector2Array()
	for i in FLEET.size():
		_sailboat(t, FLEET[i], i)
		while uv.size() < t._v.size():
			uv.append(Vector2(i * 2.4, 0))
	var boats: MeshInstance3D = t._finish("Veleros", uv)
	boats.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	boats.extra_cull_margin = 1.5
	t._paint(boats, """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
void vertex() {
	// Balanceo proporcional a la altura, siempre a favor del mismo viento.
	float height = max(VERTEX.y + 8.6, 0.0);
	float roll = 0.035 + 0.022*sin(TIME*0.9 + UV.x);
	VERTEX.xz += vec2(0.8,0.6) * height * roll;
	VERTEX.y += 0.11*sin(TIME*1.3 + UV.x*1.7);
}
void fragment() {
	ALBEDO = pow(COLOR.rgb, vec3(2.2));
	// La lona deja pasar algo de sol por la cara en sombra.
	EMISSION = ALBEDO * 0.16;
	ROUGHNESS = 0.85;
}
""")
	var trail := PackedVector2Array()
	for boat in FLEET:
		trail.append_array(_wake(t, boat))
	var wakes: MeshInstance3D = t._finish("Estelas", trail)
	wakes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	t._paint(wakes, """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D pattern : repeat_enable, filter_linear_mipmap;
varying vec2 sea;
void vertex() { sea = VERTEX.xz; }
void fragment() {
	// UV.x cruza la estela y UV.y se aleja de la popa.
	float side = abs(UV.x);
	float noise = texture(pattern, vec2(UV.x*0.045, UV.y*0.24 - TIME*0.021)).r;
	float fine = texture(pattern, sea*0.022).r;
	float arms = smoothstep(0.56,0.80,side) * (1.0-smoothstep(0.86,1.0,side));
	float churn = (1.0-smoothstep(0.08,0.42,side)) * (1.0-smoothstep(0.1,0.75,UV.y));
	float crest = 0.65 + 0.35*sin(UV.y*46.0 - TIME*2.6 + side*5.0);
	float foam = (arms*crest + churn) * smoothstep(0.30,0.62,noise*0.7+fine*0.3);
	ALBEDO = vec3(0.90,1.0,1.0);
	ALPHA = clamp(foam,0.0,1.0) * pow(1.0-UV.y,1.3) * 0.9;
}
""")


static func _sailboat(t, boat: Vector4, index: int) -> void:
	var k := boat.z
	var at := _boat_pos(t, boat)
	var bow := _boat_axis(t, boat)
	var beam := bow.cross(UP)
	var lee := beam if beam.dot(WIND) > 0.0 else -beam
	var paint: Color = [Color("ff5236"), Color("009fc9"), Color("ffb52b"), Color("12a88f")][index % 4]
	var hull: Color = NAVY if index % 3 == 1 else CANVAS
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
				t._quad(rows[0][j], rows[1][j], rows[1][j+1], rows[0][j+1], bands[j], -bow)
				continue
			for i in 2:
				t._quad(last[i][j], rows[i][j], rows[i][j+1], last[i][j+1], bands[j], beam * (i * 2 - 1))
		if not last.is_empty():
			t._quad(last[0][3], rows[0][3], rows[1][3], last[1][3], TEAK.lightened(0.18))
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
		t._quad(a - low, b - low, b, a, CANVAS, wall)
		for j in 3:
			var pane: Vector3 = a.lerp(b, 0.2 + j * 0.27) + wall * 0.05 - UP * 0.35 * k
			var x := (b - a).normalized() * 0.27 * k
			var y := UP * 0.13 * k
			t._quad(pane - x - y, pane + x - y, pane + x + y, pane - x + y, NAVY, wall)
	t._quad(aft - half, aft + half, fore + half * 0.7, fore - half * 0.7, CANVAS.darkened(0.06))
	t._quad(aft - half - low, aft + half - low, aft + half, aft - half, TEAK, -bow)
	t._quad(fore - half * 0.7 - low, fore + half * 0.7 - low, fore + half * 0.7, fore - half * 0.7, CANVAS, bow)
	for j in 2:
		var seat := at + (bow * (-2.7 - j * 1.25) + beam * (0.62 - j * 1.1) + UP * 1.12) * k
		t._pole(seat, seat + UP * 0.95, 0.27, 0.2, paint if j == 0 else SUN, 5)
		t._puff(seat + UP * 1.18, Vector3.ONE * 0.2, Color("a9694a"), 5)
	# Los barcos grandes llevan un segundo palo a popa.
	var step := at + bow * 0.7 * k
	_rig(t, step, bow, lee, k, 12.5, 4.6, paint)
	if k > 1.12:
		_rig(t, at - bow * 3.3 * k, bow, lee, k, 8.2, 1.9, paint)
	var head := step + UP * 12.0 * k
	var stem := at + (bow * 5.8 + UP * 1.8) * k
	_sail(t, stem, stem.lerp(head, 0.94), at + (bow * 1.0 + lee + UP * 2.3) * k, lee * 0.75 * k, CANVAS, paint)
	var stays := [stem, at + (UP * 1.3 - bow * 5.1) * k,
		at + (bow * 0.4 + beam * 1.6 + UP * 1.2) * k, at + (bow * 0.4 - beam * 1.6 + UP * 1.2) * k]
	for stay in stays:
		t._pole(stay, head, 0.025 * k, 0.025 * k, NAVY, 3)
	var flag := head + UP * 0.75 * k
	t._tri(flag, flag - UP * 0.5 * k, flag + (WIND * 1.5 - UP * 0.3) * k, paint, beam)


static func _rig(t, step: Vector3, bow: Vector3, lee: Vector3, k: float, height: float, boom: float, paint: Color) -> void:
	t._pole(step + UP * k, step + UP * (height + 0.3) * k, 0.11 * k, 0.06 * k, TEAK, 5)
	var tack := step + (UP * 2.75 - bow * 0.12) * k
	var clew := tack + (lee * 0.24 - bow) * boom * k
	t._pole(tack, clew, 0.075 * k, 0.055 * k, TEAK, 4)
	_sail(t, tack + UP * 0.1 * k, step + UP * height * k, clew + UP * 0.1 * k, lee * boom * 0.15 * k, CANVAS, paint)


# Vela triangular abombada por paños, con dos franjas de color.
static func _sail(t, tack: Vector3, head: Vector3, clew: Vector3, belly: Vector3, cloth: Color, stripe: Color) -> void:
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
					t._tri(prev[j], prev[j+1], row[j], shade, belly)
				else:
					t._quad(prev[j], prev[j+1], row[j+1], row[j], shade, belly)
		prev = row


static func _wake(t, boat: Vector4) -> PackedVector2Array:
	var uv := PackedVector2Array()
	var axis := _boat_axis(t, boat)
	var beam := axis.cross(UP)
	var origin := _boat_pos(t, boat) + UP * 0.14 + axis * 4.6 * boat.z
	for i in 10:
		for j in 4:
			var points := []
			var coords := []
			for corner in [Vector2(j, i), Vector2(j + 1, i), Vector2(j + 1, i + 1), Vector2(j, i + 1)]:
				var place := Vector2(corner.x * 0.5 - 1.0, corner.y * 0.1)
				points.append(origin + (beam * place.x * (0.7 + 7.2 * place.y) - axis * 34.0 * place.y) * boat.z)
				coords.append(place)
			uv.append_array(_foam_quad(t, points, coords))
	return uv


# Las UV siguen a cada vértice aunque _tri invierta el orden de la cara.
static func _foam_quad(t, points: Array, coords: Array) -> PackedVector2Array:
	var uv := PackedVector2Array()
	t._quad(points[0], points[1], points[2], points[3], FOAM)
	for i in range(t._v.size() - 6, t._v.size()):
		uv.append(coords[points.find(t._v[i])])
	return uv


# Escollera al pie de los dos faros, solo en la cara que mira al mar.
static func _headland_rocks(t) -> void:
	for s in [46, 735]:
		var center: Vector3 = t.pos(s, 32)
		var out: Vector3 = t._right(s)
		for j in 15:
			var ray := out.rotated(UP, (j - 7) * 0.2)
			var root := center + ray * (17.2 + 1.5 * sin(j * 2.7))
			var r := 1.7 + 0.8 * sin(j * 4.1)
			root.y = -10.0
			var cap := root + UP * (2.7 + 1.5 * sin(j * 1.9 + s))
			t._pole(root, cap, r * 1.3, r * 0.72, REEF.lerp(BASALT, 0.5 + 0.5 * sin(j)), 6)
			t._puff(cap, Vector3(r * 0.72, 0.35, r * 0.72), LIMESTONE, 6)


# Rompientes: anillos en mar abierto, rocas del canal y orilla de arena.
static func _breakers(t, stacks: Array) -> void:
	var uv := PackedVector2Array()
	for stack in stacks:
		var center := _top(t, stack)
		uv.append_array(_foam_ring(t, center, stack.w * 1.24, stack.w * 1.43 + 2.8, false))
		uv.append_array(_foam_ring(t, center, stack.w * 0.95, stack.w * 1.28 + 1.1, true))
	for s in [46, 735]:
		uv.append_array(_foam_ring(t, t.pos(s, 32), 16.8, 23.5, false))
	for s in [106, 151]:
		var size := 0.68 if s == 106 else 1.0
		var shore: Vector3 = t._right(s)
		var side := (UP.cross(shore) + shore * 0.32).normalized()
		for end in [-1, 1]:
			var foot: Vector3 = t.sea_pos(s, Race.right_edge(s) + 10.2) + side * end * 7.4 * size
			uv.append_array(_foam_ring(t, foot, 3.7 * size, 4.5 * size + 1.3, true))
	for s in range(60, 196, 2):
		var points := []
		for corner in [Vector2(s, 16.2), Vector2(s, 21.4), Vector2(s + 2, 21.4), Vector2(s + 2, 16.2)]:
			var wave := 0.55 * sin(corner.x * 0.43) if corner.y > 20.0 else 0.0
			var p: Vector3 = t.pos(corner.x, Race.right_edge(corner.x) + corner.y + wave)
			p.y = SEA_LEVEL + 0.09
			points.append(p)
		uv.append_array(_foam_quad(t, points, [Vector2(0, s), Vector2(1, s), Vector2(1, s + 2), Vector2(0, s + 2)]))
	var foam: MeshInstance3D = t._finish("Rompientes", uv)
	foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	t._paint(foam, """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D pattern : repeat_enable, filter_linear_mipmap;
varying vec2 sea;
void vertex() { sea = VERTEX.xz; }
void fragment() {
	// UV.x va de la roca al mar abierto. La ola llega, rompe y se retira.
	float broad = texture(pattern, sea*0.012 + vec2(TIME*0.004,0.0)).r;
	float lace = texture(pattern, sea*0.045 - vec2(0.0,TIME*0.007)).r;
	float reach = 0.34 + 0.15*sin(TIME*1.15 + broad*9.0);
	float wash = 1.0-smoothstep(reach-0.16, reach+0.10, UV.x + (lace-0.5)*0.35);
	// Las crestas avanzan hacia la roca.
	float phase = fract(UV.x*1.5 + TIME*0.17 + broad*0.9);
	float roller = smoothstep(0.72,0.88,phase) * (1.0-smoothstep(0.90,1.0,phase));
	roller *= smoothstep(0.36,0.60,lace) * (1.0-smoothstep(0.65,1.0,UV.x));
	ALBEDO = mix(vec3(0.62,0.97,0.97), vec3(0.95,1.0,1.0), smoothstep(0.35,0.65,lace));
	ALPHA = clamp(wash*(0.62+0.38*lace) + roller*0.7, 0.0, 0.94);
}
""")


static func _foam_ring(t, center: Vector3, inner: float, outer: float, channel: bool) -> PackedVector2Array:
	var uv := PackedVector2Array()
	var count := 28
	for i in count:
		for band in 2:
			var points := []
			var coords := []
			for corner in [Vector2i(i, band), Vector2i(i, band + 1), Vector2i(i + 1, band + 1), Vector2i(i + 1, band)]:
				var angle: float = TAU * (corner.x % count) / count
				var rim := outer + 0.45 * sin(angle * 5.0 + center.x)
				var p := center + Vector3(cos(angle), 0, sin(angle)) * lerpf(inner, rim, corner.y / 2.0)
				p.y = SEA_LEVEL + 0.11
				if channel:
					var place := _locate(t, p)
					var gap: float = place.y - Race.right_edge(place.x)
					if place.x < 61.0 or place.x > 195.0 or gap < FOAM_GAP or gap > 10.0:
						break
					p.y = t.sea_pos(place.x, 0).y + 0.06
				points.append(p)
				coords.append(Vector2(corner.y / 2.0, corner.x))
			if points.size() == 4:
				uv.append_array(_foam_quad(t, points, coords))
	return uv


# Distancia y carril de un punto, para adaptar la espuma a la rampa del agua.
static func _locate(t, p: Vector3) -> Vector2:
	var s := 60.0
	var best := INF
	for i in range(60, 197, 4):
		var gap: Vector3 = p - t._center(i)
		gap.y = 0.0
		if gap.length_squared() < best:
			best = gap.length_squared()
			s = i
	for i in 6:
		var gap: Vector3 = p - t._center(s)
		s += clampf(gap.dot(UP.cross(t._right(s))) * 0.8, -4.0, 4.0)
	return Vector2(s, (p - t._center(s)).dot(t._right(s)))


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
		for k in 5:
			var dir := ray.rotated(UP, 0.15 * k)
			var bush := top + dir * (0.63 + 0.08 * sin(j * 3.5 + k)) * r
			var h := 0.64 + 0.34 * sin(1.7 * j + k * 0.9)
			t._puff(bush + UP * h, Vector3(1.2,h,1.14), LEAF.lerp(SUN, h*0.78), 5)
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
