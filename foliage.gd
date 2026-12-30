extends RefCounted
# Cada tarjeta contiene una ramita con hojas, no una copia del árbol entero.
# Las copas opacas del interior proyectan la sombra y ocultan los huecos.
const COUNT := 54
const SIZE := 96
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var coords := PackedVector2Array()

func crown(center: Vector3, radii: Vector3, tint: Color) -> void:
	var pink := tint.r > tint.g
	var shade := Color("913562") if pink else Color("145448")
	var sun := Color("ffdfed") if pink else Color("d7ed54")
	for i in COUNT:
		var y := 2.0 * (i + 0.5) / COUNT - 1.0
		var angle := i * 2.399963 + center.z
		var normal := Vector3(cos(angle), 0, sin(angle)) * sqrt(1.0 - y*y) + Vector3.UP*y
		var point := center + radii * normal * (0.95 + 0.08*sin(angle*7.0))
		var width := normal.cross(Vector3.UP).normalized().rotated(normal,angle*2.7)
		var height := normal.cross(width)
		var extent := radii.x * (0.38 + 0.105 * cos(angle*3.0))
		var light := clampf(0.52 + 0.43*y + 0.19*normal.x + 0.11*cos(angle*8.0),0,1)
		var color := shade.lerp(tint, smoothstep(0.05,0.65,light)).lerp(sun,0.86*smoothstep(0.56,1.0,light))
		for uv in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.DOWN]:
			var local := Vector2(uv) * 2.0 - Vector2.ONE
			vertices.append(point + (width*local.x + height*local.y)*extent)
			normals.append(normal)
			colors.append(color)
			coords.append(uv)


static func sprig() -> ImageTexture:
	var image := Image.create(SIZE,SIZE,false,Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3187
	for i in 65:
		var angle := i * 2.399963
		var axis := Vector2.from_angle(angle)
		var reach := 26.0 + 8.0 * cos(angle*5.0)
		var center := Vector2.ONE * (SIZE/2) + axis * (sqrt(i/65.0) * reach)
		var length := rng.randf_range(7.0,12.5)
		var hue := rng.randf_range(0.76,1.0)
		for y in range(int(center.y)-12, int(center.y)+14):
			for x in range(int(center.x)-12, int(center.x)+14):
				var offset := (Vector2(x,y)-center)/length
				var along := offset.dot(axis)
				var across := offset.cross(axis)
				if absf(across)*2.1 + along*along < 1:
					var v := hue + across*0.19 + along*0.06
					image.set_pixel(x,y,Color(v,v,v,1.0))
	image.fix_alpha_edges()
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func bake() -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = coords
	var leaves := MeshInstance3D.new()
	leaves.name = "LeafClusters"
	leaves.mesh = ArrayMesh.new()
	leaves.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = """
shader_type spatial;
render_mode cull_disabled, unshaded;
uniform float clear_near = 0.0;
uniform sampler2D sprig : filter_linear_mipmap, repeat_disable;
void vertex() {
	float gust = sin(VERTEX.x*0.54 + VERTEX.z*0.43 + TIME*1.7);
	VERTEX.xz += vec2(0.058,0.032)*gust*UV.y;
}
void fragment() {
	// Las hojas pegadas a la cámara se abren para no tapar al corredor.
	if (clear_near > 0.0) {
		// Lo que cuelga por encima de la cámara se abre desde más lejos.
		float over = smoothstep(0.0, 2.0, (INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).y);
		float reach = clear_near * (1.0 + 0.9 * over);
		float veil = smoothstep(reach * 0.45, reach, length(VERTEX));
		if (veil < 0.98 && fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) > veil) discard;
	}
	vec4 leaf = texture(sprig, UV);
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = 0.49;
	vec3 tint = COLOR.rgb * (0.70 + 0.32*leaf.r);
	ALBEDO = tint + vec3(0.045,0.038,0.016)*pow(1.0-abs(dot(VIEW,NORMAL)),3.0);
}
"""
	mat.set_shader_parameter("sprig", sprig())
	leaves.material_override = mat
	vertices.clear()
	colors.clear()
	normals.clear()
	coords.clear()
	return leaves
