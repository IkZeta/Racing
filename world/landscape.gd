extends Node3D
# Paisaje de la isla. El mapa decide alturas y permisos, el decorado no tiene colisión.
const Map = preload("res://world/map.gd")
const Daylight = preload("res://daylight.gd")
const Mirror = preload("res://landscape_reflection.gd")
const UP := Vector3.UP
const GROUND := """
shader_type spatial;
render_mode specular_disabled;
uniform sampler2D pattern : repeat_enable, filter_linear_mipmap;
uniform sampler2D stones : repeat_enable, filter_linear_mipmap;
varying vec3 at;
varying vec3 face;
varying float slope;
// Bloques de roca con grietas. stones: borde, tono de cada bloque y relieve.
vec3 blocks(vec2 q) {
	vec2 h = texture(stones,q).rg;
	float over = texture(stones,q+vec2(0.0,0.012)).r;
	return vec3(h.x,h.y,h.x-over);
}
vec3 cliffs(vec3 p, vec3 n, float size) {
	float side = smoothstep(0.35,0.65,abs(n.x)/(abs(n.x)+abs(n.z)+0.001));
	vec3 wall = mix(blocks(p.xy*size*vec2(1.0,0.72)),blocks(p.zy*size*vec2(1.0,0.72)),side);
	return mix(wall,blocks(p.xz*size),smoothstep(0.62,0.82,n.y));
}
void vertex() {
	at = VERTEX;
	face = NORMAL;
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
	// Matas y briznas solo cerca de la cámara, para no centellear a lo lejos.
	float close = 1.0-smoothstep(45.0,130.0,-VERTEX.z);
	float near = 1.0-smoothstep(14.0,48.0,-VERTEX.z);
	float tufts = texture(pattern,p*0.0125).r;
	float blades = texture(pattern,p*vec2(0.085,0.052)).r;
	float turf = smoothstep(0.40,0.62,tufts*0.6+blades*0.4);
	base *= 1.0+meadow*(close*(tufts-0.5)*0.34+near*(turf-0.5)*0.26);
	base += meadow*near*smoothstep(0.66,0.80,blades)*vec3(0.10,0.12,0.02);
	// Calvas de tierra en los prados y flores sueltas junto a la cámara.
	float bare = meadow*smoothstep(0.66,0.86,tufts*0.45+light*0.55)*(0.35+0.65*smoothstep(0.02,0.12,slope));
	base = mix(base,vec3(0.46,0.35,0.20)*(0.75+0.45*blades),bare*0.55);
	float bloom = meadow*near*smoothstep(0.86,0.94,grass)*smoothstep(0.45,0.7,clusters);
	base = mix(base,mix(vec3(1.0,0.93,0.70),vec3(0.98,0.62,0.42),light),bloom*0.8);
	// Bajo los cerezos asoma la hierba entre los pétalos caídos.
	float fallen = smoothstep(0.02,0.07,COLOR.b-COLOR.g)*smoothstep(0.06,0.20,COLOR.r-COLOR.g);
	float carpet = smoothstep(0.34,0.62,blades*0.55+tufts*0.45);
	vec3 shade = mix(vec3(0.30,0.50,0.22),COLOR.rgb,mix(0.62,carpet,close));
	base = mix(base,shade*(0.76+0.26*grass),fallen);
	vec2 wall = vec2(p.x*0.87+p.y*0.66,at.y);
	float stone = texture(pattern,wall*vec2(0.002,0.00067)).r;
	float veins = texture(pattern,wall*vec2(0.0042,0.013)).r;
	float ledge = sin(at.y*1.6 + stone*6.0 + veins*0.7);
	vec3 rock = mix(vec3(0.16,0.20,0.27), vec3(0.55,0.51,0.47),stone);
	// El tono del vértice distingue la caliza gris del basalto del volcán.
	float basalt = smoothstep(0.0,0.09,COLOR.r-COLOR.g);
	rock = mix(rock,mix(vec3(0.10,0.06,0.08),vec3(0.33,0.19,0.17),stone),basalt);
	rock *= 0.8+veins*0.31+ledge*0.09;
	vec3 big = cliffs(at,face,0.021);
	vec3 small = cliffs(at+vec3(3.7),face,0.085);
	rock *= 0.70+0.42*big.y+0.30*smoothstep(0.02,0.22,big.x)+close*(0.22*small.y-0.11);
	rock *= 1.0-0.30*close*(1.0-smoothstep(0.0,0.14,small.x));
	rock += (big.z*0.42+small.z*0.24*close)*vec3(1.0,0.96,0.88);
	rock = max(rock,vec3(0.03,0.04,0.06));
	float moss = smoothstep(0.45,0.64,light*0.45+stone*0.55-slope*0.39);
	moss *= (1.0-smoothstep(38.0,62.0,at.y))*(1.0-basalt);
	rock = mix(rock,lawn*vec3(0.58,0.70,0.77)*(1.0+close*(turf-0.5)*0.3),moss);
	// Roca en las montañas y en cualquier talud fuerte. La nieve conserva su color.
	float snow = smoothstep(0.78,0.92,COLOR.b)*(1.0-smoothstep(0.55,0.8,slope));
	float sand = smoothstep(0.16,0.27,COLOR.r-COLOR.b)*(1.0-meadow)*(1.0-fallen);
	float cliff = max(COLOR.a,smoothstep(0.13,0.30,slope)*(1.0-0.7*sand));
	ALBEDO = mix(mix(base,rock,cliff),vec3(0.86,0.93,1.0)*(0.82+0.2*light),snow);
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

const SEA := """
shader_type spatial;
render_mode unshaded;
uniform sampler2D pattern : repeat_enable, filter_linear_mipmap;
varying vec2 world;
void vertex() { world = VERTEX.xz; }
void fragment() {
	// COLOR.r mide la distancia a la orilla: 0 en la arena, 1 a cuarenta metros.
	float away = COLOR.r;
	vec2 p = world*vec2(0.008,0.018);
	float swell = texture(pattern,p + vec2(0.0,TIME*0.005)).r;
	float chop = texture(pattern,p.yx*2.4 - vec2(TIME*0.011,0.0)).r;
	float waves = swell*0.64 + chop*0.36;
	float reef = texture(pattern,world*0.00085).r;
	vec3 deep = mix(vec3(0.01,0.34,0.74),vec3(0.02,0.62,0.82),reef*0.7+waves*0.3);
	vec3 water = mix(vec3(0.30,0.93,0.82),deep,smoothstep(0.03,0.72,away+0.18*(reef-0.5)));
	float grazing = pow(1.0-clamp(dot(VIEW,NORMAL),0.0,1.0),5.0);
	water = mix(water,vec3(0.42,0.8,1.0),grazing*0.48);
	// Tres frentes de espuma que avanzan hacia la playa y rompen.
	float front = fract(away*7.0 + TIME*0.11 + swell*0.9);
	float roller = smoothstep(0.76,0.93,front)*(1.0-smoothstep(0.95,1.0,front))*(1.0-smoothstep(0.16,0.42,away));
	float wash = 1.0-smoothstep(0.035,0.085,away+0.05*(chop-0.5)+0.014*sin(TIME*1.2+swell*9.0));
	float foam = clamp(max(wash,roller*smoothstep(0.3,0.6,chop)),0.0,1.0);
	foam = max(foam,smoothstep(0.74,0.90,waves));
	ALBEDO = mix(water,vec3(0.93,1.0,1.0),foam);
}
"""

# Tierra pisada: roderas, lomo con hierba, guijarros y manchas húmedas. La silueta
# del borde no cambia. La arboleda suma pétalos y la cornisa, losas de piedra clara.
const TRAIL := """
shader_type spatial;
render_mode specular_disabled, cull_disabled;
uniform sampler2D pattern : repeat_enable, filter_linear_mipmap;
uniform sampler2D stones : repeat_enable, filter_linear_mipmap;
varying vec2 world;
float area(vec2 p, vec2 low, vec2 high, float soft) {
	vec2 a = smoothstep(low-vec2(soft),low+vec2(soft),p)*(vec2(1.0)-smoothstep(high-vec2(soft),high+vec2(soft),p));
	return a.x*a.y;
}
void vertex() { world = VERTEX.xz; }
void fragment() {
	vec2 at = vec2(world.x,-world.y);
	float orchard = area(at,vec2(-810.0,195.0),vec2(-535.0,312.0),18.0);
	float ridge = area(at,vec2(808.0,678.0),vec2(960.0,764.0),14.0);
	float close = 1.0-smoothstep(18.0,75.0,-VERTEX.z);
	float soil = texture(pattern,world*0.013).r;
	float broad = texture(pattern,world*0.0021).r;
	float gravel = texture(pattern,world*0.15).r;
	float edge = abs(UV.x)*2.0 + 0.5*(soil-0.5) + 0.22*(gravel-0.5);
	float across = UV.x + 0.05*(broad-0.5);
	float rut = 1.0-smoothstep(0.02,0.11,abs(abs(across)-0.19));
	float crown = 1.0-smoothstep(0.02,0.12,abs(across));
	vec3 earth = mix(vec3(0.68,0.47,0.25),vec3(0.88,0.71,0.44),soil*0.6+broad*0.4);
	earth = mix(earth,mix(vec3(0.50,0.45,0.41),vec3(0.80,0.74,0.64),soil),ridge*0.75);
	earth *= (0.74+0.34*gravel)*(1.0-0.24*rut);
	earth = mix(earth,earth*vec3(0.66,0.61,0.60),smoothstep(0.55,0.85,broad)*(0.35+0.45*rut));
	// Guijarros sueltos, con luz arriba y sombra en la junta.
	vec2 grit = texture(stones,world*0.55).rg;
	float lift = grit.r-texture(stones,world*0.55+vec2(0.0,0.014)).r;
	float pebble = smoothstep(0.08,0.24,grit.r)*smoothstep(0.60,0.72,grit.g)*(1.0-0.75*rut)*close;
	earth = mix(earth,mix(vec3(0.52,0.47,0.42),vec3(0.86,0.80,0.69),gravel)*(1.0+lift),pebble*0.8);
	// Losas gastadas en la cornisa.
	vec2 slab = texture(stones,world*0.10).rg;
	float joint = 1.0-smoothstep(0.02,0.12,slab.r);
	float paved = ridge*smoothstep(0.30,0.55,slab.g);
	earth = mix(earth,vec3(0.70,0.67,0.61)*(0.72+0.30*slab.g+0.18*gravel)*(1.0-0.42*joint),paved*0.8);
	// Hierba en el lomo y en los bordes.
	float turf = smoothstep(0.60,0.82,soil*0.45+gravel*0.35+0.22*crown+0.42*smoothstep(0.58,0.92,edge)-0.25*paved);
	earth = mix(earth,mix(vec3(0.20,0.40,0.14),vec3(0.52,0.66,0.22),gravel),turf*0.72);
	// Pétalos posados, más densos lejos de las roderas.
	float fleck = texture(pattern,world*0.071+vec2(0.37)).r;
	float petals = orchard*smoothstep(0.70,0.82,fleck+0.16*(soil-0.5)+0.12*smoothstep(0.3,0.9,edge)-0.10*rut);
	earth = mix(earth,mix(vec3(0.96,0.56,0.68),vec3(1.0,0.86,0.89),gravel),petals*0.88);
	ALBEDO = earth;
	ALPHA = 1.0-smoothstep(0.86,0.97,edge);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
"""

# Pétalos en el aire. NORMAL lleva la esquina de cada uno y COLOR.a su fase. La caída
# se calcula en la GPU y se repite cada nueve metros.
const PETALS := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
void vertex() {
	float phase = COLOR.a;
	float turn = TIME*(1.3+1.9*phase)+phase*40.0;
	float y = mod(VERTEX.y-TIME*(0.7+0.5*phase),9.0);
	vec3 corner = NORMAL*0.13*smoothstep(0.0,0.5,y)*(1.0-smoothstep(8.2,9.0,y));
	corner = vec3(corner.x,corner.z*sin(turn),corner.z*cos(turn));
	VERTEX = vec3(VERTEX.x+1.2*sin(TIME*0.7+phase*31.0),y,VERTEX.z+0.9*cos(TIME*0.9+phase*23.0))+corner;
	NORMAL = vec3(0.0,1.0,0.0);
}
void fragment() { ALBEDO = COLOR.rgb; }
"""

# Tela al viento. El mástil queda en x = 0 y no se mueve.
const CLOTH := """
shader_type spatial;
render_mode specular_disabled, cull_disabled;
void vertex() {
	float loose = max(VERTEX.x-0.12,0.0);
	float phase = TIME*4.6+MODEL_MATRIX[3].x*0.7;
	VERTEX.z += loose*(0.30*sin(phase-VERTEX.x*2.4+VERTEX.y*0.9)+0.10*sin(phase*1.9+VERTEX.y*2.1));
}
void fragment() {
	ALBEDO = pow(COLOR.rgb,vec3(2.2));
	ROUGHNESS = 0.9;
}
"""

# Roca suelta: farallones, arcos y peñas con hierba en la parte alta.
const ROCK := """
shader_type spatial;
render_mode specular_disabled;
uniform sampler2D pattern : repeat_enable, filter_linear_mipmap;
uniform sampler2D stones : repeat_enable, filter_linear_mipmap;
varying vec3 at;
varying vec3 face;
varying float up;
// Bloques de roca con grietas. stones: borde, tono de cada bloque y relieve.
vec3 blocks(vec2 q) {
	vec2 h = texture(stones,q).rg;
	float over = texture(stones,q+vec2(0.0,0.012)).r;
	return vec3(h.x,h.y,h.x-over);
}
vec3 cliffs(vec3 p, vec3 n, float size) {
	float side = smoothstep(0.35,0.65,abs(n.x)/(abs(n.x)+abs(n.z)+0.001));
	vec3 wall = mix(blocks(p.xy*size*vec2(1.0,0.72)),blocks(p.zy*size*vec2(1.0,0.72)),side);
	return mix(wall,blocks(p.xz*size),smoothstep(0.62,0.82,n.y));
}
void vertex() {
	at = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	face = normalize(mat3(MODEL_MATRIX)*NORMAL);
	up = face.y;
}
void fragment() {
	vec2 wall = vec2(at.x*0.77+at.z*0.58,at.y);
	float cracks = texture(pattern,wall*vec2(0.012,0.026)).r;
	float grain = texture(pattern,(wall+at.zy*0.31)*0.09).r;
	float bed = smoothstep(0.75,0.98,sin(wall.y*2.1+wall.x*0.12+cracks*2.0))*0.13;
	vec3 big = cliffs(at,face,0.05);
	float calm = 1.0-0.8*smoothstep(120.0,300.0,-VERTEX.z);
	vec3 stone = COLOR.rgb*(0.50+0.26*cracks+0.18*grain+bed+0.15+0.08+calm*(0.30*big.y-0.15+0.16*smoothstep(0.02,0.2,big.x)-0.08));
	stone += big.z*0.35*calm;
	float moss = smoothstep(0.42,0.75,up+0.45*(cracks-0.5))*COLOR.a;
	ALBEDO = mix(stone,mix(vec3(0.12,0.36,0.12),vec3(0.48,0.66,0.16),grain),moss);
}
"""

const FALL := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D pattern : repeat_enable, filter_linear_mipmap;
void fragment() {
	// UV.x cruza el salto. UV.y cuenta metros desde el pie.
	float streak = texture(pattern,vec2(UV.x*0.34,UV.y*0.009+TIME*0.085)).r;
	float fine = texture(pattern,vec2(UV.x*0.9,UV.y*0.022+TIME*0.17)).r;
	float white = smoothstep(0.34,0.66,streak*0.6+fine*0.4);
	white = max(white,1.0-smoothstep(0.0,3.5,UV.y));
	ALBEDO = mix(vec3(0.16,0.66,0.86),vec3(0.93,1.0,1.0),white);
	ALPHA = 1.0-smoothstep(0.38,0.5,abs(UV.x)+0.16*(fine-0.5));
	ALPHA_SCISSOR_THRESHOLD = 0.45;
}
"""

const SMOKE := """
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
varying float tone;
void vertex() {
	// COLOR.a guarda la fase de cada bocanada. Crece y deriva con el viento.
	float age = fract(COLOR.a+TIME*0.028);
	tone = age;
	float swell = 0.35+2.1*age;
	VERTEX = VERTEX*swell*smoothstep(0.0,0.08,age)*(1.0-smoothstep(0.75,1.0,age));
	VERTEX += vec3(66.0*age*age+3.0*sin(age*19.0+COLOR.a*40.0),104.0*age,-24.0*age*age);
}
void fragment() {
	float light = 0.5+0.5*NORMAL.y;
	vec3 ember = mix(vec3(1.0,0.42,0.12),vec3(0.35,0.28,0.36),smoothstep(0.0,0.16,tone));
	ALBEDO = mix(ember,mix(vec3(0.42,0.38,0.47),vec3(0.86,0.86,0.92),light),smoothstep(0.08,0.5,tone));
	// El borde se deshace para que cada bocanada no muestre sus caras.
	float facing = clamp(dot(normalize(NORMAL),normalize(VIEW)),0.0,1.0);
	ALPHA = smoothstep(0.05,0.8,facing)*mix(0.85,0.3,tone);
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
var stones := _stones()
var dome := MeshInstance3D.new()
var mirror: Mirror
var rng := RandomNumberGenerator.new()
var road := Map.highway()
var props := preload("res://world/props.gd").new(self)


# Celdas repetibles: distancia a la grieta en rojo y tono del bloque en verde.
static func _stones() -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.seed = 71
	noise.frequency = 0.032
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	noise.cellular_jitter = 1.0
	noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	var edge := noise.get_seamless_image(256, 256)
	noise.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	var tone := noise.get_seamless_image(256, 256)
	edge.convert(Image.FORMAT_L8)
	tone.convert(Image.FORMAT_L8)
	var a := edge.get_data()
	var b := tone.get_data()
	var both := PackedByteArray()
	both.resize(a.size() * 2)
	for i in a.size():
		both[i * 2] = a[i]
		both[i * 2 + 1] = b[i]
	var image := Image.create_from_data(256, 256, false, Image.FORMAT_RG8, both)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func paint(code: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = code
	mat.set_shader_parameter("pattern",pattern)
	if code.contains("sampler2D stones"):
		mat.set_shader_parameter("stones",stones)
	return mat


func light(scenery: Node3D, clouds: Node3D) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 1400.0
	sphere.height = 2800.0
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
		var ground := Map.probe(hero.pos, false, hero.y).y
		var strength := 1.0-smoothstep(4.0,20.0,absf(hero.y-ground))
		mirror.follow(camera,Plane(UP,ground),0.0 if hero.mode == "dig" else strength)


# Ceniza junto a la lava y alrededor del volcán.
static func ash(p: Vector2, hot: float) -> float:
	return maxf(1.0 - smoothstep(6.0, 34.0, hot), 1.0 - smoothstep(112.0, 158.0, p.distance_to(Map.VOLCANO)))


# Bosques de cerezos: el tramo norte de la isla, la última curva del cabo y la
# arboleda del desvío oeste.
static func blossom(p: Vector2) -> float:
	if p.x < -440.0:
		if p.x < -900.0 or p.y < 130.0 or p.y > 370.0:
			return 0.0
		return (1.0 - smoothstep(30.0, 58.0, Map.line_distance(Map.ORCHARD, p))) * smoothstep(-850.0, -805.0, p.x) * (1.0 - smoothstep(-530.0, -500.0, p.x))
	var cape := smoothstep(18.0, 50.0, p.x) * (1.0 - smoothstep(125.0, 160.0, p.x)) * smoothstep(1262.0, 1290.0, p.y) * (1.0 - smoothstep(1462.0, 1492.0, p.y))
	return cape if p.y > 1000.0 else smoothstep(-70.0, -25.0, p.x) * smoothstep(590.0, 625.0, p.y) * (1.0 - smoothstep(815.0, 860.0, p.y)) * (1.0 - smoothstep(190.0, 235.0, p.x))


# Repite una malla en grupos de 120 m para descartar los que no se ven.
# near y far limitan la distancia de dibujo de cada grupo.
func batch(source: MeshInstance3D, placements: Array, reflect := true, near := 0.0, far := 0.0) -> void:
	var cells := {}
	for place: Transform3D in placements:
		cells.get_or_add(Vector2i((Vector2(place.origin.x, place.origin.z) / 120.0).floor()), []).append(place)
	for group: Array in cells.values():
		var data := PackedFloat32Array()
		for t: Transform3D in group:
			var b := t.basis
			data.append_array([b.x.x, b.y.x, b.z.x, t.origin.x, b.x.y, b.y.y, b.z.y, t.origin.y, b.x.z, b.y.z, b.z.z, t.origin.z])
		var instances := MultiMesh.new()
		instances.transform_format = MultiMesh.TRANSFORM_3D
		instances.mesh = source.mesh
		instances.instance_count = group.size()
		instances.buffer = data
		var cluster := MultiMeshInstance3D.new()
		cluster.multimesh = instances
		cluster.material_override = source.material_override
		cluster.cast_shadow = source.cast_shadow
		cluster.visibility_range_begin = near
		cluster.visibility_range_end = far
		if reflect:
			cluster.layers |= Mirror.SCENERY
		add_child(cluster)


func plant() -> void:
	props.build()


func pylons(places: Array) -> void:
	props.pylons(places)


func animate(clock: float) -> void:
	props.animate(clock)
