extends Node3D
# Paisaje de la isla. El mapa decide alturas y permisos, el decorado no tiene colisión.
const Map = preload("res://world/map.gd")
const Track = preload("res://track.gd")
const Daylight = preload("res://daylight.gd")
const Mirror = preload("res://landscape_reflection.gd")
const UP := Vector3.UP
const GROUND := """
shader_type spatial;
render_mode specular_disabled;
uniform sampler2D pattern : repeat_enable, filter_linear_mipmap;
varying vec3 at;
varying float slope;
void vertex() {
	at = VERTEX;
	slope = 1.0 - NORMAL.y;
}
void fragment() {
	vec2 p = at.xz;
	float clusters = texture(pattern,p*0.00055).r;
	float light = texture(pattern,p*0.0026).r;
	float grass = texture(pattern,p*0.041).r;
	float meadow = smoothstep(0.06,0.22,COLOR.g-COLOR.r);
	vec3 lawn = mix(vec3(0.09,0.39,0.29), vec3(0.65,0.83,0.21), smoothstep(0.22,0.8,clusters*0.64+light*0.36));
	vec3 base = mix(COLOR.rgb,lawn,meadow)*(0.68+0.19*grass+0.18*light);
	vec2 wall = vec2(p.x*0.87+p.y*0.66,at.y);
	float stone = texture(pattern,wall*vec2(0.002,0.00067)).r;
	float veins = texture(pattern,wall*vec2(0.0042,0.013)).r;
	float ledge = sin(at.y*1.6 + stone*6.0 + veins*0.7);
	vec3 rock = mix(vec3(0.10,0.19,0.29), vec3(0.48,0.44,0.43),stone);
	rock *= 0.8+veins*0.31+ledge*0.09;
	float moss = smoothstep(0.45,0.64,light*0.45+stone*0.55-slope*0.39);
	rock = mix(rock,lawn*vec3(0.58,0.70,0.77),moss);
	ALBEDO = mix(base,rock,smoothstep(0.3,2.1,at.y+slope*3.0-1.0));
}
"""

const WATER := """
shader_type spatial;
render_mode unshaded;
uniform sampler2D pattern : repeat_enable, filter_linear_mipmap;
uniform sampler2D landscape : filter_linear, repeat_disable;
uniform float reflection_weight = 0.0;
varying vec2 world;
void vertex() { world = VERTEX.xz; }
void fragment() {
	vec2 p = world*vec2(0.006,0.013);
	float swell = texture(pattern,p+vec2(TIME*0.006,TIME*0.041)).r;
	float chop = texture(pattern,p*vec2(2.4,4.7)-vec2(TIME*0.018,TIME*0.035)).r;
	float ripple = sin(world.y*5.0 + TIME*3.1 + swell*8.0);
	vec2 delta = vec2(chop-0.5,swell-0.5+0.19*ripple);
	vec2 uv = vec2(SCREEN_UV.x,1.0-SCREEN_UV.y) + delta*vec2(0.026,0.063);
	float edge = smoothstep(0.28,0.47,abs(UV.x));
	vec3 sea = mix(vec3(0.01,0.33,0.66),vec3(0.03,0.83,0.78),clamp(swell*0.64+edge*0.55,0.0,1.0));
	float grazing = pow(1.0-clamp(dot(VIEW,NORMAL),0.0,1.0),3.0);
	sea = mix(sea,texture(landscape,uv).rgb,reflection_weight*(0.14+0.55*grazing));
	float glints = smoothstep(0.78,0.93,chop*0.55+swell*0.45+0.08*ripple);
	float foam = smoothstep(0.38,0.49,abs(UV.x)+0.11*delta.y);
	ALBEDO = mix(sea,vec3(0.85,1.0,1.0),max(foam,glints));
}
"""

const LAVA := """
shader_type spatial;
render_mode unshaded;
uniform sampler2D pattern : repeat_enable, filter_linear_mipmap;
varying vec2 world;
void vertex() { world = VERTEX.xz; }
void fragment() {
	vec2 p = world*vec2(0.0027,0.0016) + vec2(0.0,TIME*0.005);
	float wave = texture(pattern,p*0.57).r;
	vec2 drift = vec2(wave,texture(pattern,p*1.74).r)*0.004;
	float hot = texture(pattern,p + drift).r*0.56 + texture(pattern,p*2.7 + drift*3.0).r*0.28;
	hot += texture(pattern,world*0.035+drift).r*0.16 - smoothstep(0.3,0.5,abs(UV.x))*0.22;
	vec3 crust = mix(vec3(0.15,0.065,0.10),vec3(0.45,0.085,0.04),smoothstep(0.15,0.42,hot));
	vec3 fire = mix(vec3(1.0,0.15,0.018),vec3(1.0,0.93,0.32),smoothstep(0.41,0.78,hot));
	ALBEDO = mix(crust,fire,smoothstep(0.37,0.48,hot));
}
"""

var pattern := Daylight.pattern()
var dome := MeshInstance3D.new()
var mirror: Mirror
var rng := RandomNumberGenerator.new()
var road := Map.highway()


