extends Node
# Perfil de escenas densas: los doce corredores juntos delante de la cámara, con estelas,
# líneas de impulso y HUD. perf.sh denso lo carga como autoload en el ejecutable.
# Cada carga se añade y se retira varias veces en la misma imagen. La diferencia es lo que
# cuesta. Las criaturas son mallas sintéticas con esqueleto y texturas PBR: sirven para
# fijar un presupuesto sin usar los modelos privados.
const STOPS := [0.12, 0.35, 0.6, 0.85] # Fracción de la vuelta: una parada por zona.
const TURNS := 6
const BLOCK := 24
const SKIP := 8
const BONES := 13
# Triángulos por criatura, lado de sus texturas y árboles añadidos.
const LOADS := {
	"control": [0, 0, 0],
	"criaturas 20k, 1K": [20000, 1024, 0],
	"criaturas 50k, 2K": [50000, 2048, 0],
	"criaturas 100k, 2K": [100000, 2048, 0],
	"criaturas 100k, 4K": [100000, 4096, 0],
	"500 árboles": [0, 0, 500],
	"2000 árboles": [0, 0, 2000],
}

var _game: Node
var _nodes := {} # carga -> nodos que se muestran con ella
var _skeletons := {}
var _memory := {}
var _results := {}
var _stop := 0
var _load := 0
var _step := 0
var _last := 0
var _lost := 0
var _block := {}


func _ready() -> void:
	process_priority = 100
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	await get_tree().process_frame
	await get_tree().process_frame
	_game = get_tree().current_scene
	if "folder" in _game:
		_game.folder = ""
	_game.set_physics_process(false)
	_game.set_process_input(false)
	_game.set_process_unhandled_input(false)
	_game.set_process_unhandled_key_input(false)
	_game.effects.set_muted(true)
	_game.restart("racing")
	for id in LOADS:
		var before := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)
		_build(id, LOADS[id])
		await get_tree().process_frame
		_memory[id] = (Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) - before) / 1048576.0
	_place()
	_clear()
	_last = Time.get_ticks_usec()
	set_process(true)


func _build(id: String, setup: Array) -> void:
	_nodes[id] = []
	_skeletons[id] = []
	if setup[0]:
		var mesh := creature(setup[0])
		for i in 12:
			var skeleton := Skeleton3D.new()
			for bone in BONES:
				skeleton.add_bone("b%d" % bone)
				skeleton.set_bone_parent(bone, bone - 1)
				skeleton.set_bone_rest(bone, Transform3D(Basis(), Vector3(0, 0, 0.1 if bone else -0.6)))
			skeleton.reset_bone_poses()
			var body := MeshInstance3D.new()
			body.mesh = mesh
			# Cada especie tiene sus propias texturas.
			body.material_override = _material(setup[1], i)
			skeleton.add_child(body)
			add_child(skeleton)
			body.skeleton = NodePath("..")
			body.skin = skeleton.create_skin_from_rest_transforms()
			_nodes[id].append(skeleton)
			_skeletons[id].append(skeleton)
	if setup[2]:
		var forest := MultiMeshInstance3D.new()
		forest.multimesh = MultiMesh.new()
		forest.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		forest.multimesh.mesh = tree()
		forest.multimesh.instance_count = setup[2]
		add_child(forest)
		_nodes[id].append(forest)


# Cuerpo ovalado con el número de triángulos pedido, repartido entre los huesos.
static func creature(triangles: int) -> ArrayMesh:
	var sides := ceili(sqrt(triangles / 2.0))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = sides
	sphere.rings = sides - 1
	arrays = sphere.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for i in points.size():
		points[i] *= Vector3(0.8, 1.0, 1.3)
		var along := clampf((points[i].z + 0.6) / 1.2, 0.0, 1.0) * (BONES - 1)
		var bone := mini(int(along), BONES - 2)
		bones.append_array([bone, bone + 1, 0, 0])
		weights.append_array([1.0 - (along - bone), along - bone, 0.0, 0.0])
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# Color, normales y rugosidad con mipmaps, sin comprimir: es el peor caso de memoria.
static func _material(side: int, id: int) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	var textures := []
	for k in 3:
		var image := Image.create(side, side, false, Image.FORMAT_RGBA8)
		image.fill(Color(0.5, 0.5, 1.0) if k == 1 else Color.from_hsv(id / 12.0, 0.4, 0.8))
		for n in 64:
			image.fill_rect(Rect2i(n * side / 64, 0, side / 128, side), Color(0.45, 0.55, 1.0) if k == 1 else Color.from_hsv(id / 12.0, 0.7, 0.6))
		image.generate_mipmaps()
		textures.append(ImageTexture.create_from_image(image))
	material.albedo_texture = textures[0]
	material.normal_enabled = true
	material.normal_texture = textures[1]
	material.roughness_texture = textures[2]
	return material


