extends Node3D
# Terreno, agua, lava, cables, señales y objetos del mundo abierto.
const Landscape = preload("res://world/landscape.gd")
var landscape := Landscape.new()
const Map = preload("res://world/map.gd")
const BOLD = preload("res://fonts/OpenSans-ExtraBoldItalic.ttf")
const CELL := 4.0
const CHUNK := 40
const COLS := 160
const ROWS := 250
const ORIGIN := Vector2(-320, -36)
const WIND_LINES := 110

var minimap: ImageTexture
var _items := []
var _streaks: MultiMesh
var _paths := []
var _tunnel: Node3D
var _heights := PackedFloat32Array()
var _zones := PackedByteArray()


func build(items: Array) -> void:
	add_child(landscape)
	_sample()
	_terrain()
	_stream(Map.river(), Map.RIVER_HALF, Map.WATER_Y, Landscape.WATER)
	_stream(Map.lava(), Map.LAVA_HALF, Map.LAVA_Y, Landscape.LAVA)
	_sea()
	_roads()
	_wires()
	_wind()
	landscape.plant()
	_gates()
	_place(items)
	_dig_tunnel()


func _corner(x: int, y: int) -> Vector2:
	return ORIGIN + Vector2(x, y) * CELL


func _sample() -> void:
	_heights.resize((COLS + 1) * (ROWS + 1))
	_zones.resize(_heights.size())
	var image := Image.create(COLS, ROWS, false, Image.FORMAT_RGB8)
	for y in ROWS + 1:
		for x in COLS + 1:
			var p := _corner(x, y)
			var spot := Map.probe(p, true)
			var i := y * (COLS + 1) + x
			# Más allá del límite el terreno baja al mar.
			var out := maxf(absf(p.x) - 298.0, maxf(-18.0 - p.y, p.y - 928.0))
			_heights[i] = lerpf(spot.y, -6.0, smoothstep(0.0, 16.0, out))
			_zones[i] = int(spot.x)
			if x < COLS and y < ROWS:
				image.set_pixel(x, ROWS - 1 - y, [Color("5f9b49"), Color("38a5ee"), Color("ff6430"), Color("b4f5df"), Color("7c7088")][int(spot.x)])
	minimap = ImageTexture.create_from_image(image)


func _height(x: int, y: int) -> float:
	return _heights[clampi(y, 0, ROWS) * (COLS + 1) + clampi(x, 0, COLS)]


func _tint(x: int, y: int, slope: float) -> Color:
	var i := y * (COLS + 1) + x
	var p := _corner(x, y)
	var h := _heights[i]
	var grain := 0.5 + 0.5 * sin(p.x * 0.37 + sin(p.y * 0.21) * 2.0)
	match int(_zones[i]):
		Map.WATER: return Color("d9c281")
		Map.LAVA: return Color("4a2a2c")
		Map.WIND: return Color("a8d8cd").lerp(Color("8fbfc4"), grain)
		Map.WALL:
			var rock := Color("8a7a92").lerp(Color("66597a"), clampf(slope, 0.0, 1.0)).lerp(Color("9d8b98"), grain * 0.3)
			return rock.lerp(Color("eef3ff"), smoothstep(29.0, 36.0, h))
	if h < -1.5:
		return Color("e2cc8f")
	var grass := Color("6fb84d").lerp(Color("8fcb55"), grain)
	# Ceniza junto a la lava.
	if p.x > 40.0:
		grass = grass.lerp(Color("6b5a55"), 1.0 - smoothstep(20.0, 46.0, Map.line_distance(Map.lava(), p)))
	else:
		grass = grass.lerp(Color("e8d290"), 1.0 - smoothstep(20.0, 30.0, Map.line_distance(Map.river(), p)))
	return grass


func _terrain() -> void:
	var mat := landscape.paint(Landscape.GROUND)
	for cy in range(0, ROWS, CHUNK):
		for cx in range(0, COLS, CHUNK):
			var w := mini(CHUNK, COLS - cx)
			var d := mini(CHUNK, ROWS - cy)
			var points := PackedVector3Array()
			var normals := PackedVector3Array()
			var colors := PackedColorArray()
			var indices := PackedInt32Array()
			for y in range(cy, cy + d + 1):
				for x in range(cx, cx + w + 1):
					points.append(Map.world(_corner(x, y), _height(x, y)))
					var n := Vector3(_height(x - 1, y) - _height(x + 1, y), 2.0 * CELL, _height(x, y + 1) - _height(x, y - 1)).normalized()
					normals.append(n)
					colors.append(_tint(x, y, (1.0 - n.y) * 1.6))
			for y in d:
				for x in w:
					var a := y * (w + 1) + x
					var b := a + w + 1
					# Cara superior en sentido horario vista desde arriba.
					indices.append_array([a, b, a + 1, a + 1, b, b + 1])
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = points
			arrays[Mesh.ARRAY_NORMAL] = normals
			arrays[Mesh.ARRAY_COLOR] = colors
			arrays[Mesh.ARRAY_INDEX] = indices
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			_mesh(mesh, mat)


