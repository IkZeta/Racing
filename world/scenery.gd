extends Node3D
# Terreno, agua, lava, cables, señales y objetos del mundo abierto.
const Landscape = preload("res://world/landscape.gd")
var landscape := Landscape.new()
const Map = preload("res://world/map.gd")
const BOLD = preload("res://fonts/OpenSans-ExtraBoldItalic.ttf")
const CHUNK := 40
const WIND_LINES := 150

var minimap: ImageTexture
var _items := []
var _rings := {}
var _streaks: MultiMesh
var _paths := []
var _wind_samples := []
var _tunnel: Node3D
const Cup = preload("res://world/cup.gd")
var marker := Node3D.new()
var arrows := []
var marked := -1
var practice := false
var gems := {}


func build(items: Array) -> void:
	add_child(landscape)
	_sample()
	_terrain()
	_fluid("River", Map._wet, Map.RIVER_HALF, Landscape.WATER)
	_fluid("Lava", Map._hot, Map.LAVA_HALF, Landscape.LAVA)
	_sea()
	_roads()
	_wires()
	_wind()
	landscape.plant()
	_gates()
	_place(items)
	_dig_tunnel()


func _corner(x: int, y: int) -> Vector2:
	return Map.ORIGIN + Vector2(x, y) * Map.CELL


func _sample() -> void:
	Map.solids()
	var image := Image.create(Map.COLS, Map.ROWS, false, Image.FORMAT_RGB8)
	for y in Map.ROWS:
		for x in Map.COLS:
			var p := _corner(x, y)
			var spot := Map.probe(p)
			var tint := Color("38a5ee")
			match int(spot.x):
				Map.WATER: tint = tint.lerp(Color("7fe3e4"), smoothstep(-22.0, 0.0, Map.shore(p)))
				Map.LAVA: tint = Color("ff6430")
				Map.WIND: tint = Color("b4f5df")
				_:
					var slope := spot.y - Map.probe(p + Vector2(4, -4)).y
					tint = Color("5f9b49") if int(spot.x) == Map.LAND else Color("7c7088").lerp(Color("eef3ff"), smoothstep(50.0, 80.0, spot.y))
					if int(spot.x) == Map.LAND:
						tint = tint.lerp(Color("ecd08a"), 1.0 - smoothstep(8.0, 20.0, Map.shore(p) + spot.y))
					tint = (tint * clampf(1.0 - slope * 0.07, 0.6, 1.3)).clamp()
			image.set_pixel(x, Map.ROWS - 1 - y, tint)
	minimap = ImageTexture.create_from_image(image)


func _height(x: int, y: int) -> float:
	return Map._floor[clampi(y, 0, Map.ROWS) * (Map.COLS + 1) + clampi(x, 0, Map.COLS)]


# Color del suelo. El alfa marca la roca de montaña para el material.
func _tint(x: int, y: int, slope: float) -> Color:
	var i := y * (Map.COLS + 1) + x
	var p := _corner(x, y)
	var h := Map._floor[i]
	var shore := Map._shore[i]
	var ash := Landscape.ash(p, Map._hot[i])
	if Map._hot[i] < 0.0:
		return Color("4a2a2c")
	if Map._wet[i] < 0.0:
		return Color("e6d6a0") if shore < 6.0 else Color("a8a27c")
	if Map._rock[i] < 0.0:
		if Map._gust[i] < 0.0:
			return Color("a8d8cd").lerp(Color("8fbfc4"), 0.5 + 0.5 * sin(p.x * 0.4))
		var rock := Color("8d8a86").lerp(Color("6d6a78"), clampf(slope, 0.0, 1.0)).lerp(Color("4b3438"), ash)
		var frost := smoothstep(58.0, 74.0, h + 9.0 * Map._crags.get_noise_2d(p.x * 2.0, p.y * 2.0) - slope * 9.0) * (1.0 - ash)
		return Color(rock.lerp(Color("f2f7ff"), frost), 1.0 - frost)
	var grass := Color("6fb84d").lerp(Color("8fcb55"), 0.5 + 0.5 * Map._hills.get_noise_2d(p.x * 4.0, p.y * 4.0))
	grass = grass.lerp(Color("eba6bd"), 0.8 * Landscape.blossom(p) * smoothstep(-0.25, 0.2, Map._hills.get_noise_2d(p.x * 5.0, p.y * 5.0)))
	grass = grass.lerp(Color("64504f"), ash)
	# Arena en las playas y riberas bajas.
	var sand := 1.0 - smoothstep(9.0, 21.0, shore + maxf(0.0, h - 2.0) * 5.0)
	sand = maxf(sand, 1.0 - smoothstep(1.0, 6.0, Map._wet[i]))
	return Color(grass.lerp(Color("ecd596"), sand), 0.0)


