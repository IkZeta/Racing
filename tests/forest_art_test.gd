extends "res://tests/harness.gd"
# T074: el decorado del bosque se anima en la GPU, respeta un presupuesto fijo
# y deja libres la calzada y el puente hasta el techo de vuelo.

const Race = preload("res://race.gd")
const Track = preload("res://track.gd")
const Mobility = preload("res://mobility.gd")
const CherryArt = preload("res://cherry_art.gd")
# Margen lateral para el cuerpo y el vaivén, y altura del cuerpo sobre el techo.
const SIDE := 0.6
const BODY := 2.5
# Triángulos máximos de cada malla nueva.
const BUDGET := {"TablasDelPuente": 600, "Guirnaldas": 4000, "LuzMoteada": 200,
	"HacesDeLuz": 30, "RafagasDePetalos": 900}
const ANIMATED := ["Guirnaldas", "LuzMoteada", "RafagasDePetalos", "SenderoFlorido", "TablasDelPuente"]


func run() -> void:
	var track = Track.new()
	track.build()
	check_budget(track)
	check_shaders(track)
	check_clearance(track)
	check_flags(track)
	check_road_light(track)
	check_repeatable(track)
	track.free()


func arrays(track, label: String) -> Array:
	return track.get_node(label).mesh.surface_get_arrays(0)


func check_budget(track) -> void:
	for label in BUDGET:
		var node: MeshInstance3D = track.get_node_or_null(label)
		check(node != null, "existe " + label)
		if node == null:
			continue
		var count: int = arrays(track, label)[Mesh.ARRAY_VERTEX].size() / 3
		print("%s: %d triángulos" % [label, count])
		check(count > 0 and count <= BUDGET[label], "%s dentro del presupuesto (%d)" % [label, count])
		check(node.mesh.get_surface_count() == 1, label + " usa una sola superficie")
		if label != "TablasDelPuente":
			check(node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, label + " no entra en el mapa de sombras")


func check_shaders(track) -> void:
	for label in ANIMATED:
		var mat: ShaderMaterial = track.get_node(label).material_override
		check(mat.shader.code.contains("TIME"), label + " se anima en el shader")
	for label in ["SenderoFlorido", "TablasDelPuente", "LuzMoteada"]:
		var mat: ShaderMaterial = track.get_node(label).material_override
		check(mat.shader.code.contains("dapple(pattern") and mat.get_shader_parameter("pattern") == track._pattern,
			label + " comparte la luz moteada y su textura")
	var wind: Vector3 = track.get_node("RafagasDePetalos").material_override.get_shader_parameter("wind")
	check(is_equal_approx(wind.length(), 1.0), "viento normalizado")


# Distancia, carril y altura sobre la superficie de un punto del decorado.
func locate(track, p: Vector3) -> Vector3:
	var flat := p
	var s := 0.0
	# Refina la proyección a la altura de la pista.
	for i in 3:
		s = track._path.get_closest_offset(flat) * Race.LENGTH / track._path.get_baked_length()
		flat.y = track.pos(s).y
	var lane: float = (p - track.pos(s)).dot(track._right(s))
	return Vector3(s, lane, p.y - track.floor_pos(s, lane).y)


func on_route(s: float, lane: float) -> bool:
	if lane < Race.left_edge(s) - SIDE or lane > Race.EDGE + SIDE:
		return false
	var gap := 3.65 * Race.branch_island(s) - SIDE
	return gap <= 0.0 or absf(lane + 9.0) >= gap


func check_clearance(track) -> void:
	check(on_route(288, 0) and on_route(288, -17) and not on_route(288, -9) and not on_route(288, -23), "los dos caminos se distinguen")
	var ceiling: float = Mobility.AIR_LIMIT[2] + BODY
	for label in ["Guirnaldas", "HacesDeLuz"]:
		var lowest := INF
		var blocked := 0
		var points: PackedVector3Array = arrays(track, label)[Mesh.ARRAY_VERTEX]
		for i in range(0, points.size(), 3):
			# Los centros de las caras completan la muestra de los vértices.
			for p in [points[i], points[i+1], points[i+2], (points[i] + points[i+1] + points[i+2]) / 3.0]:
				var at := locate(track, p)
				if on_route(at.x, at.y):
					lowest = minf(lowest, at.z)
					if at.z < ceiling:
						blocked += 1
						if blocked == 1:
							print("%s bajo en s %.1f, carril %.2f, altura %.2f" % [label, at.x, at.y, at.z])
		print("%s: altura libre %.2f m" % [label, lowest])
		check(blocked == 0, "%s deja libres los caminos (%d puntos bajos)" % [label, blocked])


func check_flags(track) -> void:
	var data := arrays(track, "Guirnaldas")
	var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	check(uv.size() == data[Mesh.ARRAY_VERTEX].size(), "peso de viento en cada vértice")
	var tips := 0
	var fixed := 0
	for value in uv:
		tips += int(value.x > 0.99)
		fixed += int(value.x == 0.0)
	print("Banderines: %d" % tips)
	check(tips == CherryArt.FESTOONS.size() * 32 + 80, "un extremo libre por banderín (%d)" % tips)
	check(fixed > uv.size() / 2.0, "cuerdas y mástiles inmóviles")


func check_road_light(track) -> void:
	var data := arrays(track, "LuzMoteada")
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	for p in points:
		var at := locate(track, p)
		check(at.z > 0.02 and at.z < 0.04, "la luz queda entre las marcas y las sombras de contacto")
		check(at.x >= 203.0 and at.x <= 375.0, "la luz se limita al bosque")
	var tints: PackedColorArray = data[Mesh.ARRAY_COLOR]
	check(tints[0].r < 0.05 and tints[-1].r < 0.05, "la luz entra y sale gradualmente")


func check_repeatable(track) -> void:
	var other = Track.new()
	other.build()
	for label in BUDGET:
		check(arrays(track, label)[Mesh.ARRAY_VERTEX] == arrays(other, label)[Mesh.ARRAY_VERTEX], label + " es repetible")
	other.free()
