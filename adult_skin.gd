extends Node3D
# El paquete público funciona también sin los recursos locales.
const MODELS := {1: "Brasa", 2: "Cala", 11: "Cobre"}
var skeleton: Skeleton3D
var materials: Array[BaseMaterial3D] = []
var bones := {}
var fox := false

func mount(kind: int) -> bool:
	if not MODELS.has(kind):
		return false
	var path := "res://private_art/%s.glb" % MODELS[kind]
	if not ResourceLoader.exists(path):
		return false
	var packed := load(path) as PackedScene
	if packed == null:
		return false
	var model := packed.instantiate() as Node3D
	add_child(model)
	var rigs := model.find_children("*", "Skeleton3D", true, false)
	if rigs.size() != 1:
		return false
	skeleton = rigs[0]
	for i in skeleton.get_bone_count():
		bones[skeleton.get_bone_name(i)] = i
	fox = kind == 1
	for bone in ["Skull", "Rudder", "ArmL", "ArmR", "HaunchL", "HaunchR", "ShinL", "ShinR"]:
		if not bones.has(bone):
			return false
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var base := mesh.get_active_material(i) as BaseMaterial3D
			if base:
				var own := base.duplicate() as BaseMaterial3D
				if kind == 11:
					own.metallic *= 0.60
					own.albedo_color = Color(1.18, 1.18, 1.18)
				mesh.set_surface_override_material(i, own)
				materials.append(own)
	# El frente del GLB es +Z. Centrar las patas sobre el punto de apoyo del corredor.
	model.rotation.y = PI
	model.scale = Vector3.ONE * (2.62 if kind == 11 else 2.92)
	model.position.z = 0.59 if kind == 2 else 0.22 if fox else 0.0
	hide()
	return true

func fade(alpha: float) -> void:
	for mat in materials:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_HASH if alpha < 1.0 else BaseMaterial3D.TRANSPARENCY_DISABLED
		mat.albedo_color.a = alpha

func ghost(tint: Color) -> void:
	for mat in materials:
		mat.emission_enabled = true
		mat.emission = tint
		mat.emission_energy_multiplier = 0.55

func bend(bone: String, pitch: float, yaw := 0.0, roll := 0.0) -> void:
	if bones.has(bone):
		skeleton.set_bone_pose_rotation(bones[bone], Quaternion.from_euler(Vector3(pitch, yaw, roll)))

func gait(time: float, phase: float, run: float, rush: float, steer: float,
		airborne: bool, boosting: bool, stunned: bool) -> void:
	var breath := sin(time * 3.4)
	var lift := absf(cos(phase)) * run
	var stride := sin(phase) * run
	position.y = lift * 0.075 + 0.009 * (1.0 + breath) * (1.0 - run)
	rotation = Vector3(-rush * (0.055 if fox else 0.16), -0.045 * stride, -0.12 * steer)
	if stunned:
		rotation.z += 0.16 * sin(time * 29.0)
		rotation.x += 0.2
	bend("Skull", rotation.x * 0.68 + 0.04 * breath, 0.16 * steer, 0.03 * stride)
	bend("Rudder", 0.08 * breath + 0.16 * lift, 0.34 * run * sin(phase - 0.72) + 0.26 * steer)
	for tag in ["L", "R"]:
		var side := -1.0 if tag == "L" else 1.0
		var step := stride * side
		var fold := maxf(0.0, side * cos(phase)) * run
		bend("Haunch" + tag, 0.47 if airborne else 0.58 * step - 0.12 * fold)
		bend("Shin" + tag, 0.35 if airborne else 0.43 * fold)
		bend("Arm" + tag, -0.39 if airborne else -0.49 * step)
		if fox:
			bend("Paw" + tag, 0.38 * maxf(0.0, -side * cos(phase)) * run)
			bend("Fan" + tag, 0.0, side * (0.28 if boosting else 0.14 * rush), side * (0.05 * breath + 0.09 * lift))

func travel(mode: String, time: float) -> void:
	var wave := sin(time * 10.0)
	if mode == "air":
		wave *= 1.0 - 0.88 * smoothstep(-0.15, 0.72, sin(time * 3.2))
	rotation.x = -0.13 if fox else -0.44 if mode == "air" else -0.68
	if mode == "water":
		rotation.z += 0.14 * wave
	bend("Skull", 0.63 * rotation.x)
	bend("Rudder", -0.15, wave * 0.46)
	for tag in ["L", "R"]:
		var side := -1.0 if tag == "L" else 1.0
		bend("Haunch" + tag, 0.50 + side * wave * 0.16)
		bend("Shin" + tag, 0.19)
		bend("Arm" + tag, -0.61 + side * wave * (0.68 if mode == "dig" else 0.21))
		if fox:
			bend("Fan" + tag, 0.0, side * 0.17, side * (-0.56 + wave * 0.48))
			bend("Paw" + tag, 0.34)