func _terrain() -> void:
	var mat := landscape.paint(Landscape.GROUND)
	for cy in range(0, Map.ROWS, CHUNK):
		for cx in range(0, Map.COLS, CHUNK):
			var w := mini(CHUNK, Map.COLS - cx)
			var d := mini(CHUNK, Map.ROWS - cy)
			var points := PackedVector3Array()
			var normals := PackedVector3Array()
			var colors := PackedColorArray()
			var indices := PackedInt32Array()
			for y in range(cy, cy + d + 1):
				for x in range(cx, cx + w + 1):
					points.append(Map.world(_corner(x, y), _height(x, y)))
					var n := Vector3(_height(x - 1, y) - _height(x + 1, y), 2.0 * Map.CELL, _height(x, y + 1) - _height(x, y - 1)).normalized()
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
			_mesh(mesh, mat).layers |= Landscape.Mirror.SCENERY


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


# Superficie sobre las mismas esquinas que usa la simulación. UV.x va de 0 en el
# centro a 0,5 en la orilla. La tierra tapa el borde escalonado.
func _fluid(label: String, field: PackedFloat32Array, half: float, code: String) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wide := Map.COLS + 1
	var used := {}
	for y in Map.ROWS:
		for x in Map.COLS:
			var i := y * wide + x
			var cell := [i, i + wide, i + 1, i + wide + 1]
			if cell.all(func(k): return field[k] > 3.0 or Map._shore[k] < -18.0):
				continue
			for k in cell:
				if not used.has(k):
					used[k] = used.size()
					tool.set_normal(Vector3.UP)
					tool.set_uv(Vector2(0.5 * (1.0 + maxf(field[k], -Map._shore[k] - 14.0) / half), 0))
					tool.add_vertex(Map.world(_corner(k % wide, k / wide), Map._top[k] - (0.06 if Map._shore[k] < 0.0 else 0.0)))
			for k in [0, 1, 2, 2, 1, 3]:
				tool.add_index(used[cell[k]])
	_mesh(tool.commit(), landscape.paint(code)).name = label


func _ribbon(line, half: float, level: Callable, mat: Material, asphalt := false) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var total := Map.length_of(line)
	var count := ceili(total / (1.5 if asphalt else 2.0))
	# El sendero se amolda al relieve con varias columnas. La calzada es plana de lado a lado.
	var strips := 1 if asphalt else 6
	for i in count + 1:
		var s := total * i / count
		var p := Map.along(line, s)
		var ahead := (Map.along(line, minf(total, s + 5.0)) - Map.along(line, maxf(0.0, s - 5.0))).normalized()
		var side := Vector2(ahead.y, -ahead.x) * half
		for j in strips + 1:
			var k := 2.0 * j / strips - 1.0
			var q: Vector2 = p + side * k
			if asphalt:
				tool.set_color(Color("344255",0.85))
			tool.set_normal(Vector3.UP)
			tool.set_uv(Vector2(k * 0.5, s))
			tool.add_vertex(Map.world(q, level.call(q)))
		if i > 0:
			for j in strips:
				var a := i * (strips + 1) + j
				var b := a - strips - 1
				for n in [b, a, b + 1, b + 1, a, a + 1]:
					tool.add_index(n)
	return _mesh(tool.commit(), mat)


