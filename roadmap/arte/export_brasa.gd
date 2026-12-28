extends SceneTree
# Exporta referencias estáticas para modelado. No sustituye a Runner ni exporta su script.
const Runner = preload("res://runner.gd")

func _initialize():
	export_all.call_deferred()

func export_all():
	var path := ProjectSettings.globalize_path("res://build/brasa/")
	if DirAccess.make_dir_recursive_absolute(path) != OK:
		quit(1)
		return
	for stage in 3:
		var actor = Runner.new()
		root.add_child(actor)
		actor.build(1)
		actor.pose(0.0, 0.0, false, 0.0, stage, false, false)
		var model := Node3D.new()
		model.name = "Brasa_%d" % (stage + 1)
		var names := {actor._rig: "Cuerpo", actor._head: "Cabeza", actor._crown: "Corona",
			actor._tail: "Cola", actor._ribbon: "Bufanda", actor._tip: "Punta"}
		for i in 2:
			var side := "_L" if i == 0 else "_R"
			names[actor._ears[i]] = "Oreja" + side
			names[actor._arms[i]] = "Brazo" + side
			names[actor._hips[i]] = "Pierna" + side
			names[actor._knees[i]] = "Pie" + side
			names[actor._wings[i]] = "Ala" + side
		copy_parts(actor, model, names)
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var file := path.path_join(model.name + ".glb")
		var result := doc.append_from_scene(model, state)
		if result == OK:
			result = doc.write_to_filesystem(state, file)
		model.free()
		actor.free()
		if result != OK:
			push_error("No se pudo exportar " + file)
			quit(1)
			return
		print("GLB ", file)
	quit()

func copy_parts(src: Node3D, dst: Node3D, names: Dictionary):
	for child in src.get_children():
		if not child.visible:
			continue
		var copy: Node3D
		if child is MeshInstance3D:
			copy = MeshInstance3D.new()
			# Godot usa colores de vértice sRGB en Runner. glTF espera valores lineales.
			var arrays = child.mesh.surface_get_arrays(0)
			var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
			for i in colors.size():
				colors[i] = colors[i].srgb_to_linear()
			arrays[Mesh.ARRAY_COLOR] = colors
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var material = child.mesh.surface_get_material(0).duplicate()
			material.vertex_color_is_srgb = false
			mesh.surface_set_material(0, material)
			copy.mesh = mesh
			copy.name = dst.name + "_malla"
		else:
			copy = Node3D.new()
			copy.name = names[child]
		copy.transform = child.transform
		dst.add_child(copy)
		copy_parts(child, copy, names)
