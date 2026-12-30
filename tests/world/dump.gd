extends "res://tests/harness.gd"
# Vuelca la geometría de la isla para dibujarla sin ventana ni GPU con preview.js:
# godot --headless --audio-driver Dummy --script tests/world/dump.gd
# node tests/world/preview.js build/isla.bin build/
# Cada triángulo son 13 números: tres vértices, color y tipo de material.
const Landscape = preload("res://world/landscape.gd")


func _kind(code: String) -> float:
	for pair in [[Landscape.SEA, 1], [Landscape.WATER, 2], [Landscape.LAVA, 3], [Landscape.GROUND, 4], [Landscape.FALL, 5], [Landscape.Daylight.ASPHALT, 6], [Landscape.TRAIL, 7], [Landscape.ROCK, 8]]:
		if code == pair[0]:
			return pair[1]
	return 9.0 if code.contains("age = fract") else (10.0 if code.contains("sprig") else 0.0)


func run() -> void:
	time_limit = 300.0
	var start := Time.get_ticks_msec()
	var game = load("res://world/world.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	print("escena en %d ms" % (Time.get_ticks_msec() - start))
	var out := FileAccess.open("res://build/isla.bin", FileAccess.WRITE)
	var total := 0
	for node in game.scenery.find_children("*", "GeometryInstance3D", true, false):
		if node == game.scenery.landscape.dome or node is Label3D or not node.is_visible_in_tree():
			continue
		var places := [node.global_transform]
		var mesh: Mesh
		if node is MultiMeshInstance3D:
			mesh = node.multimesh.mesh
			var data: PackedFloat32Array = node.multimesh.buffer
			places = []
			for i in range(0, data.size() - 11, 12):
				places.append(Transform3D(Vector3(data[i], data[i + 4], data[i + 8]), Vector3(data[i + 1], data[i + 5], data[i + 9]), Vector3(data[i + 2], data[i + 6], data[i + 10]), Vector3(data[i + 3], data[i + 7], data[i + 11])))
		elif node is MeshInstance3D:
			mesh = node.mesh
		if not mesh or places.is_empty():
			continue
		var mat: Material = node.material_override if node.material_override else mesh.surface_get_material(0)
		var kind := _kind(mat.shader.code) if mat is ShaderMaterial else 0.0
		var flat: Color = mat.albedo_color if mat is BaseMaterial3D else Color.WHITE
		if flat.a < 0.9 or kind == 10.0:
			continue
		var arrays := mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var tints = arrays[Mesh.ARRAY_COLOR]
		var order = arrays[Mesh.ARRAY_INDEX]
		if order == null or order.is_empty():
			order = PackedInt32Array(range(points.size()))
		var single := PackedFloat32Array()
		for i in range(0, order.size(), 3):
			var tint := flat
			if tints != null and not tints.is_empty():
				tint = (tints[order[i]] + tints[order[i + 1]] + tints[order[i + 2]]) / 3.0
			for k in 3:
				var v := points[order[i + k]]
				single.append_array([v.x, v.y, v.z])
			single.append_array([tint.r, tint.g, tint.b, kind + (0.5 if tint.a > 0.5 else 0.0)])
		out.store_32(single.size() / 13)
		out.store_32(places.size())
		out.store_float(node.visibility_range_begin)
		out.store_float(node.visibility_range_end)
		out.store_buffer(single.to_byte_array())
		for t in places:
			var b: Basis = t.basis
			out.store_buffer(PackedFloat32Array([b.x.x, b.y.x, b.z.x, t.origin.x, b.x.y, b.y.y, b.z.y, t.origin.y, b.x.z, b.y.z, b.z.z, t.origin.z]).to_byte_array())
		total += places.size() * single.size() / 13
	print("%d triángulos" % total)
	out.close()
	# Cámaras del juego en puntos de cada ruta.
	var views := {}
	for item in [["salida", 1, Vector2(0, 24), 0.0, ""], ["puerta", 1, Vector2(-80, 452), -0.7, ""], ["viaducto", 1, Vector2(35, 135), -0.17, ""],
			["plaza", 1, Vector2(-35, 425), -1.15, ""], ["cerezos", 1, Vector2(14, 656), 0.4, ""], ["meta", 1, Vector2(20, 790), -0.2, ""],
			["rio", 2, Vector2(-238, 500), 0.25, ""], ["lava", 1, Vector2(152, 230), 0.7, ""], ["cable", 5, Vector2(0, 0), 0.0, "wire"], ["cielo", 7, Vector2(-120, 380), 0.2, "air"], ["volcan", 7, Vector2(120, 60), 0.75, "air"], ["sendero", 0, Vector2(-260, 310), -0.34, ""], ["vendaval", 0, Vector2(-38, 252), -0.7, ""], ["cornisa", 1, Vector2(11, 798), -0.13, ""], ["mirador", 7, Vector2(-70, 850), 1.9, "air"], ["encuentro", 2, Vector2(94, 388), 0.0, ""],
			["bajada", 1, Vector2(4, 902), 0.2, ""], ["bahia", 1, Vector2(-34, 1046), -0.62, ""], ["arcos", 2, Vector2(-24, 1060), -0.35, ""], ["grieta", 1, Vector2(50, 1050), 0.2, ""],
			["colmillo", 1, Vector2(10, 1255), 1.1, ""], ["cerezos_cabo", 1, Vector2(98, 1342), 0.4, ""], ["llegada", 1, Vector2(48, 1460), -0.85, ""], ["rio_cabo", 2, Vector2(-91, 1330), 0.0, ""], ["cielo_cabo", 7, Vector2(30, 950), 0.0, "air"]]:
		game.selected = item[1]
		game.restart("racing")
		var hero: Dictionary = game.race.racers[0]
		hero.merge({"pos": item[2], "heading": item[3], "speed": 24.0, "y": Map.probe(item[2]).y, "mode": item[4]}, true)
		if item[4] == "wire":
			var at := Map.wire_point(0, 190.0)
			hero.merge({"wire": 0, "along": 190.0, "pos": Vector2(at.x, at.z), "y": at.y}, true)
		elif item[4] == "air":
			hero.y = 62.0
		game.update_view(0.0)
		var c: Transform3D = game.camera.global_transform
		views[item[0]] = {"o": [c.origin.x, c.origin.y, c.origin.z], "x": [c.basis.x.x, c.basis.x.y, c.basis.x.z], "y": [c.basis.y.x, c.basis.y.y, c.basis.y.z], "z": [c.basis.z.x, c.basis.z.y, c.basis.z.z], "fov": game.camera.fov, "hero": [hero.pos.x, hero.y, -hero.pos.y]}
	var file := FileAccess.open("res://build/isla.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(views))
	file.close()
	check(total > 100000, "geometría volcada")
	game.queue_free()
	await create_timer(0.2).timeout


const Map = preload("res://world/map.gd")
