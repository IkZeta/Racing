extends RefCounted
# Vegetación, construcciones y referencias de la isla. Cada modelo se construye una
# vez con primitivas y se repite en grupos que se pueden descartar.
# Salvo casas, molinos y faros, que están en Map.solids(), nada tiene colisión.
const Map = preload("res://world/map.gd")
const Kit = preload("res://world/kit.gd")
const UP := Vector3.UP
const NAVY := Color("203957")
const WHITE := Color("fff7dd")
const CORAL := Color("ff5236")
const SAND := Color("ffcf71")
const MINT := Color("61f5dd")
const WOOD := Color("aa633e")
const STONE := Color("b9b0a6")
const FLAGS := [Color("ff5236"), Color("fff7dd"), Color("2fd0bd"), Color("ffc23d"), Color("7f6be0")]
# Los árboles completos se cambian por copas de pocas caras a esta distancia.
const DETAIL := 210.0
# Altura del cerezo dibujado por código a tamaño 1.
const TREE := 9.8
# Altura de CasaMolino. Con 0,94 de ancho queda dentro del radio de 4,4 m de Map.solids().
const COTTAGE := 9.2

# Troncos y volumen interior de las copas, con la misma apertura que las hojas.
const BARK := """
shader_type spatial;
void fragment() {
	float over = smoothstep(0.0, 2.0, (INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).y);
	float veil = smoothstep(3.0, 7.0 * (1.0 + 0.9 * over), length(VERTEX));
	if (veil < 0.98 && fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) > veil) discard;
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.9;
}
"""

var land
var model := Kit.new()
var rng := RandomNumberGenerator.new()
var lanes := []
var tops := []
var cabins := []
var balloons: Node3D
# Bordes de Map.PAVED: hierba, farolas y vallas se suman a los de la carretera.
var edge_grass := []
var edge_lamps := []
var edge_posts := []
# Trozos de camino: línea, calzada a la que pertenece y zona. -1 es la carretera y -2, la tierra.
var ways := []
# Casillas de 16 m con las construcciones cercanas.
var yards := {}


func _init(landscape) -> void:
	land = landscape
	model._pattern = land.pattern
	model._rng.seed = 38
	model._material.vertex_color_use_as_albedo = true
	model._material.vertex_color_is_srgb = true
	model._material.roughness = 0.9


func build() -> void:
	rng.seed = 7346
	for leg in Map.LEGS:
		lanes.append(PackedVector2Array(leg[1]))
		if leg[0] == "leaf":
			tops.append(PackedVector2Array(leg[1].slice(1, -1)))
	_woods()
	_edges()
	_verges()
	_volcano()
	_waterfalls()
	_arches()
	_sea_stacks()
	_bridges()
	_rails()
	_towns()
	_cherry_road()
	_orchard()
	_ridge()
	_crystals()
	_fleet()
	_skylift()
	_balloons()
	model.free()


# --- Colocación ---------------------------------------------------------------

func place(p: Vector2, heading := 0.0, size := 1.0, sink := 0.0) -> Transform3D:
	return Transform3D(Basis(UP, -heading).scaled(Vector3.ONE * size), Map.world(p, Map.probe(p).y - sink))


func clear(p: Vector2, road: float, lane: float) -> bool:
	if Map.line_distance(land.road, p) < road or lanes.any(func(line): return Map.line_distance(line, p) < lane):
		return false
	return not Map.solids().any(func(item): return item.at.distance_to(p) < item.r + 3.5)


# Cierra la malla pendiente y la repite.
func stamp(places: Array, reflect := true, near := 0.0, far := 0.0, shadow := true, material: Material = null) -> void:
	var mesh: MeshInstance3D = model._finish("Prop")
	if material:
		mesh.material_override = material
	if not shadow:
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	land.batch(mesh, places, reflect, near, far)
	mesh.free()


# Modelo local de private_art/escena, si está. Descarta la malla pendiente y ocupa su sitio.
# Sin el archivo devuelve false y se usa la malla dibujada por código.
static func local_mesh(name: String) -> Mesh:
	var file := "res://private_art/escena/%s.glb" % name
	if not ResourceLoader.exists(file):
		return null
	var source := load(file) as PackedScene
	if source == null:
		return null
	var scene := source.instantiate()
	var found := scene.find_children("*", "MeshInstance3D", true, false)
	var mesh: Mesh = null if found.is_empty() else found[0].mesh
	scene.free()
	return mesh


func swap(name: String, places: Array, far := 0.0, shadow := true) -> bool:
	var shape := local_mesh(name)
	if shape == null:
		return false
	model._finish("Prop").free()
	repeat(shape, places, far, shadow)
	return true


func repeat(shape: Mesh, places: Array, far := 0.0, shadow := true) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = shape
	if not shadow:
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	land.batch(mesh, places, true, 0.0, far)
	mesh.free()


# Los arcos de energía de Map.CHAINS reservan su sitio en el sendero.
static func near_chain(p: Vector2, gap: float) -> bool:
	return Map.CHAINS.any(func(chain): return chain[1].any(func(at): return at.distance_to(p) < gap))


func glow() -> StandardMaterial3D:
	var mat: StandardMaterial3D = model._material.duplicate()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat


func box(center: Vector3, size: Vector3, tint: Color) -> void:
	var h := size / 2.0
	for axis in 3:
		for side in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = side
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = h[(axis + 1) % 3]
			var v := Vector3.ZERO
			v[(axis + 2) % 3] = h[(axis + 2) % 3]
			var c := center + n * h
			model._quad(c - u - v, c + u - v, c + u + v, c - u + v, tint, n)


# --- Vegetación ---------------------------------------------------------------

func _woods() -> void:
	var sets := {"broad": [], "pink": [], "arch_broad": [], "arch_pink": [], "pine": [], "palm": [], "dead": [], "bush": [], "boulder": [], "basalt": [], "flowers": []}
	var groves := FastNoiseLite.new()
	groves.seed = 77
	groves.frequency = 0.012
	for i in 25000:
		var p := Vector2(rng.randf_range(-392, 440), rng.randf_range(-60, 975) if i < 9500 else rng.randf_range(975, 1566))
		if i >= 14500:
			p = Vector2(rng.randf_range(395, 1040) * (-1 if i % 2 else 1), rng.randf_range(145, 1350))
		var spot := Map.probe(p)
		var turn := rng.randf_range(-PI, PI)
		if int(spot.x) == Map.WALL:
			# Pinos en las laderas, hasta el límite de la nieve.
			var slope := absf(Map.probe(p + Vector2(2, 0)).y - spot.y) + absf(Map.probe(p + Vector2(0, 2)).y - spot.y)
			if spot.y < 62.0 and slope < 2.6 and p.distance_to(Map.VOLCANO) > 125.0:
				sets.pine.append(place(p, turn, rng.randf_range(0.6, 1.15), 0.5))
			continue
		if int(spot.x) != Map.LAND or p.distance_to(Map.START) < 34.0 or p.distance_to(Map.GOAL) < 40.0 or p.distance_to(Map.MIRADOR) < 34.0:
			continue
		var shore := Map.shore(p)
		if shore < 9.0 or not clear(p, 12.5, 9.5):
			continue
		var ash: float = land.ash(p, Map.heat(p))
		var size := rng.randf_range(0.62, 1.5)
		var luck := rng.randf()
		if ash > 0.35:
			if luck < 0.62:
				sets[["dead", "basalt", "boulder"][i % 3]].append(place(p, turn, size, 0.2))
			continue
		if shore < 44.0 and spot.y < 7.0:
			if luck < 0.5:
				sets.palm.append(place(p, turn, size))
			elif luck < 0.7:
				sets.bush.append(place(p, turn, size))
			continue
		# Bosques densos separados por claros con flores.
		if groves.get_noise_2d(p.x, p.y) < -0.13:
			if luck < 0.34:
				sets.flowers.append(place(p, turn, rng.randf_range(0.8, 1.7)))
			elif luck < 0.42:
				sets.boulder.append(place(p, turn, size * 0.8, 0.2))
			elif luck < 0.5:
				sets.bush.append(place(p, turn, size))
			continue
		if luck < 0.2:
			sets.bush.append(place(p, turn, size))
		elif land.blossom(p) > 0.5:
			sets.pink.append(place(p, turn, size))
		elif p.y > 760.0 + 40.0 * groves.get_noise_2d(p.y, p.x) and p.y < 960.0 or p.distance_to(Vector2(-300, 655)) < 180.0 or luck > 0.86:
			sets.pine.append(place(p, turn, size, 0.3))
		else:
			sets.broad.append(place(p, turn, size))
	_roadside(sets)
	_canopies(sets)
	_flanks(sets)
	var cherries := _grove(sets)
	var cherry := local_mesh("Cerezo")
	if cherry == null:
		sets.pink.append_array(cherries)
	else:
		# El modelo mide un metro. De lejos y para la sombra basta una copa de pocas caras.
		repeat(cherry, cherries.map(func(t): return t.scaled_local(Vector3.ONE * TREE)), DETAIL, false)
		model._pole(-UP, UP * 6, 0.5, 0.3, WOOD, 5)
		model._puff(UP * 6.4, Vector3(4.1, 3.4, 4.1), Color("fc9db2"), 7)
		var simple: MeshInstance3D = model._finish("Prop")
		simple.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		land.batch(simple, cherries, false, 0.0, DETAIL * 0.6)
		simple.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		land.batch(simple, cherries, true, DETAIL)
		simple.free()

	var bark := ShaderMaterial.new()
	bark.shader = Shader.new()
	bark.shader.code = BARK
	for kind in ["broad", "pink", "arch_broad", "arch_pink"]:
		var pink: bool = kind.ends_with("pink")
		if kind.begins_with("arch"):
			_arch_tree(pink)
		else:
			model._tree(Vector3.ZERO, 8.0, pink)
		model._groves()
		var trunk := model.get_child(-1) as MeshInstance3D
		var leaves: MeshInstance3D = model._foliage.bake()
		leaves.material_override.set_shader_parameter("clear_near", 7.0)
		trunk.material_override = bark
		land.batch(trunk, sets[kind], true, 0.0, DETAIL)
		land.batch(leaves, sets[kind], false, 0.0, DETAIL * 0.8)
		leaves.free()
		trunk.free()
		model._pole(-UP, UP * 6, 0.5, 0.3, WOOD, 5)
		model._puff(UP * 6.4, Vector3(4.1, 3.4, 4.1), Color("fc9db2") if pink else Color("5fae45"), 7)
		stamp(sets[kind], true, DETAIL, 0.0, false)
	for far in [false, true]:
		model._pole(-UP * 1.5, UP * 2.4, 0.42, 0.3, Color("6d4a37"), 5)
		for k in (3 if far else 5):
			var step := 3 if far else 5
			var tint := Color("1f5f4a").lerp(Color("4f9a55"), float(k) / step)
			model._pole(UP * (1.6 + 8.4 * k / step), UP * (5.6 + 8.4 * k / step - k * 0.35), 3.0 * (1.0 - 0.72 * k / step), 0.0, tint, 6 if far else 9)
		if not far and swap("Pino", sets.pine, DETAIL, false):
			continue
		stamp(sets.pine, true, DETAIL if far else 0.0, 0.0 if far else DETAIL, not far)
	model._palm(-UP * 0.3, 7.6, 0.7)
	for k in 3:
		model._puff(Vector3(1.55 + 0.3 * k, 6.6, 0.9 - 0.4 * k), Vector3.ONE * 0.26, Color("7b4a2c"), 5)
	if not swap("Palmera", sets.palm, 420.0):
		stamp(sets.palm, true, 0.0, 420.0)
	model._pole(-UP, Vector3(0.3, 4.2, 0), 0.42, 0.24, Color("3b2a30"), 6)
	for k in 6:
		var root := Vector3(0.05 * k, 1.6 + 0.5 * k, 0)
		var limb := root + Vector3(cos(k * 2.3), 0.9, sin(k * 2.3)) * (2.3 - 0.22 * k)
		model._pole(root, limb, 0.16, 0.06, Color("46333a"), 4)
		model._pole(limb, limb + Vector3(cos(k * 1.3), 1.4, sin(k * 1.9)) * 0.7, 0.06, 0.0, Color("58434a"), 3)
	stamp(sets.dead, true, 0.0, 260.0)
	model._crown(UP * 0.55, Vector3(1.55, 1.1, 1.4), Color("6fbd4c"))
	for k in 6:
		model._puff(Vector3(cos(k * 1.05) * 1.25, 1.05 + 0.25 * sin(k * 2.0), sin(k * 1.05) * 1.15), Vector3.ONE * 0.14, [CORAL, WHITE, SAND][k % 3], 4)
	var tufts: MeshInstance3D = model._foliage.bake()
	land.batch(tufts, sets.bush, false, 0.0, 130.0)
	tufts.free()
	stamp(sets.bush, false, 0.0, 190.0)
	model._puff(UP * 0.5, Vector3(1.7, 1.3, 1.4), Color("9a938e"), 7)
	model._puff(Vector3(1.3, 0.25, 0.7), Vector3(0.9, 0.7, 0.8), Color("867f82"), 6)
	model._puff(Vector3(-0.2, 1.35, 0), Vector3(1.0, 0.25, 0.8), Color("77a94b"), 6)
	if not swap("Roca", sets.boulder, 260.0):
		stamp(sets.boulder, false, 0.0, 260.0)
	for k in 9:
		var at := Vector3(cos(k * 2.4), 0, sin(k * 2.4)) * sqrt(k) * 0.72
		model._pole(at - UP * 0.5, at + UP * (3.6 - 0.34 * k + 0.6 * sin(k * 5.0)), 0.48, 0.44, Color("38303a").lerp(Color("5a4a50"), 0.1 * k), 6)
	stamp(sets.basalt, true, 0.0, 300.0)
	for k in 46:
		var foot := Vector3(cos(k * 2.4), 0, sin(k * 2.4)) * sqrt(k) * 0.48
		var tip := foot + Vector3(0.1 * sin(k), 0.35 + 0.2 * sin(k * 1.7), 0.1 * cos(k))
		model._tri(foot - Vector3.RIGHT * 0.05, foot + Vector3.RIGHT * 0.05, tip, Color("3f8f43"), Vector3.BACK)
		if k % 2 == 0:
			model._puff(tip, Vector3(0.13, 0.09, 0.13), [CORAL, WHITE, SAND, Color("c07be8")][(k / 2) % 4], 4)
	stamp(sets.flowers, false, 0.0, 120.0, false)


