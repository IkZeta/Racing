extends "res://tests/harness.gd"
# T073. Apoyos, inercia y transiciones de las criaturas, sin activos privados.

const Runner = preload("res://runner.gd")
const RunnerSkin = preload("res://adult_skin.gd")
const FRAME := 1.0 / 60.0


func creature(kind: int) -> Runner:
	var actor := Runner.new()
	root.add_child(actor)
	actor.build(kind)
	if actor._adult:
		# Con los GLB locales, medir también aquí el modelo procedural.
		actor._adult.free()
		actor._adult = null
	return actor


func skin_for(kind: int) -> RunnerSkin:
	var skin := RunnerSkin.new()
	skin.kind_id = kind
	skin.fox = kind == 1
	skin.skeleton = Skeleton3D.new()
	skin.add_child(skin.skeleton)
	root.add_child(skin)
	for bone in ["Trunk", "Skull", "Rudder", "ArmL", "ArmR", "HaunchL", "HaunchR", "ShinL",
			"ShinR", "FanL", "FanR", "PawL", "PawR"]:
		skin.bones[bone] = skin.skeleton.add_bone(bone)
	skin.set_form(2, 0.0, false)
	return skin


func vertices(part: Node3D) -> PackedVector3Array:
	return part.get_child(0).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]


func footing(kind: int) -> void:
	var actor := creature(kind)
	actor.scale = Vector3.ONE * 0.7
	var feet := [vertices(actor._knees[0]), vertices(actor._knees[1])]
	for stage in 3:
		for speed: float in [0.0, 5.0, 28.0]:
			var lowest := INF
			var highest := -INF
			for i in 40:
				actor.pose(i * FRAME, speed, false, 0.4, stage, false, false)
				if i % 3:
					continue
				var sole := INF
				for foot in 2:
					var world := actor._knees[foot].global_transform
					for vertex: Vector3 in feet[foot]:
						sole = minf(sole, (world * vertex).y)
				lowest = minf(lowest, sole)
				highest = maxf(highest, sole)
			var label := "Corredor %d, forma %d, %.0f m/s: " % [kind, stage + 1, speed]
			check(lowest > -0.005 and lowest < 0.015, label + "apoya sin hundirse (%.3f)" % lowest)
			check(highest < 0.06, label + "fase aérea breve (%.3f)" % highest)
	actor.free()


func angles(actor: Runner) -> Array:
	var joints := [actor._rig, actor._head, actor._tail]
	for group in [actor._arms, actor._hips, actor._knees, actor._wings]:
		joints.append_array(group)
	return joints.map(func(part): return part.quaternion)


func bone_angles(skin: RunnerSkin) -> Array:
	var list := [skin.quaternion]
	for bone in skin.bones.values():
		list.append(skin.skeleton.get_bone_pose_rotation(bone))
	return list


func widest(a: Array, b: Array) -> float:
	var most := 0.0
	for i in a.size():
		most = maxf(most, a[i].angle_to(b[i]))
	return most


# Entrar y salir de cada modalidad sin saltos entre fotogramas y sin residuos.
func transitions(mode: String, kind: int) -> void:
	var actor := creature(kind)
	var control := creature(kind)
	actor.position = Vector3(3, 2, 1)
	actor.scale = Vector3.ONE * 0.7
	var placed := actor.transform
	var before := []
	var step := 0.0
	var reached := 0.0
	for i in 150:
		var time := i * FRAME
		var active := i >= 30 and i < 80
		actor.pose(time, 0.0, active and mode == "air", 0.0, 2, false, false)
		actor.pose_travel(mode if active else "", time)
		control.pose(time, 0.0, false, 0.0, 2, false, false)
		control.pose_travel("", time)
		var now := angles(actor)
		if before:
			step = maxf(step, widest(before, now))
		if active:
			reached = maxf(reached, widest(now, angles(control)))
		before = now
	check(reached > 0.5, mode + ": la pose de viaje se alcanza")
	check(step < 0.5, mode + ": transición continua (%.3f rad)" % step)
	check(actor.transform.is_equal_approx(placed), mode + ": posición y escala externas intactas")
	check(widest(angles(actor), angles(control)) < 0.02, mode + ": regresa a la carrera")
	for i in 2:
		check(actor._wings[i].scale.is_equal_approx(control._wings[i].scale), mode + ": escala del ala sin residuos")
	# Un corte de tiempo adopta la pose completa en el acto.
	actor.pose(0.0, 0.0, false, 0.0, 2, false, false)
	actor.pose_travel(mode, 0.0)
	check(actor._travel[mode] == 1.0, mode + ": reinicio sin mezcla")
	actor.free()
	control.free()

	var skin := skin_for({"air": 1, "water": 2, "dig": 11}[mode])
	var other := skin_for(skin.kind_id)
	var size := skin.scale
	before = []
	step = 0.0
	reached = 0.0
	for i in 150:
		var time := i * FRAME
		var active := i >= 30 and i < 80
		skin.gait(time, 0.0, 0.0, 0.0, 0.0, active and mode == "air", false, false)
		skin.travel(mode if active else "", time)
		other.gait(time, 0.0, 0.0, 0.0, 0.0, false, false, false)
		var now := bone_angles(skin)
		if before:
			step = maxf(step, widest(before, now))
		if active:
			reached = maxf(reached, widest(now, bone_angles(other)))
		before = now
	check(reached > 0.4 and step < 0.3, mode + ": esqueleto continuo (%.3f rad)" % step)
	check(widest(bone_angles(skin), bone_angles(other)) < 0.02, mode + ": el esqueleto regresa a la carrera")
	check(skin.scale == size, mode + ": el esqueleto conserva la escala")
	skin.free()
	other.free()


