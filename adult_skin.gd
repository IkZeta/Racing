extends Node3D
# Modelos opcionales de private_art/, uno por etapa. El paquete público funciona
# sin ellos con las criaturas procedurales de runner.gd.
const MODELS := ["Nilo", "Brasa", "Cala", "Ocaso", "Brote", "Chispa", "Coral", "Nube",
	"Risco", "Sombra", "Loto", "Cobre"]
const BONES := ["Trunk", "Skull", "Rudder", "ArmL", "ArmR", "HaunchL", "HaunchR", "ShinL", "ShinR"]
# Los GLB miden 1 de alto, con el apoyo en el origen y el frente hacia +Z.
const SIZES: Array[float] = [2.1, 2.5, 2.92]
const TRAVELS := ["air", "water", "dig"]
const GROWTH_SECONDS := 0.32
const BLEND_SECONDS := 0.2
# Talón y punta del pie respecto al tobillo, en las unidades del GLB.
const HEEL := -0.04
const TOE := 0.12
# Apertura estimada del brazo en reposo, desde la vertical, en cada etapa.
const ARM_REST: Array[float] = [1.12, 0.97, 0.72]

var skeleton: Skeleton3D
var materials: Array[BaseMaterial3D] = []
var bones := {}
var form := -1
var species := 0
var _forms: Array[Node3D] = []
var _rigs: Array[Skeleton3D] = []
var _tables: Array[Dictionary] = []
var _hip := 0.0
var _knee := 0.0
var _winged := false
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

static func path(kind: int, stage: int) -> String:
	return "res://private_art/%s%d.glb" % [MODELS[kind], stage]

func mount(kind: int) -> bool:
	species = kind
	for stage in 3:
		if not ResourceLoader.exists(path(kind, stage)):
			return false
	for stage in 3:
		var packed := load(path(kind, stage)) as PackedScene
		if packed == null or not add_form(packed.instantiate() as Node3D):
			return false
	return not materials.is_empty()

func add_form(model: Node3D) -> bool:
	add_child(model)
	var rigs := model.find_children("*", "Skeleton3D", true, false)
	if rigs.size() != 1:
		return false
	var rig: Skeleton3D = rigs[0]
	var table := {}
	for i in rig.get_bone_count():
		table[rig.get_bone_name(i)] = i
	if not table.has_all(BONES):
		return false
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var base := mesh.get_active_material(i) as BaseMaterial3D
			if base:
				var own := base.duplicate() as BaseMaterial3D
				own.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
				mesh.set_surface_override_material(i, own)
				materials.append(own)
	model.rotation.y = PI
	model.scale = Vector3.ONE * SIZES[_forms.size()]
	model.visible = false
	_forms.append(model)
	_rigs.append(rig)
	_tables.append(table)
	return true

func set_form(stage: int, dt: float, moving: bool) -> void:
	if form == stage and _growth >= 1.0:
		return
	# El selector y los reinicios son instantáneos. En carrera la forma nueva
	# parte del tamaño anterior, lo rebasa un poco y se asienta.
	if form != stage:
		_growth = 0.0 if moving and form >= 0 and stage == form + 1 else 1.0
		form = stage
		for i in 3:
			_forms[i].visible = i == stage
		skeleton = _rigs[stage]
		bones = _tables[stage]
		_hip = skeleton.get_bone_global_rest(bones.HaunchL).origin.y
		_knee = skeleton.get_bone_global_rest(bones.ShinL).origin.y
		_winged = bones.has("FanL") and bones.has("FanR")
	_growth = minf(1.0, _growth + dt / GROWTH_SECONDS) if moving else 1.0
	var from: float = SIZES[maxi(0, form - 1)] / SIZES[form]
	scale = Vector3.ONE * (lerpf(from, 1.0, smoothstep(0.0, 1.0, _growth)) + 0.10 * sin(PI * _growth) * float(_growth < 1.0))


func _mix(bone: String, weight: float, pitch: float, yaw := 0.0, roll := 0.0) -> void:
	if not bones.has(bone):
		return
	var target := Quaternion.from_euler(Vector3(pitch, yaw, roll))
	if weight < 1.0:
		target = skeleton.get_bone_pose_rotation(bones[bone]).slerp(target, weight)
	skeleton.set_bone_pose_rotation(bones[bone], target)