# Arboleda a los lados de la carretera, con huecos para ver el paisaje.
func _roadside(sets: Dictionary) -> void:
	var total := Map.length_of(land.road)
	for s in range(24, int(total) - 24, 11):
		var p := Map.along(land.road, s)
		var ahead := (Map.along(land.road, s + 1) - p).normalized()
		for side in [-1.0, 1.0]:
			if p.y > 412.0 and p.y < 514.0 or fposmod(s * 0.013 + side * 0.31, 1.0) < 0.36:
				continue
			var foot: Vector2 = p + Vector2(ahead.y, -ahead.x) * side * rng.randf_range(11.5, 15.5)
			if Map.zone(foot) != Map.LAND or lanes.any(func(line): return Map.line_distance(line, foot) < 7.5) or tops.any(func(line): return Map.line_distance(line, foot) < 12.0) or not clear(foot, 11.0, 0.0):
				continue
			var kind := "pink" if land.blossom(foot) > 0.3 or p.y > 500.0 and p.y < 760.0 else ("palm" if p.y < 96.0 or p.y > 960.0 and p.y < 1240.0 else "broad")
			sets[kind].append(place(foot, rng.randf_range(-PI, PI), rng.randf_range(0.85, 1.35)))
	# Copas grandes sobre la calzada: robles en el sur y cerezos en el norte.
	for s in range(110, int(total) - 90, 9):
		var p := Map.along(land.road, s)
		var pink := p.y > 640.0
		if p.y > 815.0 and p.y < 1268.0 or p.y > Map.GOAL.y - 50.0 or p.y > 405.0 and not pink or not pink and s % 72 > 27:
			continue
		var ahead := (Map.along(land.road, s + 1) - p).normalized()
		var side := 1.0 if s % 2 else -1.0
		var foot: Vector2 = p + Vector2(ahead.y, -ahead.x) * side * 10.6
		if Map.zone(foot) == Map.LAND and Map.shore(foot) > 6.0 and clear(foot, 10.0, 0.0) and not tops.any(func(line): return Map.line_distance(line, foot) < 13.0) and not lanes.any(func(line): return Map.line_distance(line, foot) < 6.0):
			sets["pink" if pink else "broad"].append(place(foot, rng.randf_range(-PI, PI), rng.randf_range(1.45, 1.8), 0.2))


# Cerezos de la arboleda, de 9 a 12 m, en dos hileras a cada lado de Map.ORCHARD.
# La copa no entra en los 4,5 m de media anchura del sendero.
func _grove(sets: Dictionary) -> Array:
	var dice := RandomNumberGenerator.new()
	dice.seed = 104
	var trees := []
	var feet := []
	for s in range(32, int(Map.length_of(Map.ORCHARD)) - 46, 11):
		var p := Map.along(Map.ORCHARD, s)
		var ahead := (Map.along(Map.ORCHARD, s + 1.0) - p).normalized()
		for side in [-1.0, 1.0]:
			for row in 2:
				var tall := dice.randf_range(9.0, 12.0)
				var reach := 5.0 + 0.47 * tall + (dice.randf_range(8.0, 19.0) if row else dice.randf_range(0.0, 1.6))
				var foot: Vector2 = p + Vector2(ahead.y, -ahead.x) * side * reach + ahead * dice.randf_range(-2.5, 2.5)
				if Map.zone(foot) != Map.LAND or Map.shore(foot) < 7.0 or near_chain(foot, 5.0 + 0.47 * tall) or not clear(foot, 13.0, 4.6 + 0.47 * tall):
					continue
				if feet.any(func(other): return other.distance_to(foot) < 8.0):
					continue
				feet.append(foot)
				trees.append(place(foot, dice.randf_range(-PI, PI), tall / TREE, 0.25))
	# Despeja los árboles sueltos que caerían dentro de una copa.
	for kind in ["broad", "pink", "pine", "boulder"]:
		sets[kind] = sets[kind].filter(func(t): return t.origin.x > -440.0 or not feet.any(func(foot): return foot.distance_to(Vector2(t.origin.x, -t.origin.z)) < 6.5))
	return trees


# Si desde ese borde se ve el mar a menos de 130 m sin relieve que lo tape.
static func seaward(p: Vector2, away: Vector2) -> bool:
	var eye := Map.probe(p).y + 2.2
	var rise := -INF
	for d in range(8, 131, 6):
		var spot := Map.probe(p + away * d)
		var slope: float = (spot.y - eye) / d
		if int(spot.x) == Map.WATER and spot.y <= Map.SEA_Y + 0.3 and slope >= rise:
			return true
		rise = maxf(rise, slope)
	return false


# Libre de la carretera, de otros caminos y de construcciones. own es la calzada que se decora.
func vacant(p: Vector2, own: int, gap: float) -> bool:
	if ways.is_empty():
		_chop(land.road, -1)
		for i in Map.PAVED.size():
			_chop(PackedVector2Array(Map.PAVED[i]), i)
		for line in Map.DIRT:
			_chop(PackedVector2Array(line), -2)
		for item in Map.solids():
			var low := Vector2i(((item.at - Vector2.ONE * (item.r + 2.5)) / 16.0).floor())
			var high := Vector2i(((item.at + Vector2.ONE * (item.r + 2.5)) / 16.0).floor())
			for x in range(low.x, high.x + 1):
				for y in range(low.y, high.y + 1):
					yards.get_or_add(Vector2i(x, y), []).append(item)
	for way in ways:
		if way[1] != own and way[2].has_point(p) and Map.line_distance(way[0], p) < gap + (1.0 if way[1] == -1 else (-1.0 if way[1] == -2 else 0.0)):
			return false
	if Map.zone(p) != Map.LAND or Map.bridge_at(p) >= 0 or near_chain(p, 7.0):
		return false
	return not yards.get(Vector2i((p / 16.0).floor()), []).any(func(item): return item.at.distance_to(p) < item.r + 2.5)


func _chop(line: PackedVector2Array, owner: int) -> void:
	for k in range(0, line.size() - 1, 3):
		var piece := line.slice(k, k + 4)
		ways.append([piece, owner, Map.extent(piece, 12.0)])


