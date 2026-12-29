extends Node3D
# El paquete público funciona también sin los recursos locales.
const MODELS := {1: "Brasa", 2: "Cala", 11: "Cobre"}
# Alturas iniciales medidas en los vértices animados a escala de carrera 0,7.
# Brasa 1,569 m, Cala 1,441 m, Cobre 1,533 m. La escala adulta se conserva.
const SIZES := {
	1: [0.9556, 0.99, 1.0],
	2: [0.817, 0.91, 1.0],
	11: [0.874, 0.935, 1.0],
}
const YOUTH := [1.0, 0.48, 0.0]
const GROWTH_SECONDS := 0.32

var skeleton: Skeleton3D
var materials: Array[BaseMaterial3D] = []
var bones := {}
var fox := false
var kind_id := -1
var form := -1
var youth := 0.0
var _growth := 1.0

func set_form(stage: int, dt: float, moving: bool) -> void:
	if form == stage and _growth >= 1.0:
		return
	# El selector y los reinicios son instantáneos. En carrera crece sobre
	# el mismo esqueleto, sin duplicar la malla ni interrumpir la zancada.
	if form != stage:
		_growth = 0.0 if moving and form >= 0 and stage == form + 1 else 1.0
		form = stage
	_growth = minf(1.0, _growth + dt / GROWTH_SECONDS) if moving else 1.0
	var t := smoothstep(0.0, 1.0, _growth)
	var before := maxi(0, form - 1)
	youth = lerpf(YOUTH[before], YOUTH[form], t)
	var sizes: Array = SIZES[kind_id]
	scale = Vector3.ONE * lerpf(sizes[before], sizes[form], t)
	# Acortar las piernas desde los pivotes de la cadera y los hombros.
	# La tibia hereda esa escala y las patas permanecen en el suelo.
	var shortening := 0.055 if fox else 0.04
	skeleton.set_bone_pose_position(bones.Trunk, Vector3.DOWN * shortening * youth)
	var skull := Vector3(1.4, 1.35, 1.32) if fox else Vector3(1.21, 1.16, 1.15)
	_shape("Skull", skull)
	_shape("Rudder", Vector3(0.82, 0.82, 0.55) if kind_id == 2 else Vector3(0.72, 0.73, 0.59))
	for tag in ["L", "R"]:
		_shape("Haunch" + tag, Vector3(1.08, 1.0 - shortening / 0.24, 1.1))
		if fox:
			_shape("Arm" + tag, Vector3(1.08, 1.0 - shortening / 0.315, 1.1))
			# Las plumas juveniles ganan altura antes de abrirse lateralmente.
			var wing := Vector3.ONE.lerp(Vector3(0.40, 0.43, 0.68), youth)
			wing.y += 0.30 * (4.0 * youth * (1.0 - youth))
			skeleton.set_bone_pose_scale(bones["Fan" + tag], wing)
		elif kind_id == 2:
			_shape("Arm" + tag, Vector3(0.94, 0.61, 0.8))
		else:
			_shape("Arm" + tag, Vector3(0.73, 0.68, 0.73))

func _shape(bone: String, infant: Vector3) -> void:
	skeleton.set_bone_pose_scale(bones[bone], Vector3.ONE.lerp(infant, youth))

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
	kind_id = kind
	fox = kind == 1
	if fox and not bones.has_all(["FanL", "FanR", "PawL", "PawR"]):
		return false
	for bone in ["Trunk", "Skull", "Rudder", "ArmL", "ArmR", "HaunchL", "HaunchR", "ShinL", "ShinR"]:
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
	return not materials.is_empty()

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

# Compensación de apoyo por fase para las patas de longitudes distintas.
# Evita calcular la envolvente de la malla animada en cada fotograma.
func _ground_height(run: float, lift: float, stride: float) -> float:
	if fox:
		return 0.07 * lift + (0.04 + 0.04 * youth) * run + 0.03 * stride
	if kind_id == 11:
		return 0.09 * lift + (0.085 + 0.02 * youth) * run + 0.10 * maxf(0.0, -stride)
	return 0.09 * lift + (0.055 + 0.04 * youth) * run

func gait(time: float, phase: float, run: float, rush: float, steer: float,
		airborne: bool, boosting: bool, stunned: bool) -> void:
	var breath := sin(time * 3.4)
	var contact := cos(phase)
	var lift := contact * contact * run
	var stride := sin(phase) * run
	position.y = _ground_height(run, lift, stride) * scale.y
	rotation = Vector3(-rush * (0.055 if fox else 0.16), -0.045 * stride, -0.12 * steer)
	if stunned:
		rotation.z += 0.16 * sin(time * 29.0)
		rotation.x += 0.2
	bend("Skull", rotation.x * 0.68 + (0.04 + 0.026 * youth) * breath, 0.16 * steer, 0.03 * stride)
	var sway := 0.34 * run * sin(phase - 0.72) + 0.12 * (1.0 - run) * sin(2.4 * time)
	bend("Rudder", 0.08 * breath + 0.16 * lift, sway + 0.26 * steer)
	for tag in ["L", "R"]:
		var side := -1.0 if tag == "L" else 1.0
		var step := stride * side
		var fold := maxf(0.0, side * contact) * run
		bend("Haunch" + tag, 0.47 if airborne else 0.58 * step - 0.12 * fold)
		bend("Shin" + tag, 0.35 if airborne else 0.43 * fold)
		var reach := -0.60 * run if kind_id == 11 else 0.0
		bend("Arm" + tag, -0.39 if airborne else -0.49 * step + reach)
		if fox:
			bend("Paw" + tag, 0.38 * maxf(0.0, -side * contact) * run)
			var sweep := 0.49 * youth + (0.28 if boosting else 0.14 * rush)
			var flap := -0.25 * youth * youth + 0.05 * breath + 0.09 * lift
			bend("Fan" + tag, 0.0, side * sweep, side * flap)

func travel(mode: String, time: float) -> void:
	position.y = 0.0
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