func _mesh(mesh: Mesh, mat: Material, at := Vector3.ZERO, parent: Node3D = self) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = at
	parent.add_child(node)
	return node


func _flat(color: Color, glow := 0.0, clear := false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if glow > 0.0:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if clear:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


# Cinta con la anchura del cauce y un disco en cada extremo. UV.y cuenta metros.
func _stream(line: PackedVector2Array, half: float, y: float, code: String) -> void:
	var mat := landscape.paint(code)
	var channel := _ribbon(line, half + 3.0, func(_p): return y, mat)
	channel.name = "River" if y == Map.WATER_Y else "Lava"
	for end in [line[0], line[-1]]:
		var disc := CylinderMesh.new()
		disc.top_radius = half + 3.0
		disc.bottom_radius = half + 3.0
		disc.height = 0.02
		disc.cap_bottom = false
		_mesh(disc, mat, Map.world(end, y - 0.03))


func _ribbon(line, half: float, level: Callable, mat: Material, asphalt := false) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var total := Map.length_of(line)
	var count := ceili(total / (1.5 if asphalt else 4.0))
	for i in count + 1:
		var s := total * i / count
		var p := Map.along(line, s)
		var ahead := (Map.along(line, minf(total, s + 5.0)) - Map.along(line, maxf(0.0, s - 5.0))).normalized()
		var side := Vector2(ahead.y, -ahead.x) * half
		for k in [-1, 1]:
			var q: Vector2 = p + side * k
			if asphalt:
				tool.set_color(Color("344255",0.85))
			tool.set_normal(Vector3.UP)
			tool.set_uv(Vector2(k * 0.5, s))
			tool.add_vertex(Map.world(q, level.call(q)))
		if i > 0:
			var a := i * 2
			for n in [a - 2, a, a - 1, a - 1, a, a + 1]:
				tool.add_index(n)
	return _mesh(tool.commit(), mat)


func _sea() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(2600, 2600)
	_mesh(plane, _flat(Color("1c86c9"), 1.0), Vector3(0, -3.2, -450))


func _roads() -> void:
	var mat := _flat(Color("ba9056"))
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var south: Array = Map.SOUTH[1][1]
	var north: Array = Map.NORTH[1][1]
	# Los caminos exteriores desembocan en el asfalto junto a la plaza.
	for line in [south, [Map.NORTH[0][1][0]] + north]:
		_ribbon(line, 4.5, func(p): return Map.probe(p).y + 0.045, mat)
	var road := Map.highway()
	road.insert(0,Vector2(0,-6))
	road.append(Vector2(0,908))
	var asphalt := landscape.paint(Landscape.Daylight.ASPHALT)
	asphalt.set_shader_parameter("highway", true)
	var surface := _ribbon(road,6.4,func(p): return Map.probe(p).y + 0.085,asphalt,true)
	surface.name = "Highway"
	for item in Map.CAUSEWAYS:
		var box := BoxMesh.new()
		box.size = Vector3(item[1].x - item[0].x, 1.2, Map.CAUSEWAY_HALF * 2.0)
		_mesh(box, _flat(Color("b9b0a6")), Map.world((item[0] + item[1]) / 2.0, -0.36))


func _batch(mesh: Mesh, transforms: Array, colors := []) -> MultiMesh:
	var cloud := MultiMesh.new()
	cloud.transform_format = MultiMesh.TRANSFORM_3D
	cloud.use_colors = not colors.is_empty()
	cloud.mesh = mesh
	cloud.instance_count = transforms.size()
	for i in transforms.size():
		cloud.set_instance_transform(i, transforms[i])
		if colors:
			cloud.set_instance_color(i, colors[i % colors.size()])
	var node := MultiMeshInstance3D.new()
	node.multimesh = cloud
	add_child(node)
	return cloud


func _box(size: Vector3, mat: Material) -> BoxMesh:
	var box := BoxMesh.new()
	box.size = size
	box.material = mat
	return box


func _wires() -> void:
	var spans := []
	var poles := []
	for line in Map.wires():
		for i in line.size():
			var top := Map.world(Vector2(line[i].x, line[i].z), line[i].y)
			if i % 2 == 0 or i == line.size() - 1:
				var ground := Map.probe(Vector2(line[i].x, line[i].z)).y
				var tall: float = line[i].y - ground + 2.4
				poles.append(Transform3D(Basis.from_scale(Vector3(1, tall, 1)), top + Vector3(1.5, 2.4 - tall / 2.0, 0)))
			if i > 0:
				var from := Map.world(Vector2(line[i - 1].x, line[i - 1].z), line[i - 1].y)
				var basis := Basis.looking_at(top - from) * Basis.from_scale(Vector3(1, 1, from.distance_to(top)))
				spans.append(Transform3D(basis, (from + top) / 2.0 + Vector3.UP * 2.1))
	_batch(_box(Vector3(0.2, 0.2, 1), _flat(Color("fff04a"), 1.0)), spans)
	_batch(_box(Vector3(0.45, 1, 0.45), _flat(Color("4a4f78"))), poles)


func _wind() -> void:
	var transforms := []
	for i in WIND_LINES:
		transforms.append(Transform3D.IDENTITY)
	_streaks = _batch(_box(Vector3(0.12, 0.12, 6.0), _flat(Color(0.88, 1.0, 0.96, 0.6), 1.0, true)), transforms)
	_paths = Map.canyons()


# Puerta con el color y el nombre de cada ruta en su entrada.
func _gates() -> void:
	for half in [Map.SOUTH, Map.NORTH]:
		for leg in half:
			var line: Array = leg[1]
			var at: Vector2 = line[1]
			var next: Vector2 = line[2]
			if half == Map.NORTH:
				at = line[0].move_toward(line[1], 8.0)
				next = line[1]
			elif leg[0] in ["water", "lava"]:
				at = line[1].move_toward(line[0], 24.0)
				next = line[1]
			elif leg[0] in ["wind", "air", "dig"]:
				at = line[1].move_toward(line[0], 18.0)
				next = line[1]
			var main: bool = leg == half[0]
			var title: String = "SENDERO" if not main and leg[0] == "land" else Map.ROUTES[leg[0]].name
			_arch(at, Map.bearing(at, next), Map.ROUTES[leg[0]].color, title, 8.0 if main else 5.0, 6.5)
	_arch(Map.START + Vector2(0, 5), 0.0, Color("55ffe2"), "SALIDA", 11.0, 8.0)
	_arch(Map.GOAL, 0.0, Color("ffdf45"), "META", 13.0, 10.0)
	# Columna de luz visible desde todo el mapa.
	var beam := CylinderMesh.new()
	beam.top_radius = 5.0
	beam.bottom_radius = 5.0
	beam.height = 220.0
	beam.cap_top = false
	beam.cap_bottom = false
	_mesh(beam, _flat(Color(1.0, 0.88, 0.3, 0.28), 1.0, true), Map.world(Map.GOAL, 110.0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var disc := CylinderMesh.new()
	disc.top_radius = Map.GOAL_RADIUS
	disc.bottom_radius = Map.GOAL_RADIUS
	disc.height = 0.1
	_mesh(disc, _flat(Color("ffe98a")), Map.world(Map.GOAL, 0.12))


func _arch(at: Vector2, heading: float, color: Color, label: String, half: float, height: float) -> void:
	var root := Node3D.new()
	add_child(root)
	root.position = Map.world(at, Map.probe(at).y)
	root.rotation.y = -heading
	var mat := _flat(color, 1.0)
	for side in [-1, 1]:
		_mesh(_box(Vector3(0.7, height, 0.7), mat), mat, Vector3(half * side, height / 2.0, 0), root)
	_mesh(_box(Vector3(half * 2.0 + 0.7, 1.9, 0.5), mat), _flat(Color("101e43"), 1.0), Vector3(0, height, 0), root)
	var text := Label3D.new()
	text.text = label
	text.font = BOLD
	text.font_size = 128
	text.pixel_size = 0.0115
	text.outline_size = 0
	text.modulate = color
	text.position = Vector3(0, height, 0.3)
	root.add_child(text)


func _place(items: Array) -> void:
	for item in items:
		var root := Node3D.new()
		add_child(root)
		root.position = Map.world(item.at, item.y)
		root.rotation.y = -item.get("heading", 0.0)
		match item.kind:
			"orb":
				var gem := SphereMesh.new()
				gem.radius = 0.52
				gem.height = 1.04
				gem.radial_segments = 8
				gem.rings = 4
				_mesh(gem,_flat(Color("ffba1f")),Vector3.UP*1.3,root)
				var rim := TorusMesh.new()
				rim.inner_radius = 0.62
				rim.outer_radius = 0.69
				rim.rings = 16
				rim.ring_segments = 5
				_mesh(rim,_flat(Color("fff3a7"),1.0),Vector3.UP*1.3,root).rotation.x = 1.18
			"pad":
				for k in 3:
					for side in [-1, 1]:
						_mesh(_box(Vector3(2.0, 0.08, 0.45), null), _flat(Color("37ffe0"), 1.0), Vector3(side * 0.8, 0.28, 1.3 - k * 1.3), root).rotation.y = -side * 0.5
			"rock":
				var stone := SphereMesh.new()
				stone.radius = 1.7
				stone.height = 2.1
				stone.radial_segments = 7
				stone.rings = 4
				_mesh(stone, _flat(Color("5b4d63")), Vector3.UP * 0.2, root)
			"ring":
				var ring := TorusMesh.new()
				ring.inner_radius = 5.0
				ring.outer_radius = 5.9
				_mesh(ring, _flat(Color("ffe14d"), 1.0), Vector3.ZERO, root).rotation.x = PI / 2.0
		_items.append(root)


# Galería que rodea al corredor mientras excava.
func _dig_tunnel() -> void:
	_tunnel = Node3D.new()
	add_child(_tunnel)
	_tunnel.hide()
	var tube := CylinderMesh.new()
	tube.top_radius = 4.2
	tube.bottom_radius = 4.2
	tube.height = 90.0
	tube.cap_top = false
	tube.cap_bottom = false
	tube.radial_segments = 12
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float travelled = 0.0;
void fragment() {
	float s = UV.y * 90.0 + travelled;
	float rib = smoothstep(0.75, 1.0, sin(s * 1.05));
	float grit = sin(s * 3.1 + sin(UV.x * 40.0) * 2.0) * sin(UV.x * 62.0 + s);
	vec3 earth = mix(vec3(0.24, 0.13, 0.10), vec3(0.42, 0.25, 0.16), 0.5 + 0.5 * grit);
	ALBEDO = mix(earth, vec3(0.95, 0.62, 0.25), rib * 0.55);
}
"""
	var node := _mesh(tube, mat, Vector3.UP * 1.6, _tunnel)
	node.rotation.x = PI / 2.0
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func refresh(hero: Dictionary, clock: float, dt: float) -> void:
	for i in _items.size():
		var root: Node3D = _items[i]
		root.visible = not hero.taken.has(i) and absf(root.position.x - hero.pos.x) < 220.0 and absf(-root.position.z - hero.pos.y) < 220.0
		if root.visible and root.get_child_count() == 2:
			root.get_child(1).rotation.y = clock*2.7
		if root.visible and root.get_child_count() == 1 and root.position.y < 20.0:
			root.get_child(0).rotation.y = clock * 2.0
	for i in WIND_LINES:
		var path: PackedVector2Array = _paths[i % 2]
		var total := Map.length_of(path)
		var s := fmod(i * 37.7 + clock * (26.0 + i % 7), total - 1.0)
		var p := Map.along(path, s)
		var ahead := (Map.along(path, s + 1.0) - p).normalized()
		p += Vector2(ahead.y, -ahead.x) * sin(i * 2.4) * 8.0
		var facing := Basis(Vector3.UP, -atan2(ahead.x, ahead.y))
		_streaks.set_instance_transform(i, Transform3D(facing, Map.world(p, 0.8 + fmod(i * 1.7, 9.0))))
	_tunnel.visible = hero.mode == "dig"
	if _tunnel.visible:
		_tunnel.position = Map.world(hero.pos, hero.y)
		_tunnel.rotation.y = -hero.heading
		var mat: ShaderMaterial = _tunnel.get_child(0).material_override
		mat.set_shader_parameter("travelled", fmod(float(mat.get_shader_parameter("travelled") if mat.get_shader_parameter("travelled") != null else 0.0) + hero.speed * dt, 5983.99))