# Bordes llenos en la calzada de la carrera: seto bajo pegado al asfalto, árboles detrás
# y copas sobre el camino por grupos. El lado que mira al mar queda despejado.
# Dado propio, para no mover el resto del bosque.
func _flanks(sets: Dictionary) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 1507
	for own in Map.PAVED.size():
		var line := Map.rounded(Map.PAVED[own])
		var total := Map.length_of(line)
		var open := [false, false]
		for s in range(10, int(total) - 10, 2):
			var p := Map.along(line, s)
			var ahead := (Map.along(line, s + 1.0) - p).normalized()
			for n in 2:
				var away: Vector2 = Vector2(ahead.y, -ahead.x) * (n * 2 - 1)
				if s % 6 == 4:
					open[n] = seaward(p, away)
				var verge: Vector2 = p + away * (Map.PAVED_HALF + dice.randf_range(0.7, 1.3))
				if not vacant(verge, own, 6.6):
					continue
				var heading := atan2(ahead.x, ahead.y)
				edge_grass.append(place(verge, heading))
				if n == 0 and s % 52 == 12:
					edge_lamps.append(place(p + away * (Map.PAVED_HALF + 1.4), heading + PI))
				# Seto continuo con huecos cortos. Hacia el mar solo queda la hierba.
				var shut := fposmod(s * 0.0085 + n * 0.41, 1.0) > 0.16
				if not open[n] and shut:
					var bush: Vector2 = p + away * (Map.PAVED_HALF + dice.randf_range(2.0, 3.2))
					if vacant(bush, own, 7.4) and land.ash(bush, Map.heat(bush)) < 0.35:
						sets.bush.append(place(bush, dice.randf_range(-PI, PI), dice.randf_range(0.62, 1.05), 0.1))
				if open[n] or s % 10 != 4:
					continue
				# Claro, arboleda a un solo lado y arboleda a los dos, cada unos 150 m. En la
				# última parte la copa cubre el asfalto.
				var beat := fposmod(s * 0.0068 + own * 0.37, 1.0)
				if beat < 0.5 or beat < 0.7 and (s / 147 + own) % 2 != n:
					continue
				var over := beat > 0.8
				var foot: Vector2 = p + away * (Map.PAVED_HALF + (dice.randf_range(3.6, 4.4) if over else dice.randf_range(5.0, 9.0)))
				if not vacant(foot, own, 9.0) or Map.shore(foot) < 6.0 or land.ash(foot, Map.heat(foot)) > 0.35 or tops.any(func(way): return Map.line_distance(way, foot) < 13.0):
					continue
				var kind := "broad"
				if land.blossom(foot) > 0.3:
					kind = "pink"
				elif not over and Map.shore(foot) < 44.0 and Map.probe(foot).y < 7.0:
					kind = "palm"
				elif not over and (own + s / 150) % 3 == 0:
					kind = "pine"
				sets[kind].append(place(foot, dice.randf_range(-PI, PI), dice.randf_range(1.4, 1.75) if over else dice.randf_range(0.85, 1.4), 0.2))


# Valla de la calzada donde el terreno cae hacia fuera. Sigue la cota del borde.
func _edges() -> void:
	for own in Map.PAVED.size():
		var line := Map.rounded(Map.PAVED[own])
		for s in range(8, int(Map.length_of(line)) - 12, 4):
			var p := Map.along(line, s)
			var ahead := (Map.along(line, s + 1.0) - p).normalized()
			var q := Map.along(line, s + 4.0)
			var on := (Map.along(line, s + 5.0) - q).normalized()
			for side in [-1.0, 1.0]:
				var away: Vector2 = Vector2(ahead.y, -ahead.x) * side
				if Map.probe(p).y - Map.probe(p + away * 17.0).y < 2.0:
					continue
				var foot: Vector2 = p + away * (Map.PAVED_HALF + 0.6)
				var next: Vector2 = q + Vector2(on.y, -on.x) * side * (Map.PAVED_HALF + 0.6)
				if not vacant(foot, own, 6.4) or not vacant(next, own, 6.4):
					continue
				var a := Map.world(foot, Map.probe(foot).y)
				var b := Map.world(next, Map.probe(next).y)
				# El eje Z local recorre un cuarto del vano, también en las curvas.
				edge_posts.append(Transform3D(Basis(Map.world(away, 0), UP, (b - a) / 4.0), a))


# Todo el follaje va arriba: el tronco puede nacer muy por debajo de la calzada.
func _arch_tree(pink: bool) -> void:
	var leaf := Color("fd8196") if pink else Color("4aaf50")
	var high := Color("ffbfd4") if pink else Color("a4dd40")
	model._pole(-UP, UP * 6.6, 0.5, 0.28, WOOD, 7)
	for k in 3:
		var out := Vector3(cos(TAU * k / 3.0 + 0.5), 0, sin(TAU * k / 3.0 + 0.5)) * 1.9 + UP * (6.5 + 0.2 * k)
		model._pole(UP * 5.0, out, 0.26, 0.14, WOOD, 5)
		model._crown(out, Vector3(2.3, 1.15, 2.3), leaf.lerp(high, 0.18 * k))
	model._crown(UP * 7.35, Vector3(2.9, 1.9, 2.9), leaf.lerp(high, 0.74))


# Árboles que se doblan sobre el camino y sirven de escalón, con su seta de impulso.
func _canopies(sets: Dictionary) -> void:
	var rings := []
	var mushrooms := []
	for grove in Map.canopies():
		mushrooms.append(place(grove.spring))
		for k in grove.spots.size():
			var top: Vector3 = grove.spots[k]
			var p := Vector2(top.x, top.z)
			var foot := p
			var best := INF
			# El tronco nace fuera de la calzada, en firme si puede ser y si no junto al puente.
			for ray in 32:
				for reach in [3.0, 5.0, 7.0, 9.0, 12.0, 15.0]:
					var out: Vector2 = p + Vector2.from_angle(TAU * ray / 32.0) * reach
					if Map.line_distance(land.road, out) < 9.6 or Map.on_track(out):
						continue
					var cost: float = reach + (0.0 if Map.zone(out) == Map.LAND else 8.0)
					if cost < best:
						best = cost
						foot = out
			var base := Map.world(foot, Map.probe(foot, true).y - 0.3)
			var tip := Map.world(p, top.y)
			# La malla del árbol mide 9,8 m. Se inclina sin torcer la copa.
			var basis := Basis(Vector3.RIGHT * 1.35, (tip - base) / 9.3, Vector3.BACK * 1.35)
			sets["arch_pink" if top.z > 430.0 else "arch_broad"].append(Transform3D(basis, base))
			rings.append(Transform3D(Basis(), tip + UP * 0.25))
	for k in 12:
		var a := TAU * k / 12.0
		model._puff(Vector3(cos(a), 0, sin(a)) * 3.1, Vector3(0.55, 0.14, 0.55), Color("fff3a0") if k % 2 else WHITE, 5)
	stamp(rings, false, 0.0, 260.0, false)
	model._pole(-UP * 0.2, UP * 0.7, 0.75, 0.6, Color("fff1d8"), 9)
	model._puff(UP * 0.85, Vector3(2.5, 0.62, 2.5), Color("ff6f9f"), 12)
	for k in 7:
		var a := TAU * k / 7.0
		model._puff(Vector3(cos(a) * 1.5, 1.27, sin(a) * 1.5), Vector3(0.34, 0.12, 0.34), WHITE, 6)
	stamp(mushrooms, true, 0.0, 260.0)


# Hierba en el arcén, farolas y paneles de curva.
func _verges() -> void:
	var grass := []
	var lamps := []
	var total := Map.length_of(land.road)
	for s in range(12, int(total) - 12, 2):
		var p := Map.along(land.road, s)
		var ahead := (Map.along(land.road, s + 1) - p).normalized()
		for side in [-1.0, 1.0]:
			var away: Vector2 = Vector2(ahead.y, -ahead.x) * side
			var verge: Vector2 = p + away * rng.randf_range(7.9, 8.7)
			if Map.zone(verge) == Map.LAND and absf(Map.probe(verge).y - Map.probe(p).y) < 1.2:
				grass.append(place(verge, atan2(ahead.x, ahead.y)))
		if s % 46 == 12 and Map.zone(p + Vector2(ahead.y, -ahead.x) * 8.4) == Map.LAND:
			lamps.append(place(p + Vector2(ahead.y, -ahead.x) * 8.4, atan2(ahead.x, ahead.y)))
	grass.append_array(edge_grass)
	lamps.append_array(edge_lamps)
	for i in 42:
		var foot := Vector3(rng.randf_range(-0.56, 0.56), -0.04, rng.randf_range(-1.1, 1.1))
		var tip := foot + Vector3(rng.randf_range(-0.26, 0.26), rng.randf_range(0.18, 0.64), 0)
		model._tri(foot - Vector3.RIGHT * 0.095, foot + Vector3.RIGHT * 0.095, tip, Color("227745").lerp(Color("b4d841"), rng.randf()), Vector3.BACK)
		if i % 13 == 0:
			model._puff(tip, Vector3(0.105, 0.075, 0.105), Color("fff3b7") if i % 2 else Color("fe7652"), 4)
	var blades: StandardMaterial3D = model._material.duplicate()
	blades.cull_mode = BaseMaterial3D.CULL_DISABLED
	stamp(grass, false, 0.0, 130.0, false, blades)
	# Farola con brazo hacia la calzada y banderola.
	model._pole(-UP * 0.3, UP * 5.2, 0.13, 0.09, NAVY, 6)
	model._pole(UP * 5.1, Vector3(-1.7, 5.5, 0), 0.08, 0.06, NAVY, 5)
	model._pole(Vector3(-1.7, 5.5, 0), Vector3(-1.7, 5.15, 0), 0.1, 0.42, NAVY, 7)
	model._puff(Vector3(-1.7, 5.08, 0), Vector3(0.3, 0.16, 0.3), Color("fff0a8"), 7)
	for face in [Vector3.BACK, Vector3.FORWARD]:
		model._quad(Vector3(0.12, 4.7, 0), Vector3(1.05, 4.7, 0), Vector3(1.05, 2.9, 0), Vector3(0.12, 2.9, 0), CORAL, face)
		model._tri(Vector3(0.12, 2.9, 0), Vector3(1.05, 2.9, 0), Vector3(0.58, 2.4, 0), CORAL, face)
		model._quad(Vector3(0.32, 4.1, 0) + face * 0.02, Vector3(0.85, 4.1, 0) + face * 0.02, Vector3(0.85, 3.5, 0) + face * 0.02, Vector3(0.32, 3.5, 0) + face * 0.02, WHITE, face)
	stamp(lamps, false, 0.0, 240.0)


# --- Volcán, cascadas y roca --------------------------------------------------

# Banda que se pega a la ladera desde base hacia dentro, hasta ganar esa altura.
func _slope(base: Vector2, inward: Vector2, width: float, height: float, foot: float, lift: float, material: Material, longest := 120.0) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := Vector2(inward.y, -inward.x)
	var rows := 0
	var run := 0.0
	var climbed := 0.0
	var last := foot
	while run < longest:
		var p := base + inward * run + side * sin(run * 0.13) * 1.6
		var top := -INF
		for j in 7:
			top = maxf(top, Map.probe(p + side * width * (j / 6.0 - 0.5), true).y)
		var y := maxf(foot, top + lift)
		# Acaba al ganar la altura o en la cresta, sin bajar por la otra ladera.
		if rows > 3 and (y > foot + height or y < last - 0.8):
			break
		climbed += Vector2(1.5, y - last).length()
		last = y
		var spread := 1.0 + 0.35 * exp(-climbed / 6.0)
		for j in 5:
			var k := j / 4.0 - 0.5
			tool.set_normal(Vector3(-inward.x, 0.6, inward.y).normalized())
			tool.set_uv(Vector2(k, climbed))
			tool.add_vertex(Map.world(p + side * width * k * spread, y + 0.5 * cos(k * PI)))
		if rows > 0:
			for j in 4:
				var a := rows * 5 + j
				for n in [a - 5, a, a - 4, a - 4, a, a + 1]:
					tool.add_index(n)
		rows += 1
		run += 1.5
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.layers |= land.Mirror.SCENERY
	land.add_child(node)


