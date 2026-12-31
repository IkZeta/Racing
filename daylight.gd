extends RefCounted
# Materiales comunes a la Copa del Alba y al mundo abierto.
const ASPHALT := """
shader_type spatial;
render_mode specular_disabled;
uniform sampler2D pattern : repeat_enable, filter_linear_mipmap;
uniform sampler2D landscape : filter_linear, repeat_disable;
uniform float reflection_weight = 0.0;
uniform bool highway = false;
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
	if (highway) {
		// UV.x abarca el ancho de la calzada, UV.y mide metros recorridos.
		float x = abs(UV.x);
		float aa = max(fwidth(x), 0.001);
		float line = 1.0 - smoothstep(0.005,0.005+aa,abs(x-0.428));
		float stripe = step(0.5,fract(UV.y/4.0));
		float dash = 1.0-smoothstep(0.004,0.004+aa,abs(x-0.223));
		float paint = max(line,dash*step(0.72,fract(UV.y/10.0)));
		float edge = smoothstep(0.45,0.45+aa,x);
		vec3 kerb = mix(vec3(0.015,0.49,0.54),vec3(0.9,0.89,0.72),stripe);
		ALBEDO = mix(mix(ALBEDO,vec3(0.86,0.87,0.79),paint),kerb,edge);
		EMISSION *= 1.0-max(edge,paint);
	}
	ROUGHNESS = 0.9;
}
"""

const SKY := """
shader_type spatial;
render_mode unshaded, cull_front, fog_disabled;
uniform float dusk = 0.0;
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
	vec3 sunset = mix(vec3(1.0,0.43,0.24),vec3(0.18,0.14,0.48),smoothstep(0.0,0.68,elevation));
	sky = mix(sky,sunset,dusk*0.85);
	cloud *= mix(vec3(1.0),vec3(1.0,0.70,0.59),dusk);
	ALBEDO = mix(sky,cloud,cover) + vec3(1.0,0.91,0.68)*(0.18*pow(sun,9.0)+0.54*pow(sun,84.0));
}
"""


static func pattern() -> ImageTexture:
	# Textura de ruido repetible para el asfalto, la vegetación, el agua y las nubes.
	var generator := RandomNumberGenerator.new()
	generator.seed = 539
	var data := PackedByteArray()
	data.resize(128 * 128)
	for i in data.size():
		data[i] = generator.randi() & 255
	var noise := Image.create_from_data(128, 128, false, Image.FORMAT_R8, data)
	noise.generate_mipmaps()
	return ImageTexture.create_from_image(noise)
