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


# Esqueleto mínimo por etapa, para probar también en CI sin distribuir los GLB.
func skin_for() -> RunnerSkin:
	var skin := RunnerSkin.new()
	root.add_child(skin)
	for stage in 3:
		var model := Node3D.new()
		var rig := Skeleton3D.new()
		model.add_child(rig)
		for bone in RunnerSkin.BONES + ["FanL", "FanR"]:
			rig.add_bone(bone)
		for tag in ["L", "R"]:
			rig.set_bone_parent(rig.find_bone("Shin" + tag), rig.find_bone("Haunch" + tag))
			rig.set_bone_rest(rig.find_bone("Haunch" + tag), Transform3D(Basis(), Vector3(0, 0.44, 0)))
			rig.set_bone_rest(rig.find_bone("Shin" + tag), Transform3D(Basis(), Vector3(0, -0.21, 0)))
		check(skin.add_form(model), "forma %d montada" % stage)
	skin.set_form(2, 0.0, false)
	return skin


# Una malla por etapa, con crecimiento continuo y reinicio inmediato.
func growth() -> void:
	var skin := skin_for()
	skin.set_form(0, 0.0, false)
	for stage in [1, 2]:
		skin.set_form(stage, 0.0, true)
		var size: float = skin.scale.x * RunnerSkin.SIZES[stage]
		check(absf(size - RunnerSkin.SIZES[stage - 1]) < 0.01, "parte del tamaño anterior")
		for i in 3:
			check(skin._forms[i].visible == (i == stage), "solo una forma visible")
		for i in 30:
			skin.set_form(stage, FRAME, true)
		check(skin.scale.is_equal_approx(Vector3.ONE), "se asienta en su tamaño")
	skin.set_form(0, 0.0, false)
	check(skin.scale == Vector3.ONE and skin.form == 0, "reinicio inmediato")
	for speed in [0.0, 0.5, 1.0]:
		for i in 40:
			skin.gait(i * FRAME, i * 0.35, speed, speed, 0.0, false, false, false)
			var sole := skin.position.y + skin._lowest_sole()
			check(sole > -0.001 and sole < 0.101, "apoyo del esqueleto (%.3f)" % sole)
	skin.free()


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

	var skin := skin_for()
	var other := skin_for()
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
	var skin := skin_for()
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
	var skin := skin_for()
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
		var skin := skin_for()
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


# Ejercita la misma secuencia en el esqueleto y en el modelo procedural.
func attack_poses() -> void:
	var sim := preload("res://world/sim.gd").new()
	var r: Dictionary = sim.racers[0]
	for id in [1, 2, 4]:
		for local in [false, true]:
			var actor := creature(id)
			if local:
				actor._adult = skin_for()
				actor._adult.reparent(actor)
			r.character = id
			sim._event("attack", 0, "", 1)
			var delay: float = r.cast - SimCombat.RECOVERY
			for i in 60:
				var t := i * FRAME
				r.cast = maxf(0.0, delay + SimCombat.RECOVERY - t)
				actor.pose(t, 12.0, false, 0.0, 2, false, false)
				actor.pose_travel("", t)
				actor.action(r, t)
				var body: Node3D = actor._adult if local else actor._rig
				check(body.transform.is_finite(), "pose finita")
				if i == 12:
					check(actor._shot.visible == (id == 1), "solo el ataque a distancia dispara")
				if absf(t - delay) < 0.008:
					if id == 2:
						check(absf(body.rotation.y) > 1.0, "la patada gira el cuerpo")
					if id == 4:
						check(body.position.z < -0.25, "la carga adelanta los hombros")
				if i == 59:
					check(not actor._shot.visible and absf(body.position.z) < 0.2, "recupera la posición")
			actor.free()


# Pie respecto a la cadera, en longitudes de pierna. x positivo a la derecha.
func foot(actor: Runner, side: int) -> Vector3:
	if actor._adult:
		var skin := actor._adult
		var tag := "L" if side > 0 else "R"
		var thigh := skin.skeleton.get_bone_pose_rotation(skin.bones["Haunch" + tag])
		var shin := skin.skeleton.get_bone_pose_rotation(skin.bones["Shin" + tag])
		var at := thigh * (Vector3.DOWN + shin * Vector3.DOWN) * 0.5
		return Vector3(-at.x, at.y, -at.z)
	var i := int(side > 0)
	return actor._hips[i].quaternion * (Vector3.DOWN + actor._knees[i].quaternion * Vector3.DOWN) * 0.5


func sole_height(actor: Runner) -> float:
	if actor._adult:
		return actor._adult.position.y + actor._adult._lowest_sole()
	return actor._rig.position.y + actor._lowest_sole()


func motion_actor(kind: int, local: bool) -> Runner:
	var actor := creature(kind)
	if local:
		actor._adult = skin_for()
		actor._adult.reparent(actor)
	return actor