func _volcano() -> void:
	var lava: ShaderMaterial = land.paint(land.LAVA)
	var core := Map.VOLCANO
	for ray in [[Vector2(212, 272), 8.0], [Vector2(222, 186), 6.0], [Vector2(262, 138), 7.0], [Vector2(330, 340), 6.0], [Vector2(414, 206), 8.0]]:
		_slope(ray[0], (core - ray[0]).normalized(), ray[1], 200.0, Map.probe(ray[0]).y, 0.35, lava, ray[0].distance_to(core) - 17.0)
	# Lago del cráter y resplandor en el borde.
	var lake := CylinderMesh.new()
	lake.top_radius = Map.CRATER * 0.9
	lake.bottom_radius = lake.top_radius
	lake.height = 0.2
	var disc := MeshInstance3D.new()
	disc.mesh = lake
	disc.material_override = lava
	disc.position = Map.world(core, Map.probe(core).y + 5.0)
	land.add_child(disc)
	# Humo: la fase viaja en el alfa y el movimiento se calcula en la GPU.
	for i in 26:
		_billow(Vector3(cos(i * 2.4) * 7.0, 0, sin(i * 2.4) * 7.0), Vector3(9, 7, 9) * (0.8 + 0.3 * sin(i * 1.7)), i / 26.0)
	stamp([Transform3D(Basis.IDENTITY, Map.world(core, Map.probe(core).y + 6.0))], true, 0.0, 0.0, false, land.paint(land.SMOKE))
	var plume: MultiMeshInstance3D = land.get_child(-1)
	plume.custom_aabb = AABB(Map.world(core, 60.0) - Vector3(60, 0, 80), Vector3(190, 190, 160))
	# Vapor donde la lava cae al mar y fumarolas en la ceniza.
	var vents := [Transform3D(Basis.from_scale(Vector3.ONE * 0.42), Map.world(Vector2(176, -36), 0.0))]
	# Encuentros de la lava con el río.
	for p in [Vector2(98, 440), Vector2(-76, 630)]:
		vents.append(Transform3D(Basis.from_scale(Vector3.ONE * 0.3), Map.world(p, Map.probe(p).y)))
	for p in [Vector2(238, 402), Vector2(262, 366), Vector2(246, 96), Vector2(186, 120), Vector2(152, 372), Vector2(292, 392), Vector2(74, 1060), Vector2(28, 1128), Vector2(66, 1196)]:
		vents.append(Transform3D(Basis.from_scale(Vector3.ONE * 0.09), Map.world(p, Map.probe(p).y)))
	for i in 9:
		_billow(Vector3(cos(i * 2.4) * 8.0, 0, sin(i * 2.4) * 8.0), Vector3(9, 7, 9), i / 9.0)
	stamp(vents, false, 0.0, 480.0, false, land.paint(land.SMOKE.replace("vec3(1.0,0.42,0.12)", "vec3(0.92,0.97,1.0)").replace("vec3(0.35,0.28,0.36)", "vec3(0.8,0.88,0.94)").replace("vec3(0.42,0.38,0.47)", "vec3(0.74,0.82,0.9)")))
	# Costras incandescentes y agujas en las orillas de la colada.
	var shards := []
	for i in 700:
		var q := Vector2(rng.randf_range(-110, 300), rng.randf_range(-30, 770))
		var gap := Map.heat(q)
		if gap > 0.8 and gap < 5.0 and Map.zone(q) == Map.LAND and Map.shore(q) > 4.0 and Map.bridge_at(q) < 0 and clear(q, 10.0, 7.0):
			shards.append(place(q, rng.randf_range(-PI, PI), rng.randf_range(0.6, 1.5), 0.3))
	for i in 260:
		var q := Vector2(rng.randf_range(10, 100), rng.randf_range(1000, 1240))
		var gap := Map.heat(q)
		if gap > 0.8 and gap < 6.0 and Map.zone(q) == Map.LAND and clear(q, 12.0, 8.0):
			shards.append(place(q, rng.randf_range(-PI, PI), rng.randf_range(0.6, 1.7), 0.3))
	for k in 6:
		var at := Vector3(cos(k * 1.6), 0, sin(k * 2.1)) * (0.4 + 0.24 * k)
		model._pole(at, at + Vector3(0.3 * sin(k * 3.0), 2.7 - 0.32 * k, 0.24 * cos(k * 2.0)), 0.66 - 0.06 * k, 0.05, Color("2d2129").lerp(Color("5b3134"), 0.16 * k), 5)
	stamp(shards, true, 0.0, 320.0)


# Bocanada esférica de normales suaves. La fase del humo viaja en el alfa.
func _billow(at: Vector3, radius: Vector3, phase: float) -> void:
	var tint := Color(1, 1, 1, phase)
	var sides := 12
	var bands := 7
	for j in bands:
		for i in sides:
			var corner := []
			for q in [[i, j], [i, j + 1], [i + 1, j], [i, j + 1], [i + 1, j + 1], [i + 1, j]]:
				var up: float = PI * q[1] / bands
				corner.append(Vector3(sin(up) * cos(TAU * q[0] / sides), cos(up), sin(up) * sin(TAU * q[0] / sides)))
			for n: Vector3 in corner:
				model._v.append(at + n * radius)
				model._n.append(n)
				model._c.append(tint)


func _waterfalls() -> void:
	var falls: ShaderMaterial = land.paint(land.FALL)
	var mist := []
	# Pie, dirección ladera adentro, anchura y altura.
	for item in [[Vector2(14, 318), Vector2(-1, -0.2), 8.0, 32.0], [Vector2(-140, 318), Vector2(1, 0.05), 8.0, 40.0], [Vector2(-224, 694), Vector2(-1, 0.05), 13.0, 74.0],
			[Vector2(-206, 720), Vector2(-1, 0.3), 5.0, 34.0], [Vector2(-388, 640), Vector2(1, 0.1), 9.0, 60.0],
			[Vector2(-218, 580), Vector2(-1, 0.1), 6.0, 38.0], [Vector2(372, 660), Vector2(-1, 0), 8.0, 44.0]]:
		var inward: Vector2 = item[1].normalized()
		var foot: Vector2 = item[0]
		# Busca la orilla: el pie queda sobre el agua, junto a la roca.
		for k in 60:
			if Map.zone(foot + inward * 2.0) != Map.WATER:
				break
			foot += inward
		_slope(foot, inward, item[2], item[3], Map.probe(foot).y, 0.5, falls)
		for k in 7:
			mist.append(Transform3D(Basis.from_scale(Vector3(1.0, 0.7 + 0.4 * sin(k * 2.0), 1.0) * item[2] * 0.2), Map.world(foot - inward * 1.5 + Vector2(inward.y, -inward.x) * item[2] * (k / 6.0 - 0.5), Map.probe(foot).y)))
	model._puff(Vector3.ZERO, Vector3(1.1, 0.8, 1.1), Color("e9ffff"), 7)
	stamp(mist, false, 0.0, 300.0, false, glow())


# Arco natural de media anchura 1 y altura 1, sobre el plano XY.
func _arch_shape() -> void:
	var rows := []
	for i in 15:
		var angle := PI * i / 14.0
		var thick := 0.20 + 0.05 * sin(i * 2.7) + 0.12 * absf(cos(angle))
		var inner := Vector3(cos(angle), sin(angle) * 0.86, 0)
		var outer := Vector3(cos(angle) * (1.0 + thick), sin(angle) * 0.86 + 0.06 + thick * 0.9, 0)
		var deep := Vector3(0, 0, 0.17 + 0.03 * cos(i * 1.9))
		rows.append([inner - deep, inner + deep, outer + deep * 0.8, outer - deep * 0.8])
		if i > 0:
			var prev: Array = rows[i - 1]
			var out := Vector3(cos(angle), sin(angle), 0)
			var colors := [Color("77706f"), Color("9b9187"), Color("a8a08e"), Color("8a817d")]
			for j in 4:
				var n: Vector3 = [-out, Vector3.BACK, out, Vector3.FORWARD][j]
				model._quad(prev[j], rows[i][j], rows[i][(j + 1) % 4], prev[(j + 1) % 4], colors[j], n)
	for side in [-1.0, 1.0]:
		model._pole(Vector3(side * 1.16, -0.7, 0), Vector3(side * 1.12, 0.2, 0), 0.36, 0.25, Color("8a817d"), 8)
	for k in 5:
		model._puff(Vector3(0.9 * (k - 2) / 2.0, 1.1 - 0.12 * absf(k - 2.0), 0), Vector3(0.17, 0.07, 0.15), Color("6ba844"), 6)


func _arches() -> void:
	var places := []
	# Centro, rumbo de paso, media luz, altura y fondo.
	for item in [[Vector2(-99, 473), -0.70, 22.0, 18.0, 26.0], [Vector2(-222, 555), 0.3, 20.0, 21.0, 32.0], [Vector2(207, 346), -0.4, 20.0, 21.0, 32.0], [Vector2(96, 378), 0.1, 21.0, 20.0, 30.0],
			[Vector2(-372, 178), 0.5, 13.0, 17.0, 24.0], [Vector2(-168, -88), 0.0, 17.0, 20.0, 30.0], [Vector2(398, 470), 1.2, 15.0, 19.0, 26.0], [Vector2(-300, 930), 2.2, 18.0, 24.0, 32.0], [Vector2(262, 984), 1.8, 14.0, 18.0, 26.0],
			# Bahía de los Veleros: arcos en la ruta del agua, sobre el viaducto y mar adentro.
			[Vector2(-41, 1096), -0.35, 13.0, 17.0, 24.0], [Vector2(-36, 1168), 0.18, 12.0, 15.0, 20.0], [Vector2(-73.5, 1142), 0.21, 15.5, 19.0, 34.0],
			[Vector2(-156, 1098), 0.9, 17.0, 24.0, 28.0], [Vector2(-214, 1176), 1.7, 14.0, 20.0, 24.0], [Vector2(-226, 1010), 0.3, 19.0, 27.0, 32.0],
			# Túnel de la cornisa, en tres bóvedas seguidas.
			[Vector2(6.0, 833), -0.13, 12.5, 12.0, 30.0], [Vector2(4.7, 843), -0.10, 13.4, 13.5, 32.0], [Vector2(3.4, 853), -0.13, 12.6, 12.4, 30.0]]:
		var level := Map.probe(item[0]).y
		places.append(Transform3D(Basis(UP, -item[1]) * Basis.from_scale(Vector3(item[2], item[3], item[4])), Map.world(item[0], level)))
	_arch_shape()
	stamp(places, true, 0.0, 0.0, true, land.paint(land.ROCK))


