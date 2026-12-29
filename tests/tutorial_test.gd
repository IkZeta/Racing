extends "res://tests/harness.gd"
const Race = preload("res://race.gd")
const Tutorial = preload("res://tutorial.gd")
const TICK := 1.0 / 60.0
var game


func key(code: int, down := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code as Key
	event.pressed = down
	game._unhandled_key_input(event)


func tap(code: int) -> void:
	key(code)
	key(code, false)


func button(code: int) -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = code as JoyButton
		event.pressed = down
		game._input(event)


# Pulsa y suelta las teclas de un alumno que sigue el texto de cada lección.
func pupil(id: String) -> void:
	var me: Dictionary = game.race.racers[0]
	var target := 0.0
	match id:
		"run":
			target = 3.4 if me.distance > 40.0 else 0.0
		"jump":
			if me.distance > 65.5:
				tap(KEY_SPACE)
		"evolve":
			tap(KEY_E)
		"block":
			if not me.incoming.is_empty() and me.incoming.remaining < 0.5:
				tap(KEY_C)
		"attack":
			tap(KEY_F)
		"air", "dig":
			if me.distance > 60.0:
				tap(KEY_SHIFT)
		"water":
			target = 10.0 if me.distance < 98.0 else (16.0 if me.distance < 123.0 else 12.0)
			if me.lane > 3.0 and me.lane <= Race.SHORE and me.distance < 98.0:
				tap(KEY_SPACE)
			if me.distance > 175.0:
				tap(KEY_SHIFT)
		"wire":
			tap(KEY_E if me.stage < 2 else KEY_SHIFT)
	for side in [[KEY_A, me.lane > target + 0.3], [KEY_D, me.lane < target - 0.3]]:
		if side[1] != game.held.has(side[0]):
			key(side[0], side[1])


# Avanza hasta que cambia el estado o se agota el tiempo. Devuelve el estado final.
func play(seconds: float, act: Callable) -> String:
	for i in ceili(seconds / TICK):
		act.call()
		game._physics_process(TICK)
		if game.tutorial.state in ["done", "fail"]:
			break
	return game.tutorial.state


func begin(id: String) -> void:
	for i in Tutorial.LESSONS.size():
		if Tutorial.LESSONS[i].id == id:
			game.tutorial.index = i
	game.start_tutorial()
	key(KEY_W)


func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.effects.set_muted(true)
	game.trial.folder = "user://pruebas_tutorial"
	check_full()
	check_failures()
	check_flow()
	check_texts()
	game.queue_free()
	await create_timer(0.25).timeout


func check_full() -> void:
	for runner in [0, 7]:
		game.restart("title")
		game.selected = runner
		tap(KEY_P)
		check(game.tutorial.active and game.phase == "racing" and game.race.racers[0].character == runner, "P abre la práctica con el corredor elegido")
		var at: float = game.race.racers[0].distance
		for i in 120:
			game._physics_process(TICK)
		check(game.race.racers[0].distance == at and game.tutorial.state == "wait", "espera a que se acelere")
		# El acelerador no se suelta en toda la práctica.
		key(KEY_W)
		for i in Tutorial.LESSONS.size():
			var id: String = Tutorial.LESSONS[i].id
			check(game.tutorial.index == i, "%s: lección %d" % [id, i])
			check(play(20.0, pupil.bind(id)) == "done", "%s: superada con %d (%s)" % [id, runner, game.tutorial.reason])
			for tick in 90:
				if game.tutorial.state == "done" and game.phase == "racing":
					game._physics_process(TICK)
			for side in [KEY_A, KEY_D]:
				key(side, false)
		check(game.phase == "results" and game.tutorial.finished and not game.tutorial.active, "termina en la pantalla final")
		check(game.selected == runner, "conserva el corredor elegido")
		tap(KEY_ENTER)
		check(game.phase == "count" and not game.tutorial.finished and game.race.racers.all(func(r): return r.finish == 0.0),
			"desde el final se corre una carrera normal")


func check_failures() -> void:
	var nothing := func(): pass
	for id in ["jump", "air", "dig", "wire"]:
		game.restart("title")
		begin(id)
		check(play(20.0, nothing) == "fail" and game.tutorial.reason != "", id + ": sin usar la acción se falla")
		var index: int = game.tutorial.index
		for i in 100:
			game._physics_process(TICK)
		check(game.tutorial.index == index and game.tutorial.state in ["wait", "play"] and game.held.has(KEY_W), id + ": se repite sola sin soltar el acelerador")
	# Rodear la roca o saltarla con otra acción no cuenta.
	game.restart("title")
	begin("dig")
	check(play(20.0, func():
		if game.race.racers[0].distance > 65.5: tap(KEY_SPACE)) == "fail", "saltar no enseña a excavar")
	game.restart("title")
	begin("jump")
	key(KEY_D)
	check(play(20.0, nothing) == "fail", "rodear la roca no vale")
	key(KEY_D, false)
	game.restart("title")
	begin("wire")
	check(play(20.0, func(): tap(KEY_SHIFT)) == "fail", "el cable exige evolucionar antes")
	game.restart("title")
	begin("block")
	var shots := [0]
	for i in 720:
		game._physics_process(TICK)
		for event in game.race.events:
			shots[0] += int(event.kind == "attack")
	check(game.tutorial.state == "play" and shots[0] >= 3, "sin bloquear siguen llegando ataques (%d)" % shots[0])


func check_flow() -> void:
	game.restart("title")
	begin("air")
	play(1.8, func(): pass)
	key(KEY_ESCAPE)
	key(KEY_ESCAPE, false)
	var at: float = game.race.racers[0].distance
	game._physics_process(TICK)
	check(game.phase == "paused" and game.race.racers[0].distance == at, "se puede pausar")
	tap(KEY_R)
	check(game.phase == "racing" and game.tutorial.state == "wait" and game.tutorial.lesson().id == "air", "R repite la lección")
	game._pause()
	tap(KEY_Q)
	check(game.phase == "title" and not game.tutorial.active and game.race.racers[0].character == game.selected, "Q sale al inicio")
	button(JOY_BUTTON_START)
	check(game.tutorial.active and game.tutorial.lesson().id == "air", "Start continúa por la misma lección")
	button(JOY_BUTTON_BACK)
	check(game.phase == "racing" and game.tutorial.active, "Back repite la lección con el mando")
	# Los otros modos quedan como estaban.
	game.restart("title")
	game.time_trial = true
	game.mixed = true
	game.start_tutorial()
	check(game.trial.ghost == null and game.twins.is_empty(), "sin fantasma ni parejas durante la práctica")
	game.restart("title")
	game.restart("count")
	check(game.time_trial and game.phase == "count" and game.race.racers[1].finish > 0.0, "contrarreloj conservado")
	game.time_trial = false
	game.mixed = false
	check(not DirAccess.dir_exists_absolute("user://pruebas_tutorial"), "la práctica no guarda récords")


func check_texts() -> void:
	game.restart("title")
	for lesson in Tutorial.LESSONS:
		var names := {"steer": "A / D"}
		for action in game.Controls.ACTIONS:
			names[action] = game.controls.label(action, false)
		var text: String = lesson.text.format(names)
		check(not text.contains("{"), lesson.id + ": texto completo")
		for line in text.split("\n"):
			check(game.ui.fit(line, 18, 350) >= 14, "%s: se lee bien: %s" % [lesson.id, line])