func bend(bone: String, pitch: float, yaw := 0.0, roll := 0.0) -> void:
	_mix(bone, 1.0, pitch, yaw, roll)

# Giro añadido a la pose actual, en los ejes del corredor. El GLB mira hacia
# el lado opuesto, por lo que se invierten el cabeceo y el alabeo.
func nudge(bone: String, turn: Vector3) -> void:
	if bones.has(bone):
		var now := skeleton.get_bone_pose_rotation(bones[bone])
		skeleton.set_bone_pose_rotation(bones[bone], now * Quaternion.from_euler(Vector3(-turn.x, turn.y, -turn.z)))

# Altura de la suela más baja, a partir de la cadera, la rodilla y el pie.
# Evita calcular la envolvente de la malla animada en cada fotograma.
func _lowest_sole() -> float:
	var low := INF
	for tag in ["L", "R"]:
		var thigh := skeleton.get_bone_pose_rotation(bones["Haunch" + tag])
		var shin := thigh * skeleton.get_bone_pose_rotation(bones["Shin" + tag])
		var knee := Vector3.UP * _hip + thigh * (Vector3.UP * (_knee - _hip))
		for reach: float in [HEEL, TOE]:
			var sole := knee + shin * Vector3(0, -_knee, reach)
			# El modelo está girado media vuelta respecto a este nodo.
			low = minf(low, (basis * Vector3(-sole.x, sole.y, -sole.z)).y)
	return low * SIZES[form]

# Un ciclo empieza con el talón adelantado. Tras el apoyo, el talón sube
# antes de que la rodilla pase por delante. Ángulos de muslo y pantorrilla.
const STRIDE := [
	Vector2(0.78, 0.18), Vector2(0.48, 0.58), Vector2(-0.15, 0.30),
	Vector2(-0.70, 0.19), Vector2(-0.84, 0.65), Vector2(-0.43, 1.28),
	Vector2(0.34, 1.48), Vector2(0.94, 1.15), Vector2(1.05, 0.54), Vector2(0.89, 0.16),
]


static func step_pose(phase: float, side: float) -> Vector2:
	var s := fposmod(phase / TAU + (0.5 if side > 0 else 0.0), 1.0) * STRIDE.size()
	var key := floori(s)
	var n := STRIDE.size()
	return STRIDE[key].cubic_interpolate(STRIDE[(key + 1) % n], STRIDE[key - 1], STRIDE[(key + 2) % n], s - key)