# Farallones frente a la costa e islotes en el horizonte.
func _sea_stacks() -> void:
	var stacks := []
	var reefs := []
	for i in 1500:
		var p := Vector2(rng.randf_range(-440, 490), rng.randf_range(-130, Map.BOUNDS.end.y))
		var shore := Map.shore(p)
		if shore > -18.0 or p.y < 0.0 and absf(p.x) < 60.0 or p.distance_to(Vector2(-160, -50)) < 60.0 or not clear(p, 24.0, 17.0):
			continue
		if shore > -70.0 and stacks.size() < 54 and not stacks.any(func(t): return Vector2(t.origin.x, -t.origin.z).distance_to(p) < 42.0):
			var size := rng.randf_range(3.6, 9.5)
			stacks.append(Transform3D(Basis(UP, rng.randf() * TAU) * Basis.from_scale(Vector3(size, size * rng.randf_range(0.8, 2.1), size)), Map.world(p, Map.SEA_Y)))
		elif reefs.size() < 210:
			reefs.append(Transform3D(Basis(UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 2.6)), Map.world(p, Map.SEA_Y)))
	for k in 5:
		var out := Vector3(cos(k * 2.4), 0, sin(k * 2.4)) * (0.0 if k == 0 else 0.62)
		var high := 1.35 - 0.17 * k + 0.12 * sin(k * 4.0)
		model._pole(out - UP * 0.5, out + UP * high * 0.55, 0.72 - 0.05 * k, 0.5 - 0.04 * k, Color("7f8a90"), 8)
		model._pole(out + UP * high * 0.55, out + UP * high, 0.54 - 0.04 * k, 0.36 - 0.03 * k, Color("a39a90"), 8)
		model._puff(out + UP * high, Vector3(0.42 - 0.03 * k, 0.12, 0.42 - 0.03 * k), Color("7dbb4c"), 8)
	if not swap("Farallon", stacks):
		stamp(stacks, true, 0.0, 0.0, true, land.paint(land.ROCK))
	_archipelago()
	# Espuma alrededor de cada farallón y de los escollos.
	for k in 16:
		var a := Vector3(cos(TAU * k / 16.0), 0, sin(TAU * k / 16.0))
		var b := Vector3(cos(TAU * (k + 1) / 16.0), 0, sin(TAU * (k + 1) / 16.0))
		model._quad(a * 1.05, a * (1.42 + 0.1 * sin(k * 2.0)), b * (1.42 + 0.1 * sin(k * 2.0 + 2.0)), b * 1.05, Color("e2ffff"))
	stamp(stacks.map(func(t): return Transform3D(Basis.from_scale(Vector3(t.basis.x.length(), 1, t.basis.x.length()) * 1.05), t.origin + UP * 0.14)), false, 0.0, 420.0, false, glow())
	model._puff(Vector3.ZERO, Vector3(1.6, 0.8, 1.2), Color("53727b"), 6)
	model._puff(Vector3(1.2, 0, 0.9), Vector3(0.9, 0.5, 0.8), Color("6a878c"), 5)
	stamp(reefs, false, 0.0, 280.0, false)


# Islas vecinas con playa, acantilado y praderas. Radio 1 y altura cercana a 1.
static func islet(seed: int, peaks: int) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = seed
	noise.frequency = 1.5
	noise.fractal_octaves = 3
	var summits := []
	for k in peaks:
		summits.append(Vector3(cos(k * 2.4 + seed) * 0.42, sin(k * 2.4 + seed) * 0.42, 1.0 - 0.2 * k) if k else Vector3(0.05, 0.0, 1.0))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 44
	var rings := 15
	for j in rings + 1:
		for i in sides:
			var r := float(j) / rings
			var out := Vector2.from_angle(TAU * i / sides) * r
			var q := out * (1.0 + 0.32 * noise.get_noise_2d(out.x * 0.8 + 9.0, out.y * 0.8))
			var high := 0.0
			for summit: Vector3 in summits:
				high = maxf(high, summit.z * exp(-Vector2(summit.x, summit.y).distance_squared_to(q) * (3.6 + summit.z * 1.6)))
			var ridge := absf(noise.get_noise_2d(q.x * 1.7, q.y * 1.7))
			# Meseta cortada a pico y una playa estrecha al pie.
			var land_part := 1.0 - smoothstep(0.76, 0.86, r + 0.16 * noise.get_noise_2d(q.x * 2.0 + 30.0, q.y * 2.0))
			var y := land_part * (0.13 + 0.87 * high * (1.0 - 0.38 * ridge) + 0.05 * ridge) + 0.05 * (1.0 - r) - 0.012
			tool.set_smooth_group(0)
			tool.set_color(Color("e9d6a4", 0.0) if land_part < 0.05 else Color("a59d94", 1.0))
			tool.add_vertex(Vector3(q.x, y - (0.08 if j == rings else 0.0), q.y))
	for j in rings:
		for i in sides:
			var a := j * sides + i
			var b := j * sides + (i + 1) % sides
			for k in [a, a + sides, b, b, a + sides, b + sides]:
				tool.add_index(k)
	tool.generate_normals()
	return tool.commit()


# Islas a media distancia y, detrás, sierras altas que la bruma aclara.
func _archipelago() -> void:
	var paint: ShaderMaterial = land.paint(land.ROCK.replace("vec3(0.12,0.36,0.12)", "vec3(0.10,0.42,0.22)").replace("vec3(0.48,0.66,0.16)", "vec3(0.56,0.78,0.22)").replace("smoothstep(0.42,0.75,", "smoothstep(0.16,0.44,"))
	var center := Map.BOUNDS.get_center()
	var places := [[], [], []]
	for i in 48:
		var tall := i >= 20
		var turn := TAU * (i / 20.0 if not tall else (i - 20) / 28.0) + rng.randf_range(-0.12, 0.12)
		var ray := Vector2.from_angle(turn)
		var edge := minf(Map.BOUNDS.size.x * 0.5 / maxf(absf(ray.x), 0.01), Map.BOUNDS.size.y / 2.0 / maxf(absf(ray.y), 0.01))
		var size := rng.randf_range(150, 240) if tall else rng.randf_range(48, 95)
		var p := center + ray * (edge + size * 1.4 + (rng.randf_range(300, 430) if tall else rng.randf_range(30, 130)))
		var high := size * (rng.randf_range(0.42, 0.68) if tall else rng.randf_range(0.34, 0.55))
		places[i % 3].append(Transform3D(Basis(UP, rng.randf() * TAU) * Basis.from_scale(Vector3(size, high, size)), Map.world(p, Map.SEA_Y)))
	for k in 3:
		var source := MeshInstance3D.new()
		source.mesh = islet(11 + 6 * k, 2 + k)
		source.material_override = paint
		source.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		land.batch(source, places[k])
		source.free()


# --- Puentes, vallas y cables --------------------------------------------------

func _garland(a: Vector3, b: Vector3, sag: float, count: int) -> void:
	var across := (b - a).normalized()
	var face := across.cross(UP)
	var last := a
	for i in count:
		var f := (i + 1.0) / count
		var next := a.lerp(b, f) - UP * sag * 4.0 * f * (1.0 - f)
		model._pole(last, next, 0.04, 0.04, NAVY, 3)
		var top := (last + next) * 0.5
		for n in [face, -face]:
			model._tri(top - across * 0.34, top + across * 0.34, top - UP * 1.0, FLAGS[i % FLAGS.size()], n)
		last = next


func _bridges() -> void:
	# Puentes de piedra: tablero, pretiles, arcos y banderines.
	for i in Map.CAUSEWAYS.size():
		var line: Array = Map.CAUSEWAYS[i]
		var a := Map.world(line[0], Map.deck(i))
		var b := Map.world(line[1], Map.deck(i))
		var axis := (b - a).normalized()
		var side := axis.cross(UP) * Map.CAUSEWAY_HALF
		var long := a.distance_to(b)
		model._quad(a - side, b - side, b + side, a + side, STONE.lightened(0.12))
		for k in int(long / 2.6):
			var seam := a + axis * (k + 0.5) * 2.6 + UP * 0.012
			model._quad(seam - side * 0.94, seam + axis * 0.16 - side * 0.94, seam + axis * 0.16 + side * 0.94, seam + side * 0.94, STONE.darkened(0.24))
		for sign_x in [-1.0, 1.0]:
			var rim: Vector3 = side * sign_x
			model._quad(a + rim, b + rim, b + rim - UP * 1.0, a + rim - UP * 1.0, STONE.darkened(0.15), rim)
			model._quad(a + rim + UP * 0.9, b + rim + UP * 0.9, b + rim, a + rim, STONE, rim)
			model._quad(a + rim * 0.94 + UP * 0.9, b + rim * 0.94 + UP * 0.9, b + rim * 0.94, a + rim * 0.94, STONE, -rim)
			model._quad(a + rim * 0.94 + UP * 0.9, b + rim * 0.94 + UP * 0.9, b + rim + UP * 0.9, a + rim + UP * 0.9, STONE.lightened(0.2))
			var masts := []
			for k in 6:
				var foot := a.lerp(b, k / 5.0) + rim
				model._pole(foot - UP * 6.0, foot + UP * 0.1, 1.1, 0.8, STONE.darkened(0.2), 8)
				model._pole(foot, foot + UP * 4.6, 0.12, 0.08, NAVY, 5)
				model._puff(foot + UP * 4.7, Vector3.ONE * 0.2, SAND, 5)
				masts.append(foot + UP * 4.5)
			for k in 5:
				_garland(masts[k], masts[k + 1], 0.8, 9)
	# Viaducto de la carretera sobre el torrente, con la cascada a la vista.
	for span in Map.spans():
		# Map.spans() mide desde 28 m antes de la salida.
		_viaduct(span[0] - 28.0, span[1] - 28.0)
	stamp([Transform3D.IDENTITY])