func paint(code: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = code
	mat.set_shader_parameter("pattern",pattern)
	return mat


func light(scenery: Node3D, clouds: Node3D) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 1010.0
	sphere.height = 2020.0
	dome.mesh = sphere
	dome.material_override = paint(Daylight.SKY)
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dome.layers |= Mirror.SCENERY
	clouds.add_child(dome)
	if DisplayServer.get_name() != "headless":
		mirror = Mirror.new()
		mirror.attach(scenery, [], ["Highway","River"])


func follow(camera: Camera3D, hero: Dictionary, clock: float) -> void:
	dome.position = camera.position
	dome.rotation.y = clock*0.0025
	if mirror:
		var ground := Map.probe(hero.pos).y
		var strength := 1.0-smoothstep(4.0,20.0,absf(hero.y-ground))
		mirror.follow(camera,Plane(UP,ground),0.0 if hero.mode == "dig" else strength)


# Los modelos se construyen una vez y se repiten con escalas y ángulos distintos.
func batch(source: MeshInstance3D, placements: Array, reflect := true) -> void:
	if placements.is_empty():
		return
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = source.mesh
	instances.instance_count = placements.size()
	for i in placements.size():
		instances.set_instance_transform(i,placements[i])
	var cluster := MultiMeshInstance3D.new()
	cluster.multimesh = instances
	cluster.material_override = source.material_override
	cluster.cast_shadow = source.cast_shadow
	if reflect:
		cluster.layers |= Mirror.SCENERY
	add_child(cluster)


func plant() -> void:
	rng.seed = 7346
	var model := Track.new()
	model._pattern = pattern
	model._rng.seed = 38
	var woods := [[],[]]
	var grass := []
	# En la ribera y en la subida a meta se despejan las entradas laterales.
	var paths := (Map.SOUTH+Map.NORTH).map(func(leg): return PackedVector2Array(leg[1]))
	for i in 550:
		var p := Vector2(rng.randf_range(-295,295),rng.randf_range(-10,915))
		var spot := Map.probe(p)
		if int(spot.x) != Map.LAND or p.distance_to(Map.GOAL)<40 or p.distance_to(Map.START)<40:
			continue
		if Map.line_distance(road,p)<13.0 or paths.any(func(path): return Map.line_distance(path,p)<11.0):
			continue
		_tree(woods,p,rng.randf_range(0.55,1.65))
	var total := Map.length_of(road)
	for s in range(22,int(total)-20,2):
		var p := Map.along(road,s)
		var ahead := (Map.along(road,s+1)-p).normalized()
		for sign_x in [-1,1]:
			var away := Vector2(ahead.y,-ahead.x)*float(sign_x)
			var verge := p + away*rng.randf_range(7.1,8.0)
			grass.append(Transform3D(Basis(UP,-atan2(ahead.x,ahead.y)),Map.world(verge,Map.probe(verge).y)))
			if s%12 != 2 or (p.y>412 and p.y<514):
				continue
			var foot := p + away*rng.randf_range(10.0,14.0)
			if Map.zone(foot) != Map.LAND or paths.any(func(path): return Map.line_distance(path,foot)<7.5):
				continue
			if sign_x == -1 and p.y < 395 and s%36 != 2:
				continue
			_tree(woods,foot,rng.randf_range(0.89,1.35))
	for kind in 2:
		model._tree(Vector3.ZERO,8.0,kind == 1)
		model._groves()
		var tree := model.get_child(-1) as MeshInstance3D
		var leaves := model._foliage.bake()
		batch(tree,woods[kind])
		batch(leaves,woods[kind],false)
		leaves.free()
	_shrubs(model,grass)
	_islands(model)
	model.free()


func _tree(woods: Array, p: Vector2, scale_factor: float) -> void:
	var pink := p.y > 493 and p.y < 756
	var basis := Basis(UP,rng.randf_range(-PI,PI)).scaled(Vector3.ONE*scale_factor)
	woods[int(pink)].append(Transform3D(basis,Map.world(p,Map.probe(p).y)))


func _shrubs(model: Node3D, grass: Array) -> void:
	for i in 42:
		var foot := Vector3(rng.randf_range(-0.56,0.56),-0.04,rng.randf_range(-1.1,1.1))
		var tip := foot + Vector3(rng.randf_range(-0.26,0.26),rng.randf_range(0.18,0.64),0)
		var tint := Color("227745").lerp(Color("b4d841"),rng.randf())
		model._tri(foot-Vector3.RIGHT*0.095,foot+Vector3.RIGHT*0.095,tip,tint,Vector3.BACK)
		if i%13 == 0:
			model._puff(tip,Vector3(0.105,0.075,0.105),Color("fff3b7") if i%2 else Color("fe7652"),4)
	var verge: MeshInstance3D = model._finish("Verge")
	verge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	verge.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	verge.material_override.vertex_color_use_as_albedo = true
	verge.material_override.vertex_color_is_srgb = true
	batch(verge,grass,false)


func _islands(model: Node3D) -> void:
	for i in 34:
		var angle := TAU*i/34.0
		var outward := Vector3(cos(angle),0,sin(angle))
		var coast := Vector3(0,-12,-450)+outward*minf(425.0/maxf(0.01,absf(outward.x)),590.0/maxf(0.01,absf(outward.z)))
		var height := rng.randf_range(24,128)*(0.72+0.24*sin(angle*5.0))
		for j in 5:
			var base := coast + outward.rotated(UP,j*1.047)*rng.randf_range(21,51)
			var top := base+UP*height*rng.randf_range(0.36,1.0)
			model._pole(base,top,48,18,Color("3a617c"),9)
			model._puff(top,Vector3(24,7,24),Color("63ac57"),9)
	var hills: MeshInstance3D = model._finish("Hills")
	hills.material_override = paint(GROUND)
	hills.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.remove_child(hills)
	add_child(hills)
	hills.layers |= Mirror.SCENERY