# Mar en la rejilla de la isla, con la distancia a la orilla en el rojo, y
# cuatro paños de mar abierto alrededor. Sin láminas superpuestas.
func _sea() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wide := Map.COLS + 1
	var used := {}
	for y in Map.ROWS:
		for x in Map.COLS:
			var i := y * wide + x
			var cell := [i, i + wide, i + 1, i + wide + 1]
			if cell.all(func(k): return Map._shore[k] > 3.0):
				continue
			for k in cell:
				if not used.has(k):
					used[k] = used.size()
					tool.set_normal(Vector3.UP)
					tool.set_color(Color(clampf(-Map._shore[k] / 40.0, 0.0, 1.0), 0, 0))
					tool.add_vertex(Map.world(_corner(k % wide, k / wide), Map.SEA_Y))
			for k in [0, 1, 2, 2, 1, 3]:
				tool.add_index(used[cell[k]])
	var inner := Rect2(Map.ORIGIN, Vector2(Map.COLS, Map.ROWS) * Map.CELL)
	var outer := Rect2(-1900, -1500, 3900, 4700)
	var next := used.size()
	for area in [Rect2(outer.position, Vector2(outer.size.x, inner.position.y - outer.position.y)),
			Rect2(Vector2(outer.position.x, inner.end.y), Vector2(outer.size.x, outer.end.y - inner.end.y)),
			Rect2(Vector2(outer.position.x, inner.position.y), Vector2(inner.position.x - outer.position.x, inner.size.y)),
			Rect2(Vector2(inner.end.x, inner.position.y), Vector2(outer.end.x - inner.end.x, inner.size.y))]:
		for q in [area.position, Vector2(area.position.x, area.end.y), Vector2(area.end.x, area.position.y), area.end]:
			tool.set_normal(Vector3.UP)
			tool.set_color(Color(1, 0, 0))
			tool.add_vertex(Map.world(q, Map.SEA_Y))
		for k in [0, 1, 2, 2, 1, 3]:
			tool.add_index(next + k)
		next += 4
	var sea := _mesh(tool.commit(), landscape.paint(Landscape.SEA))
	sea.name = "Sea"
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _roads() -> void:
	var mat := landscape.paint(Landscape.TRAIL)
	for line in Map.DIRT:
		_ribbon(line, 4.5, func(p): return Map.probe(p).y + 0.055, mat)
	var road := Map.highway()
	road.insert(0,Vector2(0,-6))
	road.append(Map.GOAL + Vector2(0,28))
	var asphalt := landscape.paint(Landscape.Daylight.ASPHALT)
	asphalt.set_shader_parameter("highway", true)
	var surface := _ribbon(road,6.4,func(p): return Map.probe(p).y + 0.085,asphalt,true)
	surface.name = "Highway"
	# El mismo material: la carrera entera comparte el reflejo.
	for i in Map.PAVED.size():
		_pave(i, asphalt)


