extends "res://tests/harness.gd"
# Costa del faro: flota, estelas y rompientes sin invadir carriles ni aros.

const Race = preload("res://race.gd")
const Track = preload("res://track.gd")
const Coast = preload("res://coast_art.gd")
# Máximo de triángulos por malla.
const BUDGET := {"Veleros": 9000, "Estelas": 1000, "Rompientes": 1500}


func run() -> void:
	var track = Track.new()
	root.add_child(track)
	track.build()
	for label in BUDGET:
		check_mesh(track, label)
	check_fleet(track)
	check_foam(track)
	track.free()


func vertices(track, label: String) -> PackedVector3Array:
	return track.get_node(label).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]


func check_mesh(track, label: String) -> void:
	var node: MeshInstance3D = track.get_node(label)
	var arrays: Array = node.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var count := floori(points.size() / 3.0)
	print("%s: %d triángulos" % [label, count])
	check(count > 0 and count <= BUDGET[label], label + ": presupuesto de triángulos")
	check(uv.size() == points.size(), label + ": UV por vértice")
	check(node.mesh.get_surface_count() == 1, label + ": una sola superficie")
	check(node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, label + ": sin sombras")
	check("TIME" in node.material_override.shader.code, label + ": animación en el shader")
	var valid := true
	for i in points.size():
		valid = valid and points[i].is_finite() and uv[i].is_finite()
	check(valid, label + ": geometría finita")


func check_fleet(track) -> void:
	var scenery := [vertices(track, "Lagoon"), vertices(track, "Farallones")]
	var near := 0
	var far := 0
	for i in Coast.FLEET.size():
		var boat: Vector4 = Coast.FLEET[i]
		var at: Vector3 = Coast._boat_pos(track, boat)
		var road: Vector3 = track._path.get_closest_point(at)
		var gap := Vector2(at.x - road.x, at.z - road.z).length()
		near += int(gap < 70.0)
		far += int(gap > 100.0)
		check(gap > Race.BAY_EDGE + 18.0, "velero %d fuera de la zona de carrera: %.1f m" % [i, gap])
		var free := INF
		for source in scenery:
			for p in source:
				if p.y > -8.4:
					free = minf(free, Vector2(p.x - at.x, p.z - at.z).length())
		# Radio mayor que media eslora para dejar sitio al balanceo.
		check(free > 7.0 * boat.z, "velero %d separado del decorado: %.1f m" % [i, free])
		for j in i:
			var other: Vector3 = Coast._boat_pos(track, Coast.FLEET[j])
			check(at.distance_to(other) > 16.0, "veleros %d y %d separados" % [i, j])
	check(near >= 3 and far >= 3, "planos cercanos y lejanos (%d y %d)" % [near, far])


func check_foam(track) -> void:
	var channel := 0
	for p in vertices(track, "Rompientes"):
		# El mar abierto queda por debajo de cualquier punto del canal.
		if p.y < -8.3:
			continue
		channel += 1
		var place: Vector2 = Coast._locate(track, p)
		check(place.y - Race.right_edge(place.x) > 1.0, "espuma fuera de los carriles en %.1f" % place.x)
		var level: float = track.sea_pos(place.x, 0).y
		check(absf(p.y - level - 0.06) < 0.05, "la espuma sigue la rampa en %.1f" % place.x)
	print("Espuma del canal: %d vértices" % channel)
	check(channel > 100, "espuma en las rocas del canal")
	for gate in Race.SKY_GATES:
		var middle: Vector3 = track.floor_pos(gate.x, gate.y) + Vector3.UP * gate.z
		for label in BUDGET:
			var free := INF
			for p in vertices(track, label):
				free = minf(free, p.distance_to(middle))
			check(free > 4.0, "%s deja libre el aro de %d" % [label, gate.x])
