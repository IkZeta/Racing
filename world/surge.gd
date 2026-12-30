extends Node3D
# Presentación del corredor en el mundo: esfera agrietada al evolucionar, chispas del
# estallido y hojas o pétalos arrastrados por la velocidad. No cambia la carrera.
const Map = preload("res://world/map.gd")
const SECONDS := 1.3
const BREAK := 0.62
const SPARKS := 44
const LEAVES := 46
const GRIT := 26
const DUST := 16
const DUST_TIME := 0.5

const SHELL := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled;
uniform vec3 tint : source_color = vec3(0.6, 0.4, 1.0);
uniform float heat = 0.0;
uniform float fade = 1.0;
varying vec3 spot;
vec3 cell(vec3 p) {
	p = vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6)));
	return fract(sin(p) * 43758.5453);
}
void vertex() { spot = normalize(VERTEX) * 2.3; }
float wave(vec3 p) {
	return sin(p.x * 3.1 + sin(p.y * 2.3)) * sin(p.y * 2.7 + sin(p.z * 3.3)) * sin(p.z * 2.9 + sin(p.x * 2.1));
}
void fragment() {
	vec3 dir = normalize(spot);
	// Quiebra las grietas para que no formen un panal.
	vec3 spot2 = spot * 0.8 + 0.07 * vec3(sin(spot.y * 11.0), sin(spot.z * 13.0), sin(spot.x * 12.0));
	vec3 base = floor(spot2);
	float a = 9.0;
	float b = 9.0;
	for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) for (int z = -1; z <= 1; z++) {
		vec3 n = base + vec3(float(x), float(y), float(z));
		float d = distance(spot2, n + cell(n));
		if (d < a) { b = a; a = d; } else if (d < b) { b = d; }
	}
	float open = smoothstep(0.55 - 0.75 * heat, 0.75 - 0.55 * heat, 0.5 + 0.5 * wave(dir * 1.9));
	float gap = b - a;
	float crack = (1.0 - smoothstep(0.012, 0.03 + 0.03 * heat, gap)) * open;
	float halo = (1.0 - smoothstep(0.0, 0.16 + 0.12 * heat, gap)) * open * 0.4;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	// Cintas de luz que giran alrededor.
	float turn = atan(dir.z, dir.x);
	float belt = dir.y + 0.34 * sin(turn + TIME * 5.0) + 0.05 * sin(turn * 3.0 - TIME * 7.0);
	float ribbon = smoothstep(0.13, 0.0, abs(belt)) * (0.5 + 0.5 * sin(turn + TIME * 9.0));
	float second = dir.y - 0.42 + 0.3 * cos(turn - TIME * 4.0);
	ribbon = max(ribbon, 0.7 * smoothstep(0.08, 0.0, abs(second)) * (0.5 + 0.5 * cos(turn - TIME * 8.0)));
	vec3 rock = mix(vec3(0.13, 0.03, 0.20), mix(vec3(0.62, 0.22, 0.85), tint, 0.4), rim);
	vec3 glow = mix(vec3(1.0, 0.80, 0.45), vec3(1.0, 0.98, 0.90), heat);
	ALBEDO = mix(rock, mix(tint, vec3(0.93, 0.72, 1.0), 0.6), clamp(ribbon * 0.85 + rim * 0.3, 0.0, 1.0));
	ALBEDO = mix(ALBEDO, glow, clamp(crack + halo, 0.0, 1.0));
	ALPHA = fade * clamp(max(0.62 + 0.3 * rim, max(crack, ribbon * 0.95)), 0.0, 1.0);
}
"""

# Estela en V sobre el agua: dos brazos de espuma rota y el surco del centro.
const WAKE := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform float flow = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	float back = UV.y;
	float side = abs(UV.x * 2.0 - 1.0);
	vec2 p = vec2(UV.x * 9.0, back * 11.0 - flow);
	float grain = noise(p) * 0.6 + noise(p * 2.7) * 0.4;
	float arm = 0.07 + 0.80 * back;
	float width = 0.07 + 0.13 * back;
	float crest = 1.0 - smoothstep(0.0, width, abs(side - arm + (grain - 0.5) * 0.10));
	float churn = (1.0 - smoothstep(0.0, 0.11 + 0.07 * back, side)) * (1.0 - smoothstep(0.05, 0.6, back));
	float veil = (1.0 - smoothstep(arm - 0.1, arm, side)) * 0.35;
	float foam = max(crest * 1.25, max(churn, veil * grain)) * (1.0 - smoothstep(0.45, 1.0, back));
	foam = smoothstep(0.26, 0.6, foam * (0.12 + 1.45 * grain));
	ALBEDO = mix(vec3(0.42, 0.88, 0.98), vec3(0.97, 1.0, 1.0), foam);
	ALPHA = foam * 0.94;
}
"""