# Asfalto apoyado en el relieve, sin explanar. Se omite lo que ya tapa la carretera u
# otra calzada anterior. En el resto del cruce queda por debajo.
func _pave(index: int, mat: Material) -> void:
	const STRIPS := 8
	var line := Map.rounded(Map.PAVED[index])
	# Trozos de tres segmentos de cada calzada anterior: casi todos se descartan por zona.
	var others := []
	for i in index + 1:
		var way := Map.highway() if i == 0 else Map.rounded(Map.PAVED[i - 1])
		var half := 6.4 if i == 0 else Map.PAVED_HALF
		for k in range(0, way.size() - 1, 3):
			var piece := way.slice(k, k + 4)
			others.append([piece, half - 0.25, Map.extent(piece, half + Map.PAVED_HALF)])
	var bridges := Map.CAUSEWAYS.map(func(span): return Map.extent(PackedVector2Array(span), 16.0))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var total := Map.length_of(line)
	var count := ceili(total / 1.5)
	var hidden := []
	for i in count + 1:
		var s := total * i / count
		var p := Map.along(line, s)
		var ahead := (Map.along(line, minf(total, s + 2.0)) - Map.along(line, maxf(0.0, s - 2.0))).normalized()
		var side := Vector2(ahead.y, -ahead.x) * Map.PAVED_HALF
		# Lejos de un cruce no hace falta mirar cada esquina.
		var near := []
		for other in others:
			if other[2].has_point(p) and Map.line_distance(other[0], p) < other[1] + 0.25 + Map.PAVED_HALF:
				near.append(other)
		var uneven: bool = not near.is_empty() or bridges.any(func(area): return area.has_point(p))
		var row := PackedFloat32Array()
		var step := ahead * 1.6
		for j in STRIPS + 1:
			var q := p + side * (2.0 * j / STRIPS - 1.0)
			# En la boca de un puente y al borde de la carretera la cota cambia de golpe.
			var high := Map.probe(q).y
			if uneven and (near or [-step, Vector2.ZERO, step].any(func(d): return Map.bridge_at(q + d) >= 0)):
				for d: Vector2 in [-step, Vector2.ZERO, step]:
					var ground := Map.probe(q + d, true)
					if int(ground.x) == Map.LAND:
						high = maxf(high, ground.y)
			row.append(high)
		# Un arcén que cae a pico no arrastra el asfalto.
		for j in range(STRIPS / 2 + 1, STRIPS + 1):
			row[j] = maxf(row[j], row[j - 1] - 0.4)
			row[STRIPS - j] = maxf(row[STRIPS - j], row[STRIPS - j + 1] - 0.4)
		for j in STRIPS + 1:
			var k := 2.0 * j / STRIPS - 1.0
			var q := p + side * k
			hidden.append(near.any(func(other): return Map.line_distance(other[0], q) < other[1]))
			tool.set_color(Color("344255", 0.85))
			tool.set_normal(Vector3.UP)
			tool.set_uv(Vector2(k * 0.5, s))
			tool.add_vertex(Map.world(q, row[j] + 0.075 - 0.001 * index))
		if i > 0:
			for j in STRIPS:
				var a := i * (STRIPS + 1) + j
				var b := a - STRIPS - 1
				if hidden[a] and hidden[b] and hidden[a + 1] and hidden[b + 1]:
					continue
				for n in [b, a, b + 1, b + 1, a, a + 1]:
					tool.add_index(n)
	_mesh(tool.commit(), mat).name = "Paved%d" % index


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
			var stand := Vector2(line[i].x, line[i].z)
			var open: bool = Map.zone(stand) in [Map.LAND, Map.WALL] and not Map.on_track(stand)
			if open and (i % 2 == 0 or i == line.size() - 1):
				var near: Vector3 = line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]
				var ground := Map.probe(Vector2(line[i].x, line[i].z), true).y
				# La torre mide 10 m hasta la mordaza. Se estira hasta el suelo.
				var turn := Basis(Vector3.UP, -atan2(near.x, near.z))
				poles.append(Transform3D(turn * Basis.from_scale(Vector3(1, (line[i].y + 2.1 - ground) / 10.0, 1)), Vector3(top.x, ground, top.z)))
			if i > 0:
				var from := Map.world(Vector2(line[i - 1].x, line[i - 1].z), line[i - 1].y)
				var basis := Basis.looking_at(top - from) * Basis.from_scale(Vector3(1, 1, from.distance_to(top)))
				spans.append(Transform3D(basis, (from + top) / 2.0 + Vector3.UP * 2.1))
	_batch(_box(Vector3(0.2, 0.2, 1), _flat(Color("fff04a"), 1.0)), spans)
	landscape.pylons(poles)


func _wind() -> void:
	var transforms := []
	for i in WIND_LINES:
		transforms.append(Transform3D.IDENTITY)
	_streaks = _batch(_box(Vector3(0.12, 0.12, 6.0), _flat(Color(0.88, 1.0, 0.96, 0.6), 1.0, true)), transforms)
	_paths = Map.canyons()
	# Muestrear una vez en vez de recorrer las curvas dos veces por ráfaga y fotograma.
	for path in _paths:
		var samples := PackedVector2Array()
		for metre in floori(Map.length_of(path)):
			samples.append(Map.along(path, metre))
		_wind_samples.append(samples)