func _viaduct(start: float, finish: float) -> void:
	var masts := [[], []]
	for s in range(int(start) - 6, int(finish) + 7, 2):
		var p := Map.along(land.road, s)
		var q := Map.along(land.road, s + 2.0)
		var out := (q - p).normalized()
		var side := Vector2(out.y, -out.x) * 7.15
		for sign_x in [-1.0, 1.0]:
			var a := Map.world(p + side * sign_x, Map.probe(p).y)
			var b := Map.world(q + side * sign_x, Map.probe(q).y)
			var rim := Map.world(side * sign_x, 0.0)
			model._quad(a + UP * 0.06, b + UP * 0.06, b - rim * 0.12 + UP * 0.06, a - rim * 0.12 + UP * 0.06, Color("d8d2c2"))
			model._quad(a + UP * 0.06, b + UP * 0.06, b - UP * 1.5, a - UP * 1.5, Color("c9583c"), rim)
			model._quad(b - UP * 1.5, a - UP * 1.5, a - rim - UP * 1.5, b - rim - UP * 1.5, Color("7c3b35"), -UP)
			model._pole(a, a + UP * 1.15, 0.11, 0.1, CORAL, 5)
			model._pole(a + UP * 1.1, b + UP * 1.1, 0.1, 0.1, WHITE, 5)
			model._pole(a + UP * 0.6, b + UP * 0.6, 0.07, 0.07, CORAL, 4)
			if (s - int(start) + 6) % 8 == 0:
				model._pole(a, a + UP * 9.0, 0.17, 0.11, CORAL, 6)
				model._puff(a + UP * 9.1, Vector3.ONE * 0.26, SAND, 6)
				masts[int(sign_x > 0.0)].append(a + UP * 8.8)
				model._pole(a - UP * 15.0, a - UP * 1.2, 0.95, 0.7, STONE, 8)
	for k in masts[0].size():
		_garland(masts[0][k], masts[1][k], 0.9, 17)
		if k > 0:
			for j in 2:
				_garland(masts[j][k - 1], masts[j][k], 0.7, 9)


# Valla en los tramos donde el talud exterior cae más de dos metros.
func _rails() -> void:
	var posts := []
	var total := Map.length_of(land.road)
	for s in range(8, int(total) - 8, 4):
		var p := Map.along(land.road, s)
		var ahead := (Map.along(land.road, s + 1.0) - p).normalized()
		for side in [-1.0, 1.0]:
			var away: Vector2 = Vector2(ahead.y, -ahead.x) * side
			if not Map.spans().any(func(span): return s + 28 > span[0] - 8 and s + 28 < span[1] + 10) and Map.probe(p).y - Map.probe(p + away * 19.0).y > 2.0:
				var foot: Vector2 = p + away * 7.7
				var next := Map.probe(Map.along(land.road, s + 4.0)).y - Map.probe(p).y
				posts.append(Transform3D(Basis(Map.world(away, 0), UP, Map.world(ahead, next / 4.0)), Map.world(foot, Map.probe(p).y)))
	posts.append_array(edge_posts)
	# El eje Z local recorre un metro de carretera.
	model._pole(-UP * 0.6, UP * 0.95, 0.1, 0.09, NAVY, 5)
	for side in [Vector3.RIGHT, Vector3.LEFT]:
		model._quad(Vector3(0, 0.45, 0), Vector3(0, 0.45, 4), Vector3(0, 0.86, 4), Vector3(0, 0.86, 0), WHITE, side)
		model._quad(Vector3(0, 0.6, 1.2) + side * 0.02, Vector3(0, 0.6, 2.8) + side * 0.02, Vector3(0, 0.72, 2.8) + side * 0.02, Vector3(0, 0.72, 1.2) + side * 0.02, CORAL, side)
	stamp(posts, false, 0.0, 260.0)


# Pórtico de celosía de diez metros. El corredor pasa entre las dos patas.
func pylons(places: Array) -> void:
	for side in [-1.0, 1.0]:
		var legs := []
		for deep in [-1.0, 1.0]:
			var foot := Vector3(3.5 * side, -0.6, 0.9 * deep)
			var head := Vector3(2.1 * side, 10.4, 0.28 * deep)
			legs.append([foot, head])
			model._pole(foot, head, 0.17, 0.11, Color("4a5f7d"), 5)
			model._pole(foot - UP * 0.4, foot + UP * 0.9, 0.5, 0.36, STONE, 6)
		for k in 6:
			var a: Vector3 = legs[k % 2][0].lerp(legs[k % 2][1], k / 6.0 + 0.05)
			var b: Vector3 = legs[(k + 1) % 2][0].lerp(legs[(k + 1) % 2][1], (k + 1) / 6.0 + 0.03)
			model._pole(a, b, 0.06, 0.06, Color("9fbccb"), 3)
	for deep in [-0.28, 0.28]:
		model._pole(Vector3(-3.6, 10.5, deep), Vector3(3.6, 10.5, deep), 0.12, 0.12, Color("4a5f7d"), 5)
		model._pole(Vector3(-2.1, 10.5, deep), Vector3(0, 11.7, 0), 0.08, 0.08, Color("9fbccb"), 4)
		model._pole(Vector3(2.1, 10.5, deep), Vector3(0, 11.7, 0), 0.08, 0.08, Color("9fbccb"), 4)
	for k in 3:
		model._pole(UP * (10.42 - 0.15 * k), UP * (10.3 - 0.15 * k), 0.26, 0.16, MINT if k % 2 else WHITE, 7)
	for side in [-1.0, 1.0]:
		model._puff(Vector3(3.6 * side, 10.75, 0), Vector3.ONE * 0.24, CORAL, 6)
	stamp(places, true, 0.0, 600.0)


# --- Construcciones -----------------------------------------------------------

func _house(wall: Color, roof: Color, tall: float) -> void:
	box(Vector3(0, -0.6, 0), Vector3(7.0, 1.6, 6.0), STONE.darkened(0.1))
	box(Vector3(0, 0.2 + tall / 2.0, 0), Vector3(6.4, tall, 5.4), wall)
	var eave := 0.2 + tall
	for side in [-1.0, 1.0]:
		var ridge := Vector3(0, eave + 2.5, 0)
		var x := Vector3(3.8, 0, 0)
		var low := Vector3(0, eave - 0.35, 3.4 * side)
		model._quad(low - x, low + x, ridge + x, ridge - x, roof, Vector3(0, 1, side))
		model._quad(low - x - UP * 0.2, low + x - UP * 0.2, ridge + x - UP * 0.2, ridge - x - UP * 0.2, roof.darkened(0.45), Vector3(0, -1, -side))
		model._quad(low - x, low + x, low + x - UP * 0.24, low - x - UP * 0.24, WHITE, Vector3(0, 0, side))
		var gable := Vector3(3.2 * side, eave, 0)
		model._tri(gable - Vector3(0, 0, 2.7), gable + Vector3(0, 0, 2.7), gable + UP * 2.2, wall, Vector3(side, 0, 0))
		for k in 2:
			var pane := Vector3((k * 2.0 - 1.0) * 1.95, 0.2 + tall * 0.62, 2.72 * side)
			box(pane, Vector3(1.25, 1.35, 0.1), WHITE)
			box(pane + Vector3(0, 0, 0.05 * side), Vector3(0.98, 1.05, 0.1), Color("3d7f9e"))
			box(pane - UP * 0.85 + Vector3(0, 0, 0.2 * side), Vector3(1.3, 0.26, 0.4), WOOD)
			model._puff(pane - UP * 0.65 + Vector3(0, 0, 0.24 * side), Vector3(0.55, 0.22, 0.18), CORAL if k else Color("f0a3ce"), 5)
	box(Vector3(0, 1.15, -2.74), Vector3(1.2, 2.1, 0.12), WOOD.darkened(0.25))
	model._puff(Vector3(0.4, 1.1, -2.84), Vector3.ONE * 0.08, SAND, 4)
	model._quad(Vector3(-1.1, 2.5, -2.7), Vector3(1.1, 2.5, -2.7), Vector3(1.1, 2.15, -3.9), Vector3(-1.1, 2.15, -3.9), roof)
	box(Vector3(1.9, eave + 1.9, 0.9), Vector3(0.75, 1.9, 0.75), STONE)
	box(Vector3(1.9, eave + 2.9, 0.9), Vector3(0.95, 0.2, 0.95), STONE.darkened(0.3))


func _towns() -> void:
	var groups := {}
	var cottages := []
	var solids: Array = Map.solids()
	for i in solids.size():
		var item: Dictionary = solids[i]
		# Los molinos del oeste son las casas de la arboleda.
		if item.kind == "mill" and item.at.x < -440.0:
			cottages.append(item)
			continue
		groups.get_or_add(item.kind + (str(i % 4) if item.kind == "house" else ""), []).append(place(item.at, item.heading))
	var walls := [WHITE, Color("f7dfb4"), Color("e9f1ee"), Color("f5c9a8")]
	var roofs := [Color("d8503a"), Color("2f8f9d"), Color("e28a34"), Color("7d5aa6")]
	for k in 4:
		_house(walls[k], roofs[k], 3.2 if k % 2 else 4.6)
		if not swap("Casa" + "ABCD"[k], groups.get("house%d" % k, [])):
			stamp(groups.get("house%d" % k, []))
	model._mill(Vector3.ZERO, Vector3.FORWARD)
	if not swap("Molino", groups.get("mill", [])):
		stamp(groups.get("mill", []))
	_cottages(cottages)
	model._pole(-UP * 3.0, UP * 0.5, 5.2, 4.6, STONE, 12)
	model._tower(UP * 0.2)
	if not swap("Faro", groups.get("lighthouse", [])):
		stamp(groups.get("lighthouse", []))
	# Puestos del mercado, bancos y barriles en la plaza.
	var stalls := []
	for i in 160:
		var p := Vector2(rng.randf_range(-95, 95), rng.randf_range(432, 506))
		if stalls.size() < 12 and Map.zone(p) == Map.LAND and clear(p, 13.0, 9.0) and not stalls.any(func(t): return Vector2(t.origin.x, -t.origin.z).distance_to(p) < 12.0):
			stalls.append(place(p, Map.bearing(p, Vector2(-30, 470))))
	for x in [-1.8, 1.8]:
		for z in [-1.1, 1.1]:
			model._pole(Vector3(x, -0.2, z), Vector3(x, 2.5, z), 0.08, 0.08, WOOD, 4)
	for k in 6:
		var a := Vector3(-2.1 + 0.7 * k, 2.95, 1.3)
		var b := Vector3(-2.1 + 0.7 * k, 2.3, -1.6)
		model._quad(a, a + Vector3(0.7, 0, 0), b + Vector3(0.7, 0, 0), b, CORAL if k % 2 else WHITE)
		model._quad(b, b + Vector3(0.7, 0, 0), b + Vector3(0.7, -0.35, 0), b + Vector3(0, -0.35, 0), CORAL if k % 2 else WHITE, Vector3.FORWARD)
	box(Vector3(0, 0.55, -0.7), Vector3(3.6, 1.1, 1.0), WOOD)
	for k in 9:
		model._puff(Vector3(-1.5 + 0.37 * k, 1.2, -0.7 + 0.2 * sin(k * 2.0)), Vector3.ONE * 0.2, [Color("ff8b2d"), Color("d93040"), Color("8fcb3c")][k % 3], 5)
	if not swap("Puesto", stalls, 200.0):
		stamp(stalls, false, 0.0, 200.0)
	# Embarcadero del puerto, al este de la salida.
	for item in [[Vector2(58, -34), Vector2(74, -98)], [Vector2(-34, -26), Vector2(-44, -80)], [Vector2(-318, 420), Vector2(-366, 404)], [Vector2(-128, 1246), Vector2(-142, 1180)], [Vector2(232, 1140), Vector2(290, 1132)]]:
		var a := Map.world(item[0], 0.75)
		var b := Map.world(item[1], 0.75)
		var axis := (b - a).normalized()
		var side := axis.cross(UP) * 1.9
		for k in int(a.distance_to(b) / 0.9):
			var plank := a + axis * k * 0.9
			model._quad(plank - side, plank + axis * 0.8 - side, plank + axis * 0.8 + side, plank + side, WOOD.lightened(0.1 + 0.08 * sin(k * 3.0)))
			if k % 6 == 0:
				for s in [-1.0, 1.0]:
					model._pole(plank + side * s - UP * 6.0, plank + side * s + UP * 1.1, 0.2, 0.17, WOOD.darkened(0.3), 6)
					model._pole(plank + side * s + UP * 0.9, plank + side * s + UP * 1.12, 0.22, 0.22, WHITE, 6)
	stamp([Transform3D.IDENTITY], true, 0.0, 700.0)