func inertia() -> void:
	var peaks := []
	for fps: int in [30, 120]:
		var state := Vector2.ZERO
		var peak := 0.0
		for i in fps * 2:
			state = RunnerSkin.spring(state, 1.0, 1.0 / fps, false)
			peak = maxf(peak, state.x)
			if is_equal_approx((i + 1.0) / fps, 1.0 / 30.0):
				check(state.x < 0.25, "la cola llega tarde al giro")
		check(peak > 1.05 and peak < 1.4, "la cola rebasa el giro y vuelve (%.3f)" % peak)
		check(absf(state.x - 1.0) < 0.01, "la cola se asienta")
		peaks.append(peak)
	check(absf(peaks[0] - peaks[1]) < 0.02, "misma inercia a 30 y 120 FPS")
	var actor := creature(0)
	var skin := skin_for(2)
	for i in 4:
		var steer := 1.0 if i > 0 else 0.0
		actor.pose(i * FRAME, 0.0, false, steer, 2, false, false)
		skin.gait(i * FRAME, 0.0, 0.0, 0.0, steer, false, false, false)
	check(actor._turn.x > 0.0 and actor._turn.x < actor._steer, "la cola sigue al cuerpo")
	check(skin._turn.x > 0.0 and skin._turn.x < skin._steer, "la cola del esqueleto sigue al cuerpo")
	actor.free()
	skin.free()


func flight() -> void:
	var actor := creature(0)
	var skin := skin_for(1)
	var moves := {"batido": 0.0, "planeo": 0.0}
	var bones := {"batido": 0.0, "planeo": 0.0}
	var last := Quaternion.IDENTITY
	var last_bone := Quaternion.IDENTITY
	for i in 300:
		var time := i * FRAME
		actor.pose(time, 20.0, true, 0.0, 2, false, false)
		actor.pose_travel("air", time)
		skin.gait(time, 0.0, 1.0, 0.6, 0.0, true, false, false)
		skin.travel("air", time)
		var wing := actor._wings[1].quaternion
		var fan := skin.skeleton.get_bone_pose_rotation(skin.bones.FanR)
		var glide := RunnerSkin.glide(time)
		if i > 0 and (glide == 0.0 or glide == 1.0):
			var key := "planeo" if glide == 1.0 else "batido"
			moves[key] = maxf(moves[key], last.angle_to(wing))
			bones[key] = maxf(bones[key], last_bone.angle_to(fan))
		last = wing
		last_bone = fan
	for result: Dictionary in [moves, bones]:
		check(result["batido"] > 0.05 and result["planeo"] < result["batido"] * 0.25,
			"aleteo y planeo distintos %s" % result)
	actor.free()
	skin.free()


func surf() -> void:
	for steer: float in [-1.0, 1.0]:
		var actor := creature(2)
		var skin := skin_for(2)
		actor.pose(0.0, 20.0, false, steer, 2, false, false)
		skin.gait(0.0, 0.0, 1.0, 0.6, steer, false, false, false)
		var running := -actor._rig.rotation.z * steer
		var bone_running := -skin.rotation.z * steer
		actor.pose_travel("water", 0.0)
		skin.travel("water", 0.0)
		var tilt := -actor._rig.rotation.z * steer
		check(running > 0.0 and tilt > running + 0.15, "el surf se inclina hacia el giro (%.3f)" % tilt)
		var bone_tilt := -skin.rotation.z * steer
		check(bone_running > 0.0 and bone_tilt > bone_running + 0.15, "esqueleto inclinado (%.3f)" % bone_tilt)
		actor.free()
		skin.free()


func run() -> void:
	for kind in 12:
		footing(kind)
	transitions("air", 0)
	transitions("air", 9)
	transitions("water", 2)
	transitions("dig", 4)
	inertia()
	flight()
	surf()