var shell := MeshInstance3D.new()
var sparks := MultiMeshInstance3D.new()
var leaves := MultiMeshInstance3D.new()
var grit := MultiMeshInstance3D.new()
var dust := MultiMeshInstance3D.new()
var _dust_age := 9.0
var _dust_power := 1.0
var _dust_tint := Color.WHITE
var _skin := ShaderMaterial.new()
var _ways := PackedVector3Array()
var _spots := PackedVector3Array()
var _turns := PackedFloat32Array()
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.seed = 90
	var ball := SphereMesh.new()
	ball.radial_segments = 32
	ball.rings = 16
	_skin.shader = Shader.new()
	_skin.shader.code = SHELL
	ball.material = _skin
	shell.mesh = ball
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shell.hide()
	add_child(shell)
	var shard := PrismMesh.new()
	shard.size = Vector3(0.16, 0.3, 0.05)
	_cloud(sparks, shard, SPARKS)
	var leaf := QuadMesh.new()
	leaf.size = Vector2(0.17, 0.11)
	_cloud(leaves, leaf, LEAVES)
	var chip := BoxMesh.new()
	chip.size = Vector3(0.07, 0.07, 0.34)
	_cloud(grit, chip, GRIT)
	var puff := SphereMesh.new()
	puff.radial_segments = 7
	puff.rings = 4
	puff.radius = 0.3
	puff.height = 0.6
	_cloud(dust, puff, DUST)
	for i in SPARKS:
		_ways.append(Vector3(_rng.randfn(), _rng.randfn() + 0.35, _rng.randfn()).normalized() * _rng.randf_range(3.0, 8.5))
	for i in LEAVES:
		_spots.append(Vector3(_rng.randf_range(-1, 1), _rng.randf(), _rng.randf()))
		_turns.append(_rng.randf_range(3.0, 9.0))


func _cloud(node: MultiMeshInstance3D, mesh: PrimitiveMesh, count: int) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.material = mat
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.use_colors = true
	node.multimesh.mesh = mesh
	node.multimesh.instance_count = count
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3.ONE * -40.0, Vector3.ONE * 80.0)
	node.hide()
	add_child(node)


static func wake() -> MeshInstance3D:
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(6.4, 9.5)
	sheet.center_offset = Vector3(0, 0.1, 4.1)
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = WAKE
	sheet.material = mat
	var node := MeshInstance3D.new()
	node.mesh = sheet
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.hide()
	return node


# Oscuridad violeta alrededor del corredor, de 0 a 1. La dibuja screen.gd.
static func gloom(age: float) -> float:
	return smoothstep(0.0, 0.18, age) * (1.0 - smoothstep(BREAK, SECONDS, age))


func evolve(age: float, at: Vector3, tint: Color) -> void:
	shell.visible = age < BREAK + 0.16
	sparks.visible = age >= BREAK and age < SECONDS
	if shell.visible:
		var grown := smoothstep(0.0, 0.16, age)
		var burst := smoothstep(BREAK, BREAK + 0.16, age)
		shell.position = at + Vector3.UP * 1.0
		# Late al ritmo de las grietas hasta romperse.
		shell.scale = Vector3.ONE * (3.5 * grown * (1.0 + 0.05 * sin(age * 38.0) * age) + 1.5 * burst)
		shell.rotation = Vector3(0.2, age * 1.6, 0.0)
		_skin.set_shader_parameter("tint", tint)
		_skin.set_shader_parameter("heat", smoothstep(0.08, BREAK, age))
		_skin.set_shader_parameter("fade", 1.0 - burst)
	if sparks.visible:
		var t := age - BREAK
		var gone := t / (SECONDS - BREAK)
		sparks.position = at + Vector3.UP
		for i in SPARKS:
			var where := _ways[i] * t * (1.35 - 0.5 * gone) + Vector3.DOWN * 4.0 * t * t
			var basis := Basis(_ways[i].normalized(), i + t * 9.0).scaled(Vector3.ONE * (1.25 - gone))
			sparks.multimesh.set_instance_transform(i, Transform3D(basis, where))
			sparks.multimesh.set_instance_color(i, [tint, Color("fff1b0"), Color("c79bff")][i % 3])