# T102. Derrape, salto, aterrizaje y propulsión desde los datos de la carrera.
func race_poses() -> void:
	var sim := preload("res://world/sim.gd").new()
	var base: Dictionary = sim.racers[0]
	base.speed = 20.0
	for local: bool in [false, true]:
		var label := "esqueleto" if local else "procedural"
		for kind in (1 if local else 12):
			for stage in 3:
				for turn: int in [-1, 1]:
					drift_pose(base, kind, local, stage, turn)
		sequence(base, local, label)


func drift_pose(base: Dictionary, kind: int, local: bool, stage: int, turn: int) -> void:
	var actor := motion_actor(kind, local)
	var label := "derrape %d/%d/%d %s: " % [kind, stage, turn, "esqueleto" if local else "procedural"]
	var r := base.duplicate(true)
	r.drift = float(turn)
	actor.pose(0.0, 20.0, false, turn, stage, false, false)
	actor.pose_travel("", 0.0)
	actor.action(r, 0.0)
	var inner := foot(actor, turn)
	var outer := foot(actor, -turn)
	check(inner.x * turn > 0.5, label + "pierna interior abierta %s" % inner)
	check(inner.length() > outer.length() * 1.2, label + "la exterior se flexiona")
	var body: Node3D = actor._adult if local else actor._rig
	check(body.rotation.z * turn < -0.4, label + "el cuerpo carga hacia la curva")
	var height := sole_height(actor)
	check(height > -0.005 and height < 0.12, label + "apoyado (%.3f)" % height)
	actor.free()


# Impulso, salto, caída y derrape a ambos lados a 60 imágenes por segundo.
func sequence(base: Dictionary, local: bool, label: String) -> void:
	var actor := motion_actor(0, local)
	var control := motion_actor(0, local)
	actor.position = Vector3(3, 2, 1)
	var placed := actor.transform
	var r := base.duplicate(true)
	var before := []
	var step := 0.0
	var worst := 0
	var reach := {}
	var lean := 0.0
	for i in 260:
		var t := i * FRAME
		r.boost = 0.5 if i >= 20 and i < 50 else 0.0
		r.airborne = i >= 70 and i < 125
		r.vertical = 11.0 - 24.0 * (i - 70) * FRAME if r.airborne else 0.0
		r.impact = 11.0
		r.drift = 1.0 if i >= 160 and i < 190 else (-1.0 if i >= 190 and i < 215 else 0.0)
		var kept := r.duplicate(true)
		actor.pose(t, r.speed, r.airborne, 0.0, 2, r.boost > 0.0, false)
		actor.pose_travel("", t)
		actor.action(r, t)
		check(r == kept, "la pose no modifica la simulación")
		control.pose(t, r.speed, false, 0.0, 2, false, false)
		control.pose_travel("", t)
		control.action(base, t)
		var now := bone_angles(actor._adult) if local else angles(actor)
		if before and widest(before, now) > step:
			step = widest(before, now)
			worst = i
		before = now
		var height := sole_height(actor)
		check(height > -0.06, "%s: suela %.3f en el fotograma %d" % [label, height, i])
		reach[i] = [foot(actor, 1).length(), foot(actor, -1).length()]
		if i == 40:
			var body: Node3D = actor._adult if local else actor._rig
			var other: Node3D = control._adult if local else control._rig
			lean = other.rotation.x - body.rotation.x
	check(lean > 0.12, "%s: la propulsión inclina el cuerpo (%.3f)" % [label, lean])
	check(step < 0.62, "%s: secuencia continua (%.3f rad en %d)" % [label, step, worst])
	check(actor.transform.is_equal_approx(placed), label + ": transformación externa intacta")
	check(reach[80][1] > 0.95 and reach[80][0] < 0.9, "%s: despega estirando una pierna %s" % [label, reach[80]])
	check(maxf(reach[97][0], reach[97][1]) < 0.65, "%s: recoge en lo alto %s" % [label, reach[97]])
	check(minf(reach[124][0], reach[124][1]) > 0.93, "%s: extiende al caer %s" % [label, reach[124]])
	check(maxf(reach[131][0], reach[131][1]) < 0.8, "%s: amortigua el aterrizaje %s" % [label, reach[131]])
	# Sin gesto activo no queda residuo sobre la zancada.
	var end := bone_angles(actor._adult) if local else angles(actor)
	var clean := bone_angles(control._adult) if local else angles(control)
	check(widest(end, clean) < 0.03, "%s: vuelve a la zancada (%.3f)" % [label, widest(end, clean)])
	# Un corte de tiempo adopta el derrape completo en el acto.
	r.drift = 1.0
	actor.pose(9.0, 20.0, false, 0.0, 2, false, false)
	actor.action(r, 9.0)
	check(actor._drift == 1.0, label + ": corte sin mezcla")
	actor.free()
	control.free()


const SimCombat = preload("res://world/combat.gd")


func run() -> void:
	attack_poses()
	race_poses()
	for kind in 12:
		footing(kind)
	transitions("air", 0)
	transitions("air", 9)
	transitions("water", 2)
	transitions("dig", 4)
	growth()
	inertia()
	flight()
	surf()
