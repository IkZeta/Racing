extends "res://main.gd"
# Circuito de práctica con un reto por modalidad. Hereda del juego el mundo, los
# controles y la vista. Uso, reglas y límites: practice/README.md
const PracticeRace = preload("res://practice/practice_race.gd")
const Challenges = preload("res://practice/challenges.gd")
const Screen = preload("res://practice/screen.gd")
const COUNTDOWN := 1.2
const VERSION := 1

var save_path := "user://practica.cfg"
var index := 0
var picks := {}
var best := {}
var outcome := {}
var orbs := 0
var hits := 0
var used := false


func _init() -> void:
	ui.free()
	ui = Screen.new()
	race = PracticeRace.new()


func _ready() -> void:
	load_best()
	selected = runner_for(index)
	super()
	_build_walls()
	restart("title")


func challenge() -> Dictionary:
	return Challenges.LIST[index]


func runner_for(i: int) -> int:
	return picks.get(i, Challenges.runners(Race, Challenges.LIST[i].id)[0])


func choose(i: int) -> void:
	index = posmod(i, Challenges.LIST.size())
	selected = runner_for(index)
	restart("title")
	effects.sound("tick")


# Entradas del menú de main.gd: el nivel pasa a ser el reto y no hay otros modos.
func select_difficulty(level: int) -> void:
	choose(index + signi(level - difficulty))


func select_runner(direction: int) -> void:
	var options := Challenges.runners(Race, challenge().id)
	picks[index] = options[posmod(options.find(selected) + direction, options.size())]
	choose(index)


func toggle_trial() -> void:
	pass


func start_tutorial() -> void:
	pass


func restart(state) -> void:
	mixed = false
	super(state)
	outcome = {}
	orbs = 0
	hits = 0
	used = false
	race = PracticeRace.new(selected)
	if state != "title":
		race.prepare(challenge())
		pending = COUNTDOWN
	else:
		preview_stage = 2
	update_view(0.0)


# main.gd dibuja al reiniciar, cuando la carrera aún no tiene los obstáculos de aquí.
func update_view(dt) -> void:
	if race is PracticeRace:
		super(dt)


func _physics_process(dt) -> void:
	# La meta del reto no es la meta de tres vueltas.
	if phase != "results":
		super(dt)


func advance(dt, cmd) -> void:
	super(dt, cmd)
	var me: Dictionary = race.racers[0]
	used = used or Race.travel_mode(me) == challenge().id
	for event in race.events:
		if event.kind == "pickup":
			orbs += 1
		elif event.kind == "hit":
			hits += 1
			notify_player("¡Por debajo del muro!" if _at_wall(me.distance) else "¡Choque!")
	if me.distance >= challenge().end:
		_finish(me)


func _at_wall(distance: float) -> bool:
	return PracticeRace.WALLS.any(func(s): return absf(distance - s) < 2.0)


func _finish(me: Dictionary) -> void:
	# El último tick se reparte para no redondear el tiempo a 1/60 s.
	var time: float = race.elapsed - (me.distance - challenge().end) / maxf(me.speed, 1.0)
	var passed: bool = used and orbs >= challenge().orbs
	outcome = {"passed": passed, "time": time, "medal": Challenges.medal(challenge(), time, hits) if passed else 0, "record": false}
	if passed:
		var old: Dictionary = best.get(challenge().id, {})
		if old.is_empty() or outcome.medal > old.medal or (outcome.medal == old.medal and time < old.time):
			outcome.record = true
			best[challenge().id] = {"medal": outcome.medal, "time": time}
			save_best()
	phase = "results"
	effects.sound("finish" if passed else "hit")


func load_best() -> void:
	best = {}
	var file := ConfigFile.new()
	if save_path == "" or not FileAccess.file_exists(save_path) or file.load(save_path) != OK \
			or file.get_value("practica", "version", 0) != VERSION:
		return
	for item in Challenges.LIST:
		if not file.has_section_key(item.id, "medal") or not file.has_section_key(item.id, "time"):
			continue
		var medal: Variant = file.get_value(item.id, "medal")
		var time: Variant = file.get_value(item.id, "time")
		if medal is int and medal >= 1 and medal <= 3 and time is float and is_finite(time) and time > 0.0:
			best[item.id] = {"medal": medal, "time": time}


func save_best() -> void:
	if save_path == "":
		return
	var file := ConfigFile.new()
	file.set_value("practica", "version", VERSION)
	for id in best:
		file.set_value(id, "medal", best[id].medal)
		file.set_value(id, "time", best[id].time)
	if file.save(save_path) != OK:
		push_warning("No se pueden guardar las medallas en %s" % save_path)


func _unhandled_key_input(ev) -> void:
	if ev.pressed and not ev.echo and focused and not controls_menu.visible:
		if phase == "title" and ev.keycode == KEY_ESCAPE:
			get_tree().change_scene_to_file("res://main.tscn")
			return
		if phase == "title" and ev.keycode >= KEY_1 and ev.keycode < KEY_1 + Challenges.LIST.size():
			choose(ev.keycode - KEY_1)
			return
		if phase == "results" and ev.keycode == KEY_N:
			_next()
			return
	super(ev)


func _pad_button(ev) -> void:
	if ev.pressed and phase == "title" and ev.button_index == JOY_BUTTON_B:
		get_tree().change_scene_to_file("res://main.tscn")
		return
	if ev.pressed and phase == "results" and ev.button_index == JOY_BUTTON_X:
		_next()
		return
	super(ev)


func _next() -> void:
	index = posmod(index + 1, Challenges.LIST.size())
	selected = runner_for(index)
	restart("count")


# El ratón solo se usa en el menú, donde los paneles son otros.
func _input(ev) -> void:
	if ev is InputEventMouseButton and phase == "title" and not controls_menu.visible:
		if focused and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			show_pad = false
			for i in Challenges.LIST.size():
				if Screen.card(i).has_point(ev.position):
					if i == index:
						restart("count")
					else:
						choose(i)
					return
			if Screen.RUNNER.has_point(ev.position):
				select_runner(-1 if ev.position.x < Screen.RUNNER.get_center().x else 1)
		return
	super(ev)


# Muros de piedra con una franja que indica que se pasa por debajo.
func _build_walls() -> void:
	for i in race.items.size():
		if race.items[i].kind != "wall":
			continue
		var root: Node3D = effects.markers[i]
		for row in 4:
			for k in 6:
				var size := Vector3(2.0, 0.86, 0.9 + 0.12 * ((row + k) % 3))
				var shade := Color("6b5f86").lerp(Color("4b3f66"), ((row * 5 + k * 3) % 4) / 4.0)
				var mesh := BoxMesh.new()
				mesh.size = size
				effects.model(root, mesh, shade, Vector3(-5.15 + k * 2.06, 0.44 + row * 0.9, 0), true)
		for k in 3:
			for side in [-1, 1]:
				# Flechas hacia abajo, legibles desde lejos.
				var bar = effects.box(root, Vector3(1.05, 0.26, 0.08), Color("ffdf45"), Vector3(-3.6 + k * 3.6 + side * 0.36, 1.75, 0.72))
				bar.rotation.z = side * 0.75
