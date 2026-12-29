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
const BLEND_SECONDS := 0.2

var skeleton: Skeleton3D
var materials: Array[BaseMaterial3D] = []
var bones := {}
var fox := false
var kind_id := -1
var form := -1
var youth := 0.0
var _growth := 1.0
var _previous_time := -1.0
var _dt := 0.0
var _snap := true
var _air := 0.0
var _daze := 0.0
var _boost := 0.0
var _steer := 0.0
var _travel := {"air": 0.0, "dig": 0.0, "water": 0.0}
var _turn := Vector2.ZERO
var _landing := Vector2.ZERO

# Funciones de movimiento compartidas con el modelo procedural.
# Un reinicio o un corredor que vuelve a pantalla adoptan la pose sin mezcla.
static func is_cut(before: float, now: float) -> bool:
	return before < 0.0 or now < before or now - before > 0.25

static func ramp(value: float, active: bool, dt: float, snap: bool) -> float:
	var target := 1.0 if active else 0.0
	return target if snap else move_toward(value, target, dt / BLEND_SECONDS)

# Muelle subamortiguado: x es el valor e y la velocidad. Los pasos cortos
# mantienen la misma respuesta a 30 y a 120 imágenes por segundo.
static func spring(state: Vector2, target: float, dt: float, snap: bool) -> Vector2:
	if snap:
		return Vector2(target, 0.0)
	var steps := ceili(dt * 120.0 - 0.001)
	for i in steps:
		var h := dt / steps
		state.y += ((target - state.x) * 110.0 - state.y * 10.0) * h
		state.x += state.y * h
	return state

# La bajada dura menos que la recuperación del ala.
static func flap(beat: float) -> float:
	return sin(beat - 0.35 * sin(beat))

static func glide(time: float, offset := 0.0) -> float:
	return smoothstep(-0.15, 0.72, sin(time * 3.2 + offset))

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

func _mix(bone: String, weight: float, pitch: float, yaw := 0.0, roll := 0.0) -> void:
	if bones.has(bone):
		var before := skeleton.get_bone_pose_rotation(bones[bone])
		var target := Quaternion.from_euler(Vector3(pitch, yaw, roll))
		skeleton.set_bone_pose_rotation(bones[bone], before.slerp(target, weight))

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
	_snap = is_cut(_previous_time, time)
	_dt = clampf(time - _previous_time, 0.0, 0.1)
	_previous_time = time
	_air = ramp(_air, airborne, _dt, _snap)
	_daze = ramp(_daze, stunned, _dt, _snap)
	_boost = ramp(_boost, boosting, _dt, _snap)
	_steer = steer if _snap else lerpf(_steer, steer, 1.0 - exp(-14.0 * _dt))
	_turn = spring(_turn, steer, _dt, _snap)
	_landing = spring(_landing, 1.0 if airborne else 0.0, _dt, _snap)
	var air := smoothstep(0.0, 1.0, _air)
	var daze := smoothstep(0.0, 1.0, _daze)
	var breath := sin(time * 3.4)
	var contact := cos(phase)
	var lift := contact * contact * run
	var stride := sin(phase) * run
	# La compensación corresponde a las patas en carrera, no a las recogidas.
	position.y = _ground_height(run, lift, stride) * scale.y * (1.0 - air)
	rotation = Vector3(-rush * (0.055 if fox else 0.16) + 0.2 * daze, -0.045 * stride * (1.0 - air),
		-0.12 * _steer + 0.16 * daze * sin(time * 29.0))
	bend("Skull", rotation.x * 0.68 + (0.04 + 0.026 * youth) * breath, 0.16 * _steer, 0.03 * stride)
	var sway := 0.34 * run * (1.0 - 0.7 * air) * sin(phase - 0.72) + 0.12 * (1.0 - run) * sin(2.4 * time)
	bend("Rudder", 0.08 * breath + 0.16 * lift * (1.0 - air) - 0.04 * _landing.y, sway + 0.26 * _turn.x)
	for tag in ["L", "R"]:
		var side := -1.0 if tag == "L" else 1.0
		var step := stride * side
		var fold := maxf(0.0, side * contact) * run
		bend("Haunch" + tag, lerpf(0.58 * step - 0.12 * fold, 0.47, air))
		bend("Shin" + tag, lerpf(0.43 * fold, 0.35, air))
		var reach := -0.60 * run if kind_id == 11 else 0.0
		bend("Arm" + tag, lerpf(-0.49 * step + reach, -0.39, air))
		if fox:
			bend("Paw" + tag, 0.38 * maxf(0.0, -side * contact) * run * (1.0 - air))
			var sweep := 0.49 * youth + lerpf(0.14 * rush, 0.28, smoothstep(0.0, 1.0, _boost))
			var raised := -0.25 * youth * youth + 0.05 * breath + 0.09 * lift
			# Las alas se abren en el salto y ceden al aterrizar.
			sweep *= 1.0 - 0.45 * air
			raised += 0.16 * air + 0.03 * _landing.y
			bend("Fan" + tag, 0.0, side * sweep, side * raised)

# Llamar después de gait. El modo vacío completa la transición de salida.
func travel(mode: String, time: float) -> void:
	for key: String in _travel:
		_travel[key] = ramp(_travel[key], key == mode, _dt, _snap)
		if _travel[key] > 0.0:
			_blend_travel(key, time, smoothstep(0.0, 1.0, _travel[key]))

func _blend_travel(mode: String, time: float, weight: float) -> void:
	var beat := time * 10.0
	var wave := sin(beat)
	var gliding := 0.0
	var body := Vector3(-0.13 if fox else -0.44 if mode == "air" else -0.68, rotation.y, rotation.z)
	if mode == "air":
		gliding = glide(time)
		wave = flap(beat) * (1.0 - 0.94 * gliding)
		body.z = -0.34 * _steer + 0.04 * gliding * sin(time * 1.7)
	elif mode == "water":
		body.z = -0.42 * _steer + 0.10 * sin(time * 5.0)
	position.y = lerpf(position.y, 0.0, weight)
	rotation = rotation.lerp(body, weight)
	# El GLB mira a +Z. Sus giros en X y Z compensan los del cuerpo con el mismo signo.
	_mix("Skull", weight, 0.63 * body.x, 0.16 * _steer, 0.35 * body.z)
	var sway := 0.46 * sin(beat - 0.9)
	if mode == "air":
		sway = lerpf(0.24, 0.10, gliding) * sin(beat * 0.5 - 0.9)
	_mix("Rudder", weight, -0.15 - 0.04 * _landing.y, sway + 0.32 * _turn.x)
	for tag in ["L", "R"]:
		var side := -1.0 if tag == "L" else 1.0
		_mix("Haunch" + tag, weight, 0.50 + side * wave * 0.16)
		_mix("Shin" + tag, weight, 0.19)
		_mix("Arm" + tag, weight, -0.61 + side * wave * (0.68 if mode == "dig" else 0.21))
		if fox:
			var rising := maxf(0.0, cos(beat)) * (1.0 - gliding)
			_mix("Fan" + tag, weight, 0.0, side * (0.17 - 0.09 * gliding + 0.18 * rising),
				side * (-0.56 + wave * 0.52 + 0.16 * gliding))
			_mix("Paw" + tag, weight, 0.34)
