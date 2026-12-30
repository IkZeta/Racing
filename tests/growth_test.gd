extends "res://tests/harness.gd"

const Runner = preload("res://runner.gd")
# Escala con la que se midieron las alturas de referencia.
const SCALE := 0.7
# Alturas en metros de las crías a tiempo cero en e38e196, incluida la escala de carrera.
const BASE := [1.597, 1.569, 1.441, 1.590, 1.548, 1.582, 1.410, 1.410, 1.410, 1.509, 1.510, 1.533]


# Medir los vértices visibles en el mundo evita inflar los límites al girar las piezas.
func limits(part: Node3D) -> Vector2:
	var bottom := INF
	var top := -INF
	for model in part.find_children("*", "MeshInstance3D", true, false):
		if not model.is_visible_in_tree():
			continue
		var world: Transform3D = model.global_transform
		for surface in model.mesh.get_surface_count():
			for vertex in model.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
				var y: float = (world * vertex).y
				bottom = minf(bottom, y)
				top = maxf(top, y)
	return Vector2(bottom, top)


func run() -> void:
	for kind in 12:
		var actor := Runner.new()
		root.add_child(actor)
		actor.build(kind)
		if actor._adult:
			# Con los GLB locales, medir también aquí el modelo procedural.
			actor._adult.free()
			actor._adult = null
			actor._rig.show()
		actor.scale = Vector3.ONE * SCALE
		var parts := actor.find_children("*", "", true, false)
		var initial := Vector2.ZERO
		var previous := 0.0
		var initial_proportion := 0.0
		for stage in [0, 1, 2, 0]:
			var label := "Corredor %d, forma %d: " % [kind, stage + 1]
			actor.pose(0.0, 0.0, false, 0.0, stage, false, false)
			var bounds := limits(actor)
			var height := bounds.y - bounds.x
			# La cadera sube en relación con la cabeza. Un escalado uniforme no basta.
			var proportion := actor._hips[0].global_position.y / actor._head.global_basis.y.length()
			check(actor.find_children("*", "", true, false) == parts, label + "reutiliza los nodos")
			for foot in actor._knees:
				check(absf(limits(foot).x) <= 0.03, label + "el pie toca el suelo")
			if previous == 0.0:
				initial = bounds
				initial_proportion = proportion
				check(absf(height - BASE[kind]) < 0.002, label + "conserva la altura original")
			elif stage == 0:
				check(bounds.is_equal_approx(initial) and is_equal_approx(proportion, initial_proportion),
					label + "recupera la cría")
			else:
				check(proportion > initial_proportion * 1.01, label + "crecen las patas respecto a la cabeza")
				var ratio := height / (initial.y - initial.x)
				check(height > previous and ratio >= 1.04 and ratio <= 1.36,
					label + "crecimiento moderado y progresivo (×%.3f)" % ratio)
			previous = height
		actor.free()