static func tree() -> ArrayMesh:
	var crown := SphereMesh.new()
	crown.radius = 1.4
	crown.height = 3.0
	crown.radial_segments = 16
	crown.rings = 9
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, crown.get_mesh_arrays())
	var leaves := StandardMaterial3D.new()
	leaves.albedo_color = Color("6faf3c")
	mesh.surface_set_material(0, leaves)
	return mesh


# Doce corredores adultos en tres filas, todos delante de la cámara y con impulso.
func _place() -> void:
	var race = _game.race
	var start: float = STOPS[_stop] * _game.Race.LENGTH
	for i in race.racers.size():
		var r: Dictionary = race.racers[i]
		r.stage = 2
		r.speed = 28.0
		r.boost = 1.0
		r.height = 0.0
		r.distance = start + (0.0 if i == 0 else 4.0 + floorf((i - 1) / 4.0) * 5.0)
		r.lane = 0.0 if i == 0 else -4.0 + (i - 1) % 4 * 2.7
		r.travel_left = 0.6
	for id in LOADS:
		for node in _nodes[id]:
			if node is MultiMeshInstance3D:
				var count: int = node.multimesh.instance_count
				for n in count:
					var at: Vector3 = _game.track.pos(start + 8.0 + fmod(n * 7.31, 150.0), (-1.0 if n % 2 else 1.0) * (9.0 + fmod(n * 3.77, 40.0)))
					node.multimesh.set_instance_transform(n, Transform3D(Basis(), at + Vector3.UP * 1.5))


func _show() -> void:
	_game.focused = true
	_game.phase = "racing"
	_game.clock += 1.0 / 60.0
	_game.update_view(0.0)
	_game.rush_mix = 1.0
	_game.impulse_age = 0.15
	var on := _step / BLOCK % 2 == 0
	for id in LOADS:
		var active: bool = on and id == LOADS.keys()[_load]
		for node in _nodes[id]:
			node.visible = active
		if active and not _skeletons[id].is_empty():
			for i in 12:
				var skeleton: Skeleton3D = _skeletons[id][i]
				skeleton.global_transform = _game.actors[i].global_transform.translated(Vector3.UP * 0.5)
				_game.actors[i].hide()
				for bone in BONES:
					skeleton.set_bone_pose_rotation(bone, Quaternion(Vector3.UP, sin(_game.clock * 9.0 + bone) * 0.12))


func _clear() -> void:
	_block = {true: {"ms": [], "gpu": []}, false: {"ms": [], "gpu": []}, "draws": 0, "primitives": 0}


func _process(_delta: float) -> void:
	if _last == 0:
		return
	var now := Time.get_ticks_usec()
	var spent := (now - _last) / 1000.0
	_last = now
	if not DisplayServer.window_is_focused():
		_lost += 1
	if _step > 0 and (_step - 1) % BLOCK >= SKIP:
		var on := (_step - 1) / BLOCK % 2 == 0
		var side: Dictionary = _block[on]
		side.ms.append(spent)
		side.gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
		if on:
			_block.draws = maxi(_block.draws, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
			_block.primitives = maxi(_block.primitives, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	if _step == BLOCK * TURNS:
		_finish_load()
		if _stop == STOPS.size():
			_report()
			_last = 0
			get_tree().quit()
			return
	_show()
	_step += 1


func _finish_load() -> void:
	var id: String = LOADS.keys()[_load]
	if not _results.has(id):
		_results[id] = {"ms": [], "cost": [], "gpu": [], "draws": 0, "primitives": 0}
	var row: Dictionary = _results[id]
	row.ms.append_array(_block[true].ms)
	row.cost.append(_pick(_block[true].ms, 0.5) - _pick(_block[false].ms, 0.5))
	row.gpu.append(_pick(_block[true].gpu, 0.5) - _pick(_block[false].gpu, 0.5))
	row.draws = maxi(row.draws, _block.draws)
	row.primitives = maxi(row.primitives, _block.primitives)
	_clear()
	_step = 0
	_load += 1
	if _load == LOADS.size():
		_load = 0
		_stop += 1
		if _stop < STOPS.size():
			_place()


func _pick(values: Array, portion: float) -> float:
	var sorted := values.duplicate()
	sorted.sort()
	return sorted[int((sorted.size() - 1) * portion)]


func _report() -> void:
	print("\nDenso, %d paradas, 12 corredores adultos juntos. Ventana: %s. GPU: %s." % [STOPS.size(), get_window().size, RenderingServer.get_video_adapter_name()])
	print("Fotogramas sin foco: %d." % _lost)
	print("\n| Carga | Mediana (ms) | p99 (ms) | Añade (ms) | Añade GPU (ms) | Llamadas máx. | Primitivas máx. | Memoria (MB) |")
	print("|---|---|---|---|---|---|---|---|")
	for id in _results:
		var row: Dictionary = _results[id]
		print("| %s | %.2f | %.2f | %.2f | %.2f | %d | %d | %.0f |" % [id, _pick(row.ms, 0.5), _pick(row.ms, 0.99),
			_pick(row.cost, 0.5), _pick(row.gpu, 0.5), row.draws, row.primitives, _memory[id]])
	print("Inicio hasta el segundo fotograma: no se mide.")