# CasaMolino mirando al sendero, sobre un zócalo que salva el desnivel. Sin el
# modelo queda el molino de siempre.
func _cottages(items: Array) -> void:
	var homes := []
	for item: Dictionary in items:
		var front := Map.along(Map.ORCHARD, Map.nearest(Map.ORCHARD, item.at).y)
		homes.append(place(item.at, Map.bearing(item.at, front)))
	var shape := local_mesh("CasaMolino")
	if shape == null:
		model._mill(Vector3.ZERO, Vector3.FORWARD)
	else:
		repeat(shape, homes.map(func(t): return t.scaled_local(Vector3.ONE * COTTAGE)))
		model._pole(-UP * 3.5, UP * 0.06, 4.4, 4.3, STONE, 14)
	stamp(homes)


# Sitios a los lados de un sendero, cada cierto paso y sin tapar cruces ni arcos.
func beside(line: Array, step: int, reach: float, both: bool) -> Array:
	var spots := []
	var n := 0
	for s in range(24, int(Map.length_of(line)) - 20, step):
		var p := Map.along(line, s)
		var ahead := (Map.along(line, s + 1.0) - p).normalized()
		n += 1
		for side in [-1.0, 1.0]:
			if not both and (side > 0.0) != (n % 2 == 0):
				continue
			var foot: Vector2 = p + Vector2(ahead.y, -ahead.x) * side * reach
			if Map.zone(foot) == Map.LAND and not near_chain(foot, 9.0) and clear(foot, 12.0, reach - 0.8):
				spots.append({"at": foot, "heading": atan2(ahead.x, ahead.y)})
	return spots


# Apoya una pieza plana en la pendiente.
func lay(p: Vector2, size: float) -> Transform3D:
	var up := Vector3(Map.probe(p - Vector2(2, 0)).y - Map.probe(p + Vector2(2, 0)).y, 4.0, Map.probe(p + Vector2(0, 2)).y - Map.probe(p - Vector2(0, 2)).y).normalized()
	var x := up.cross(Vector3.BACK).normalized()
	return Transform3D(Basis(x, up, x.cross(up)) * Basis.from_scale(Vector3.ONE * size), Map.world(p, Map.probe(p).y + 0.1))


# Arboleda del oeste: pétalos en el aire y en los bordes, y faroles de piedra.
func _orchard() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 1040
	var pinks := [Color("ff9fbd"), Color("ffc4d6"), Color("ffe6ec")]
	var air := []
	for s in range(40, int(Map.length_of(Map.ORCHARD)) - 50, 15):
		var p := Map.along(Map.ORCHARD, s)
		air.append(place(p + Vector2(dice.randf_range(-5, 5), dice.randf_range(-5, 5)), dice.randf_range(-PI, PI)))
	for k in 44:
		var at := Vector3(dice.randf_range(-9, 9), dice.randf_range(0, 9), dice.randf_range(-9, 9))
		var tint: Color = pinks[k % 3]
		tint.a = dice.randf()
		for corner: Vector3 in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, 1)]:
			model._v.append(at)
			model._n.append(corner.normalized())
			model._c.append(tint)
	stamp(air, false, 0.0, 130.0, false, land.paint(land.PETALS))
	var drifts := beside(Map.ORCHARD, 7, 5.9, true).map(func(spot): return lay(spot.at, dice.randf_range(0.7, 1.25)))
	for k in 60:
		var out := Vector2.from_angle(k * 2.4) * sqrt(k / 60.0) * 1.9
		var ray := Vector2.from_angle(k * 1.7) * 0.1
		var c := Vector3(out.x, 0.02 * (k % 3), out.y)
		var u := Vector3(ray.x, 0.03, ray.y)
		var v := Vector3(-ray.y, 0, ray.x) * 0.7
		model._quad(c - u, c + v, c + u, c - v, pinks[k % 3])
	stamp(drifts, false, 0.0, 95.0, false)
	var lamps := beside(Map.ORCHARD, 26, 6.8, false).map(func(spot): return place(spot.at, spot.heading))
	model._pole(-UP * 0.6, UP * 0.3, 0.62, 0.5, STONE.darkened(0.12), 6)
	model._pole(UP * 0.3, UP * 1.35, 0.22, 0.2, STONE, 6)
	model._pole(UP * 1.35, UP * 1.55, 0.26, 0.5, STONE, 6)
	for x in [-0.32, 0.32]:
		for z in [-0.32, 0.32]:
			model._pole(Vector3(x, 1.55, z), Vector3(x, 2.15, z), 0.07, 0.07, STONE.darkened(0.1), 4)
	model._pole(UP * 2.15, UP * 2.65, 0.82, 0.1, STONE.darkened(0.22), 6)
	model._puff(UP * 2.72, Vector3.ONE * 0.14, STONE, 5)
	stamp(lamps, false, 0.0, 200.0)
	model._puff(UP * 1.85, Vector3.ONE * 0.27, Color("ffc072"), 6)
	stamp(lamps, false, 0.0, 200.0, false, glow())


# Cornisa del este: hitos con luz, estandartes al viento, agujas de roca y cordadas.
func _ridge() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 1041
	# Todos los estandartes ondean hacia el mismo lado.
	var flags := beside(Map.RIDGE, 17, 7.4, true).map(func(spot): return place(spot.at, 0.55))
	for k in 3:
		var tints: Array = [[CORAL, WHITE], [Color("1fa79b"), SAND], [Color("6a57c9"), WHITE]][k]
		model._pole(-UP * 0.6, UP * 6.4, 0.09, 0.06, NAVY, 5)
		model._puff(UP * 6.5, Vector3.ONE * 0.16, SAND, 5)
		for i in 3:
			# Borde inferior cortado en diagonal.
			var a := 0.12 + 0.36 * i
			var b := a + 0.36
			for j in 8:
				var low := j / 8.0
				var top := (j + 1) / 8.0
				model._quad(Vector3(a, lerpf(2.0 + 0.9 * a, 6.2, low), 0), Vector3(b, lerpf(2.0 + 0.9 * b, 6.2, low), 0),
					Vector3(b, lerpf(2.0 + 0.9 * b, 6.2, top), 0), Vector3(a, lerpf(2.0 + 0.9 * a, 6.2, top), 0), tints[1] if j in [2, 3, 6] else tints[0], Vector3.BACK)
		stamp(range(k, flags.size(), 3).map(func(n): return flags[n]), true, 0.0, 260.0, true, land.paint(land.CLOTH))
	var cairns := beside(Map.RIDGE, 23, 6.3, false).map(func(spot): return place(spot.at, spot.heading, 1.0, 0.1))
	for k in 5:
		var wide := 0.78 - 0.12 * k
		model._puff(Vector3(0.07 * sin(k * 2.6), 0.2 + 0.36 * k, 0.07 * cos(k * 2.1)), Vector3(wide, 0.27, wide * 0.9), STONE.darkened(0.08 * (k % 3)), 7)
	model._pole(UP * 1.8, UP * 2.0, 0.3, 0.34, NAVY, 6)
	model._pole(UP * 2.5, UP * 2.75, 0.36, 0.05, NAVY, 6)
	stamp(cairns, false, 0.0, 240.0)
	model._pole(UP * 2.0, UP * 2.5, 0.2, 0.2, MINT, 6)
	stamp(cairns, false, 0.0, 300.0, false, glow())
	# Agujas de roca, separadas del borde del sendero según su tamaño.
	var needles := []
	for s in range(26, int(Map.length_of(Map.RIDGE)) - 20, 9):
		var p := Map.along(Map.RIDGE, s)
		var ahead := (Map.along(Map.RIDGE, s + 1.0) - p).normalized()
		for side in [-1.0, 1.0]:
			var size := dice.randf_range(1.3, 3.0)
			var foot: Vector2 = p + Vector2(ahead.y, -ahead.x) * side * (9.0 + size * 1.7 + dice.randf_range(0.0, 13.0))
			if dice.randf() < 0.25 or Map.zone(foot) != Map.LAND or near_chain(foot, 9.0 + size) or not clear(foot, 13.0, 7.5 + size * 1.7):
				continue
			var turn := Basis(UP, dice.randf() * TAU)
			needles.append(Transform3D(turn * Basis.from_scale(Vector3(size, size * dice.randf_range(1.0, 1.9), size)), Map.world(foot, Map.probe(foot).y)))
	for k in 5:
		var out := Vector3(cos(k * 2.4), 0, sin(k * 2.4)) * (0.0 if k == 0 else 0.66)
		var high := 1.7 - 0.24 * k
		var lean := Vector3(0.16, 0, 0.08) * high
		model._pole(out - UP * 0.8, out + lean * 0.5 + UP * high * 0.55, 0.62 - 0.05 * k, 0.46 - 0.04 * k, Color("a79c8d"), 7)
		model._pole(out + lean * 0.5 + UP * high * 0.55, out + lean + UP * high, 0.46 - 0.04 * k, 0.16, Color("c2b49d"), 7)
	stamp(needles, true, 0.0, 420.0, true, land.paint(land.ROCK))
	# Cordadas de banderines sobre el paso. Lo más bajo queda a unos 6 m del suelo.
	var last := -99
	for s in range(38, int(Map.length_of(Map.RIDGE)) - 28, 6):
		var p := Map.along(Map.RIDGE, s)
		if near_chain(p, 13.0) or s < last + 34:
			continue
		var ahead := (Map.along(Map.RIDGE, s + 1.0) - p).normalized()
		var masts := []
		var level := Map.probe(p).y
		for side in [-1.0, 1.0]:
			var foot: Vector2 = p + Vector2(ahead.y, -ahead.x) * side * 8.4
			if Map.zone(foot) == Map.LAND and clear(foot, 12.0, 7.4):
				masts.append(Map.world(foot, Map.probe(foot).y))
				level = maxf(level, masts[-1].y)
		if masts.size() < 2:
			continue
		last = s
		var tops := []
		for foot: Vector3 in masts:
			var top := Vector3(foot.x, level + 8.2, foot.z)
			tops.append(top)
			model._pole(foot - UP * 0.8, top + UP * 0.3, 0.16, 0.1, WOOD.darkened(0.2), 6)
			model._puff(top + UP * 0.4, Vector3.ONE * 0.24, CORAL, 5)
		_garland(tops[0], tops[1], 1.1, 15)
	if last > 0:
		stamp([Transform3D.IDENTITY], true, 0.0, 420.0)


