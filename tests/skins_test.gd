extends "res://tests/harness.gd"

const Runner = preload("res://runner.gd")
const RunnerSkin = preload("res://adult_skin.gd")
const HEIGHTS := {1: 1.569, 2: 1.441, 11: 1.533}

# Probar proporciones y transición también en CI, sin distribuir los GLB.
func skeleton_for(kind: int) -> RunnerSkin:
	var skin := RunnerSkin.new()
	skin.kind_id = kind
	skin.fox = kind == 1
	skin.skeleton = Skeleton3D.new()
	skin.add_child(skin.skeleton)
	root.add_child(skin)
	for bone in ["Trunk", "Skull", "Rudder", "ArmL", "ArmR", "HaunchL", "HaunchR", "ShinL",
			"ShinR", "FanL", "FanR", "PawL", "PawR"]:
		skin.bones[bone] = skin.skeleton.add_bone(bone)
	return skin


func proportions(kind: int) -> void:
	var skin = skeleton_for(kind)
	var bone: int = skin.bones.Skull
	skin.set_form(0, 0.0, false)
	var initial: Vector3 = skin.skeleton.get_bone_pose_scale(bone)
	var size: Vector3 = skin.scale
	check(initial.x > 1.0 and skin.skeleton.get_bone_pose_scale(skin.bones.HaunchL).y < 1.0,
		"cabeza grande y patas cortas en cría")
	for stage in [1, 2]:
		var start: float = skin.youth
		skin.set_form(stage, 0.08, true)
		check(skin.youth < start and skin.youth > RunnerSkin.YOUTH[stage], "transición en curso")
		for i in 4:
			skin.set_form(stage, 0.08, true)
		check(is_equal_approx(skin.youth, RunnerSkin.YOUTH[stage]), "se completa la transición")
		check(skin.scale.x > size.x, "crecimiento de la silueta")
		size = skin.scale
	check(skin.scale == Vector3.ONE and skin.skeleton.get_bone_pose_scale(bone) == Vector3.ONE,
		"adulto sin cambios de escala")
	skin.set_form(0, 0.0, false)
	check(skin.skeleton.get_bone_pose_scale(bone) == initial, "reinicio sin deformación acumulativa")
	skin.free()


func run() -> void:
	for kind in HEIGHTS:
		proportions(kind)
		var actor := Runner.new()
		root.add_child(actor)
		actor.build(kind)
		actor.scale = Vector3.ONE * 0.7
		var local := ResourceLoader.exists("res://private_art/%s.glb" % RunnerSkin.MODELS[kind])
		check((actor._adult != null) == local, "selección automática del modelo")
		var last_height := 0.0
		for stage in 3:
			actor.pose(0.0, 0.0, false, 0.0, stage, false, false)
			check(actor._rig.visible != local, "solo una representación visible")
			if not local or not actor._adult:
				continue
			check(actor._adult.visible and actor._adult.form == stage, "GLB en cada etapa")
			if DisplayServer.get_name() == "headless":
				continue
			await RenderingServer.frame_post_draw
			var mesh: MeshInstance3D = actor._adult.find_children("*", "MeshInstance3D", true, false)[0]
			var bounds := mesh.global_transform * mesh.bake_mesh_from_current_skeleton_pose().get_aabb()
			check(absf(bounds.position.y) < 0.03 and bounds.size.y > last_height, "apoyo y crecimiento")
			if stage == 0:
				check(absf(bounds.size.y - HEIGHTS[kind]) < 0.002, "altura inicial")
			last_height = bounds.size.y
		actor.free()