# Puerta con el color y el nombre del elemento al empezar cada desvío.
func _gates() -> void:
	var doors := []
	for leg in Map.LEGS:
		var line: Array = leg[1]
		if line == Map.ORCHARD or line == Map.RIDGE:
			continue # Los arcos turquesa ya señalan estas dos entradas.
		var at: Vector2 = line[0].move_toward(line[1], 19.0)
		if leg[0] == "land" and (leg[1] not in Map.TRAILS or line[0] == Map.START) or Map.line_distance(Map.highway(), at) < 12.0:
			at = line[0].move_toward(line[1], 32.0)
		if leg[0] == "land" and leg[1] not in Map.TRAILS or Map.line_distance(Map.highway(), at) < 12.0 or Map.zone(at) != Map.LAND:
			continue
		# Los desvíos de un mismo nudo no tapan la vista con arcos encimados: ya los avisa el HUD.
		if at.distance_to(Map.START) < 60.0 or doors.any(func(other): return other.distance_to(at) < 24.0):
			continue
		doors.append(at)
		var paved: bool = leg[0] == "land" and Map.PAVED.any(func(way): return Map.line_distance(PackedVector2Array(way), at) < 3.0)
		_arch(at, Map.bearing(line[0], line[1]), Map.ROUTES[leg[0]].color, "SENDERO" if leg[0] == "land" and not paved else Map.ROUTES[leg[0]].name, 6.8 if paved else 4.6, 7.0 if paved else 6.0)
	_arch(Map.START + Vector2(0, 5), 0.0, Color("55ffe2"), "SALIDA", 11.0, 8.0)
	_arch(Map.MIRADOR + Vector2(3, 14), 0.2, Color("38b6ff"), "BAHÍA", 11.0, 9.0)
	_arch(Map.GOAL, 0.0, Color("ffdf45"), "META  /  CABO NORTE", 13.0, 10.0)
	add_child(marker)
	var gold := _flat(Color("ffda39"), 1.0)
	var ice := _flat(Color("fff7cd"), 1.0)
	var ink := _flat(Color("12324e"))
	# Dos agujas y banderolas a ambos lados del radio válido.
	for side in [-1, 1]:
		var edge: Vector3 = Vector3.RIGHT * side * Cup.RADIUS
		_mesh(_box(Vector3(0.45, 28, 0.45), null), gold, edge + Vector3.UP * 5, marker)
		for j in 4:
			_mesh(_box(Vector3(2.5, 1.0, 0.35), null), ice if j%2 else ink, edge + Vector3(-side*1.35, 18-j, 0), marker)
	var hoop := TorusMesh.new()
	hoop.inner_radius = Cup.RADIUS - 0.48
	hoop.outer_radius = Cup.RADIUS
	_mesh(hoop, gold, Vector3.UP * 0.28, marker)
	for n in 14:
		var root := Node3D.new()
		add_child(root)
		arrows.append(root)
		for side in [-1,1]:
			for layer in 2:
				var bar := _mesh(_box(Vector3(1.48,0.07,0.46) if layer == 0 else Vector3(1.32,0.08,0.26), null), ink if layer == 0 else gold, Vector3(side*0.49,layer*0.065,0), root)
				bar.rotation.y = -side * 0.63
				bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Columna de luz visible desde todo el mapa.
	var beam := CylinderMesh.new()
	beam.top_radius = 1.7
	beam.bottom_radius = 0.6
	beam.height = 220.0
	beam.cap_top = false
	beam.cap_bottom = false
	_mesh(beam, _flat(Color(1.0, 0.88, 0.3, 0.28), 1.0, true), Vector3.UP * 110.0, marker).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var disc := CylinderMesh.new()
	disc.top_radius = 3.0
	disc.bottom_radius = 3.0
	disc.height = 0.1
	_mesh(disc, _flat(Color("ffe98a")), Map.world(Map.GOAL, Map.probe(Map.GOAL).y + 0.12))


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