static func suspension(phase: float) -> float:
	# Los dos pies solo abandonan el suelo entre el despegue y el otro apoyo.
	return smoothstep(0.36, 1.0, -cos(phase * 2.0 + 1.10))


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
	var boost := smoothstep(0.0, 1.0, _boost)
	var breath := sin(time * 3.4)
	var ground := run * (1.0 - air)
	var stride := cos(phase + 0.3) * ground
	var lift := suspension(phase) * ground
	var land := clampf(-_landing.x * 2.0, 0.0, 0.42) * (1.0 - air)
	var heavy := species in [4, 6, 8, 11]
	var reach := (1.07 - 0.06 * form) * (0.88 if heavy else 1.0)
	var lean := -rush * (0.36 if heavy else 0.27) - 0.13 * boost
	rotation = Vector3(lerpf(lean + 0.07 * lift - 0.19 * land, -0.12, air) + 0.2 * daze,
		-0.18 * stride, -0.26 * _steer + 0.09 * stride + 0.16 * daze * sin(time * 29.0))
	# Cabeza estable mientras el torso acompaña el brazo contrario a la zancada.
	bend("Skull", 0.75 * rotation.x + 0.035 * breath, 0.13 * stride - 0.27 * _steer, -0.65 * rotation.z)
	bend("Trunk", 0.0, 0.055 * stride)
	var sway := 0.48 * ground * cos(phase - 0.86) + 0.18 * (1.0 - run) * sin(2.4 * time)
	bend("Rudder", 0.10 * breath + 0.19 * rush + 0.18 * lift - 0.04 * _landing.y, sway + 0.46 * _turn.x)
	var drop: float = lerpf([0.95, 0.80, 0.55][form], [0.75, 0.42, 0.34][form], run)
	for tag in ["L", "R"]:
		var side := -1.0 if tag == "L" else 1.0
		var leg := step_pose(phase, side) * run
		var thigh := leg.x * reach + 0.19 * rush + 0.45 * land
		bend("Haunch" + tag, lerpf(-thigh, -0.54 + side * 0.57, air))
		bend("Shin" + tag, lerpf(leg.y + land, 0.94 + side * 0.22, air))
		var pump := -side * cos(phase - 0.04) * run
		bend("Arm" + tag, lerpf(pump * (0.94 + rush * 0.25) + 0.38 * boost, 0.35, air),
			side * 0.26 * pump, -side * lerpf(drop * (1.0 - 0.6 * boost), -0.15, air))
		if _winged:
			# Plegadas al correr. Se abren en el salto y ceden al aterrizar.
			var sweep := (0.35 + 0.30 * rush + 0.15 * boost) * (1.0 - 0.8 * air)
			bend("Fan" + tag, 0.0, side * sweep, side * (0.05 * breath + 0.16 * lift
				+ 0.25 * air + 0.03 * _landing.y))
	var hop := 0.095 * lift
	position = Vector3.UP * lerpf(hop - _lowest_sole(), 0.0, air)
	position.x = 0.072 * stride + 0.042 * _turn.x
	position.z = 0.34 * rotation.x * -1.0 * (1.0 - air)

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
	var body := Vector3(-1.05, rotation.y, rotation.z)
	if mode == "air":
		gliding = glide(time)
		wave = flap(beat) * (1.0 - 0.94 * gliding)
		body.x += 0.13 * sin(beat - 0.8) * (1.0 - gliding)
		body.z = -0.50 * _steer + 0.04 * gliding * sin(time * 1.7)
	elif mode == "water":
		body.x = -0.82
		body.z = -0.64 * _steer + 0.10 * sin(time * 5.0)
	rotation = rotation.lerp(body, weight)
	# Tumbar el cuerpo alrededor de la cadera, no de los pies.
	var pivot := Vector3.UP * _hip * SIZES[form] * scale.y
	var lift: float = {"air": -0.35, "water": -0.55, "dig": -0.1}[mode]
	var at := pivot - Basis.from_euler(rotation) * pivot + Vector3.UP * (lift - 0.21 * sin(beat - 0.8) * (1.0 - gliding) * float(mode == "air"))
	position = position.lerp(at, weight)
	_mix("Skull", weight, 0.78 * body.x, -0.2 * _steer, 0.35 * body.z)
	_mix("Trunk", weight, 0.0, 0.22 * wave if mode == "water" else (0.17 * wave if mode == "dig" else 0.0))
	var sway := 0.46 * sin(beat - 0.9)
	if mode == "air":
		sway = lerpf(0.24, 0.10, gliding) * sin(beat * 0.5 - 0.9)
	_mix("Rudder", weight, -0.6 - 0.04 * _landing.y, sway + 0.32 * _turn.x)
	for tag in ["L", "R"]:
		var side := -1.0 if tag == "L" else 1.0
		var kick := side * wave * (0.08 if mode == "air" else 0.38)
		_mix("Haunch" + tag, weight, 0.22 + kick)
		_mix("Shin" + tag, weight, 0.30 - 0.5 * kick)
		match mode:
			"dig":
				_mix("Arm" + tag, weight, -1.42 + side * wave * 0.78, 0.0, -side * 0.5)
			"water":
				# Un brazo roza el agua y el otro equilibra.
				_mix("Arm" + tag, weight, 0.25 * wave * side, 0.0, side * (0.10 - 0.3 * side * _steer))
			"air":
				_mix("Arm" + tag, weight, 0.55, 0.0, -side * 0.55)
		if _winged:
			var rising := maxf(0.0, cos(beat)) * (1.0 - gliding)
			_mix("Fan" + tag, weight, 0.0, side * (0.14 - 0.10 * gliding + 0.41 * rising),
				side * (0.22 + wave * 0.88 + 0.10 * gliding))