# Chispas a los pies durante el derrape. El color sube con la carga: blanco, azul y naranja.
func skid(level: int, side: float, at: Vector3, heading: float, clock: float) -> void:
	grit.visible = side != 0.0
	if not grit.visible:
		return
	grit.position = at
	grit.rotation = Vector3(0, -heading, 0)
	var tint: Color = [Color("fff6d8"), Color("4fd8ff"), Color("ff8a2a")][level]
	for i in GRIT:
		var t := fposmod(i * 0.381 + clock * (3.2 + 0.05 * i), 1.0)
		var foot := -0.36 if i % 2 else 0.36
		var where := Vector3(foot - side * t * (0.6 + 0.09 * (i % 7)), 0.08 + sin(PI * t) * (0.2 + 0.07 * (i % 5) + 0.12 * level), 0.35 + t * (1.5 + 0.12 * (i % 6)))
		var aim := Basis.looking_at(Vector3(side * 0.7, 0.35 - t, -1.6).normalized())
		grit.multimesh.set_instance_transform(i, Transform3D(aim.scaled(Vector3.ONE * ((1.0 + 0.35 * level) * (1.0 - t) + 0.01)), where))
		grit.multimesh.set_instance_color(i, tint.lerp(Color.WHITE, 0.5 * float(i % 3 == 0)))


# Corona de polvo o de agua al caer. Se expande y se deshace sola.
func thud(at: Vector3, tint: Color, power: float) -> void:
	dust.position = at
	_dust_age = 0.0
	_dust_tint = tint
	_dust_power = power


func settle(dt: float) -> void:
	_dust_age += dt
	dust.visible = _dust_age < DUST_TIME
	if not dust.visible:
		return
	var u := _dust_age / DUST_TIME
	for i in DUST:
		var way := Vector2.from_angle(TAU * i / DUST + 0.4 * sin(i * 5.0))
		var out := (0.35 + 1.9 * sqrt(u)) * _dust_power * (0.8 + 0.2 * sin(i * 3.0))
		var size := (0.35 + 0.9 * sqrt(u)) * (1.0 - u) * _dust_power + 0.01
		dust.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3(way.x * out, 0.12 + 0.5 * u * (0.6 + 0.4 * sin(i * 7.0)), way.y * out)))
		dust.multimesh.set_instance_color(i, _dust_tint)


# amount: fracción de hojas a la vista. Vienen de delante y pasan junto al corredor.
func drift(amount: float, at: Vector3, heading: float, speed: float, clock: float, pink: bool) -> void:
	leaves.visible = amount > 0.02
	if not leaves.visible:
		return
	leaves.position = at
	leaves.rotation = Vector3(0, -heading, 0)
	for i in LEAVES:
		var p := _spots[i]
		var t := fposmod(p.z + clock * (0.25 + speed * 0.022), 1.0)
		var away := Vector3(p.x * 5.5 + 0.5 * sin(clock * 2.0 + i), 0.3 + p.y * 4.2 + 0.3 * sin(clock * 3.0 + i * 1.7), lerpf(-20.0, 5.0, t))
		# Deja libre el cuerpo del corredor.
		away.x += signf(p.x) * 1.0
		var size := (1.0 if i < amount * LEAVES else 0.0) * sin(PI * t)
		var basis := Basis(Vector3(p.x, 1.0, p.z).normalized(), clock * _turns[i] + i).scaled(Vector3.ONE * maxf(size, 0.001))
		leaves.multimesh.set_instance_transform(i, Transform3D(basis, away))
		var tone := 0.5 + 0.5 * sin(i * 2.3)
		leaves.multimesh.set_instance_color(i, Color("ff9cc4").lerp(Color("ffe3ee"), tone) if pink else Color("6fbf3f").lerp(Color("d8e85a"), tone))