# Aros segmentados. Las dos corrientes convergen en la clave del arco.
const CHAIN_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 tint : source_color;
void fragment() {
	vec2 p = (UV - vec2(0.5)) * 12.0;
	float r = length(p);
	float angle = atan(abs(p.x), -p.y);
	float d = abs(r - 4.65);
	float halo = exp(-d * 4.8);
	float cut = smoothstep(0.04, 0.13, abs(fract(angle * 4.0) - 0.5));
	float runner = fract(angle * 1.8 + TIME * 1.6);
	float pulse = smoothstep(0.72, 1.0, runner);
	float core = (1.0 - smoothstep(0.085, 0.13, d)) * cut;
	float rim = 1.0 - smoothstep(0.025, 0.055, abs(r - 4.35));
	float chevron = abs(abs(p.x) * 0.55 - p.y - 3.64);
	float crest = (1.0 - smoothstep(0.11, 0.17, chevron)) * (1.0 - smoothstep(0.85, 1.0, abs(p.x)));
	ALBEDO = mix(tint, vec3(1.0, 0.96, 0.68), max(crest, max(pulse, rim)));
	ALPHA = min(1.0, core + halo * 0.50 + rim * 0.9 + crest);
}
"""


func _chain_arch(root: Node3D, route: String, shader: Shader) -> void:
	var color: Color = Color("28ffdc") if route == "land" else Map.ROUTES[route].color
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("tint", color)
	var quad := QuadMesh.new()
	quad.size = Vector2(12, 12)
	var ring := _mesh(quad, mat, Vector3.ZERO if route == "air" else Vector3.UP * 0.8, root)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if route != "air":
		for side in [-1, 1]:
			var base := Vector3(side * 4.65, 0.0, 0.0)
			_mesh(_box(Vector3(0.54, 2.8, 0.72), null), _flat(Color("253659")), base, root)
			_mesh(_box(Vector3(0.58, 0.20, 0.76), null), _flat(color, 1.0), base + Vector3.UP * 1.16, root)


func _place(items: Array) -> void:
	var shader := Shader.new()
	shader.code = CHAIN_SHADER
	for item in items:
		if item.kind == "ring":
			_rings[_items.size()] = true
		var root := Node3D.new()
		add_child(root)
		root.position = Map.world(item.at, item.y)
		root.rotation.y = -item.get("heading", 0.0)
		match item.kind:
			"arch":
				_rings[_items.size()] = true
				_chain_arch(root, item.route, shader)
			"orb":
				gems[_items.size()] = true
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


func _guide(hero: Dictionary, clock: float) -> void:
	var line: Array = Cup.legs[hero.gate]
	var enabled: bool = not practice and hero.mode != "dig" and hero.finish == 0.0
	marker.visible = enabled
	if marked != hero.gate:
		marked = hero.gate
		marker.position = Map.world(line[-1], Map.probe(line[-1]).y)
		marker.rotation.y = -Map.bearing(line[-2], line[-1])
	# Flechas colocadas en el suelo de la trazada sugerida, incluso en los cruces.
	var length: float = Cup.lengths[hero.gate]
	var nearest := INF
	var start := 0.0
	var offset := 0.0
	for k in range(1, line.size()):
		var foot := Geometry2D.get_closest_point_to_segment(hero.pos, line[k-1], line[k])
		if foot.distance_to(hero.pos) < nearest:
			nearest = foot.distance_to(hero.pos)
			start = offset + foot.distance_to(line[k-1])
		offset += line[k].distance_to(line[k-1])
	for i in arrows.size():
		var node: Node3D = arrows[i]
		var s := floorf(start / 8.0) * 8.0 + 8.0 * (i+1)
		node.visible = enabled and s < length and nearest < 95.0
		if not node.visible:
			continue
		var point := Map.along(line,s)
		var next := Map.along(line,s+2.0)
		var h := Map.probe(point).y
		node.position = Map.world(point,h+0.29+0.055*sin(s*0.18-clock*4.0))
		node.rotation = Vector3(atan2(Map.probe(next).y-h,2.0), -Map.bearing(point,next), 0.0)


func refresh(hero: Dictionary, clock: float, dt: float) -> void:
	_guide(hero, clock)
	for i in _items.size():
		var root: Node3D = _items[i]
		root.visible = not hero.taken.has(i) and absf(root.position.x - hero.pos.x) < 220.0 and absf(-root.position.z - hero.pos.y) < 220.0
		if root.visible and root.get_child_count() == 2:
			root.get_child(1).rotation.y = clock*2.7
		if root.visible and root.get_child_count() == 1 and _rings.has(i) == false:
			root.get_child(0).rotation.y = clock * 2.0
	for i in WIND_LINES:
		var samples: PackedVector2Array = _wind_samples[i % _paths.size()]
		if absf(samples[0].y - hero.pos.y) > 370.0:
			continue
		var s := fmod(i * 37.7 + clock * (26.0 + i % 7), samples.size() - 1.0)
		var k := int(s)
		var p := samples[k].lerp(samples[k+1],s-k)
		var ahead := (samples[k+1] - samples[k]).normalized()
		p += Vector2(ahead.y, -ahead.x) * sin(i * 2.4) * 8.0
		var facing := Basis(Vector3.UP, -atan2(ahead.x, ahead.y))
		_streaks.set_instance_transform(i, Transform3D(facing, Map.world(p, Map.ramp(p.y) + 0.8 + fmod(i * 1.7, 9.0))))
	landscape.animate(clock)
	_tunnel.visible = hero.mode == "dig"
	if _tunnel.visible:
		_tunnel.position = Map.world(hero.pos, hero.y)
		_tunnel.rotation.y = -hero.heading
		var mat: ShaderMaterial = _tunnel.get_child(0).material_override
		mat.set_shader_parameter("travelled", fmod(float(mat.get_shader_parameter("travelled") if mat.get_shader_parameter("travelled") != null else 0.0) + hero.speed * dt, 5983.99))