# Pórticos rojos y faroles en el tramo de cerezos.
func _cherry_road() -> void:
	var gates := []
	var lights := []
	var total := Map.length_of(land.road)
	var last := -99.0
	for s in range(20, int(total) - 20, 3):
		var p := Map.along(land.road, s)
		if p.y < 590.0 or p.y > 812.0 and p.y < 1272.0 or p.y > 1455.0 or Map.spans().any(func(span): return s + 28 > span[0] - 4 and s + 28 < span[1] + 4):
			continue
		var ahead := (Map.along(land.road, s + 1.0) - p).normalized()
		var heading := atan2(ahead.x, ahead.y)
		if s - last > 58.0:
			gates.append(place(p, heading))
			last = s
		elif s % 12 == 0:
			for side in [-1.0, 1.0]:
				var q: Vector2 = p + Vector2(ahead.y, -ahead.x) * side * 8.6
				if Map.zone(q) == Map.LAND:
					lights.append(place(q, heading))
	var red := Color("d92526")
	var ink := Color("381e38")
	for side in [-1.0, 1.0]:
		model._pole(Vector3(8.7 * side, -0.6, 0), Vector3(8.1 * side, 9.6, 0), 0.5, 0.38, red, 9)
		model._pole(Vector3(8.7 * side, -0.6, 0), Vector3(8.66 * side, 1.1, 0), 0.62, 0.58, ink, 9)
		model._pole(Vector3(10.0 * side, 10.1, 0), Vector3(11.7 * side, 10.9, 0), 0.32, 0.16, ink, 6)
	model._pole(Vector3(-10.2, 9.7, 0), Vector3(10.2, 9.7, 0), 0.45, 0.45, red, 8)
	model._pole(Vector3(-10.2, 10.15, 0), Vector3(10.2, 10.15, 0), 0.3, 0.3, ink, 6)
	model._pole(Vector3(-8.4, 7.9, 0), Vector3(8.4, 7.9, 0), 0.27, 0.27, red, 6)
	box(Vector3(0, 8.8, 0), Vector3(1.5, 1.6, 0.4), SAND)
	if not swap("Portico", gates):
		stamp(gates)
	model._pole(-UP * 0.3, UP * 2.2, 0.17, 0.13, ink, 5)
	model._puff(UP * 2.65, Vector3(0.42, 0.52, 0.42), Color("ff8a4a"), 8)
	model._pole(UP * 3.0, UP * 3.4, 0.66, 0.06, ink, 6)
	stamp(lights, false, 0.0, 220.0)


# Geodas al pie de los dos macizos, junto a las bocas de los túneles.
func _crystals() -> void:
	var places := []
	for i in 5:
		for angle_step in 34:
			if i > 1 or rng.randf() < 0.45:
				continue
			var peak: Array = Map.PEAKS[i]
			var ray := Vector2.from_angle(TAU * angle_step / 34.0)
			for k in 30:
				var p: Vector2 = peak[0] + ray * peak[1] * (0.86 + k * 0.012)
				if Map.zone(p) == Map.LAND:
					if clear(p + ray * 2.0, 11.0, 7.5) and Map.bridge_at(p) < 0:
						places.append(place(p + ray * 1.5, rng.randf() * TAU, rng.randf_range(0.6, 1.5), 0.4))
					break
	for k in 7:
		var lean := Vector3(sin(k * 2.1) * 0.75, 2.0 + 1.6 * absf(cos(k * 1.7)), cos(k * 2.1) * 0.75)
		var foot := Vector3(sin(k * 2.1), 0, cos(k * 2.1)) * 0.6
		var tint: Color = [Color("56e8ff"), Color("aa7cff"), Color("5d9bff")][k % 3]
		model._pole(foot, foot + lean * 0.75, 0.42, 0.34, tint, 5)
		model._pole(foot + lean * 0.75, foot + lean, 0.34, 0.0, tint.lightened(0.45), 5)
	stamp(places, true, 0.0, 340.0, false, glow())


# --- Barcos, teleférico y globos -----------------------------------------------

func _fleet() -> void:
	var groups := [[], [], [], []]
	var count := 0
	for i in 900:
		var p := Vector2(rng.randf_range(-600, 660), rng.randf_range(-320, 1820)) if i % 4 else Vector2(rng.randf_range(-330, -90), rng.randf_range(960, 1240))
		if count >= 62 or Map.shore(p) > -46.0:
			continue
		if groups.any(func(group): return group.any(func(t): return Vector2(t.origin.x, -t.origin.z).distance_to(p) < 70.0)):
			continue
		groups[count % 4].append(Transform3D(Basis(UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.9, 1.8)), Map.world(p, Map.SEA_Y)))
		count += 1
	for k in 4:
		model._sailboat(1.0, k)
		var cloth: StandardMaterial3D = model._material.duplicate()
		cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
		if not swap("Velero", groups[k], 900.0):
			stamp(groups[k], true, 0.0, 900.0, false, cloth)


# Dos líneas de cabinas: de la plaza a la sierra nevada y del puerto al volcán.
func _skylift() -> void:
	var towers := []
	for line in [[Vector2(-150, 520), Vector2(-296, 668)], [Vector2(106, 60), Vector2(252, 196)]]:
		var a: Vector2 = line[0]
		var b: Vector2 = line[1]
		var points := PackedVector3Array()
		var count := maxi(3, int(a.distance_to(b) / 38.0))
		for i in count + 1:
			var p := a.lerp(b, float(i) / count)
			# Sin torres en el agua, la lava ni las vías: el cable salva el hueco.
			if i > 0 and i < count and (Map.zone(p) not in [Map.LAND, Map.WALL] or not clear(p, 11.0, 8.0)):
				continue
			var top := 0.0
			for k in range(-4, 5):
				top = maxf(top, Map.probe(p + (b - a) / count * k / 8.0).y)
			points.append(Map.world(p, top + 15.0))
			var foot := Map.probe(p, true).y
			towers.append(Transform3D(Basis(UP, -Map.bearing(a, b)) * Basis.from_scale(Vector3(1, (top + 15.0 - foot) / 10.0, 1)), Map.world(p, foot)))
		for i in points.size() - 1:
			for k in 8:
				var u := k / 8.0
				var v := (k + 1) / 8.0
				model._pole(points[i].lerp(points[i + 1], u) - UP * 6.4 * u * (1.0 - u), points[i].lerp(points[i + 1], v) - UP * 6.4 * v * (1.0 - v), 0.09, 0.09, NAVY, 4)
		cabins.append({"line": points, "nodes": []})
	stamp([Transform3D.IDENTITY], true, 0.0, 0.0, false)
	model._pole(-UP * 0.8, UP * 10.0, 0.75, 0.32, Color("8fa3b3"), 8)
	model._pole(Vector3(-1.7, 10.0, 0), Vector3(1.7, 10.0, 0), 0.2, 0.2, CORAL, 6)
	stamp(towers, true, 0.0, 700.0)
	for k in 2:
		model._pole(Vector3.ZERO, -UP * 1.7, 0.07, 0.07, NAVY, 4)
		box(-UP * 2.9, Vector3(2.2, 2.1, 2.8), [CORAL, Color("ffbd2e")][k])
		box(-UP * 2.65, Vector3(2.26, 0.95, 2.4), Color("a9e6f5"))
		box(-UP * 1.8, Vector3(2.4, 0.18, 3.0), WHITE)
		var mesh: MeshInstance3D = model._finish("Cabin")
		for i in 6:
			var node := MeshInstance3D.new()
			node.mesh = mesh.mesh
			node.material_override = mesh.material_override
			node.layers |= land.Mirror.SCENERY
			land.add_child(node)
			cabins[k].nodes.append(node)
		mesh.free()


func _balloons() -> void:
	balloons = Node3D.new()
	land.add_child(balloons)
	var tints := [CORAL, Color("18c8c0"), Color("ffad21"), Color("8a63d8")]
	var spots := [Vector2(-62, 210), Vector2(58, 150), Vector2(-250, 380), Vector2(-20, 520), Vector2(210, 560), Vector2(96, 700), Vector2(-150, 790), Vector2(60, 905), Vector2(-90, 940), Vector2(260, 60), Vector2(-130, 1070), Vector2(62, 1140), Vector2(-60, 1300), Vector2(140, 1420), Vector2(-30, 1540)]
	var shape := local_mesh("Globo")
	for i in spots.size():
		var p: Vector2 = spots[i]
		if shape:
			var node := MeshInstance3D.new()
			node.mesh = shape
			node.position = Map.world(p, Map.probe(p).y + 26.0 + 17.0 * absf(sin(i * 2.0)))
			node.rotation.y = i * 1.9
			node.scale = Vector3.ONE * (5.6 + 1.6 * sin(i * 1.7))
			node.layers |= land.Mirror.SCENERY
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			balloons.add_child(node)
			continue
		model._balloon(Map.world(p, Map.probe(p).y + 36.0 + 17.0 * absf(sin(i * 2.0))), 5.0 + 1.6 * sin(i * 1.7), tints[i % 4])
	if shape:
		return
	var mesh: MeshInstance3D = model._finish("Balloons")
	mesh.reparent(balloons, false)
	mesh.layers |= land.Mirror.SCENERY
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# Cabinas en ida y vuelta por el cable y balanceo de los globos.
func animate(clock: float) -> void:
	balloons.position.y = sin(clock * 0.6) * 0.9
	for lift in cabins:
		var line: PackedVector3Array = lift.line
		var spans := line.size() - 1
		for i in lift.nodes.size():
			var share := pingpong(clock * 0.012 + float(i) / lift.nodes.size() * 2.0, 1.0) * spans
			var k := mini(int(share), spans - 1)
			var u := share - k
			var node: MeshInstance3D = lift.nodes[i]
			node.position = line[k].lerp(line[k + 1], u) - UP * 6.4 * u * (1.0 - u)
			node.rotation.y = atan2(line[k + 1].x - line[k].x, line[k + 1].z - line[k].z)
