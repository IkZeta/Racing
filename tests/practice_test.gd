extends "res://tests/harness.gd"
# Circuito de práctica: cada reto se supera con su modalidad y no sin ella, para
# todos los personajes admitidos, y se puede repetir, cambiar y guardar.
const PracticeRace = preload("res://practice/practice_race.gd")
const Challenges = preload("res://practice/challenges.gd")
const SAVE := "user://prueba_practica.cfg"
var game


func start() -> void:
	game = load("res://practice/practice.tscn").instantiate()
	game.save_path = SAVE
	root.add_child(game)
	game.set_physics_process(false)
	game.effects.set_muted(true)
	game.focused = true


func stop() -> void:
	game.queue_free()
	await create_timer(0.25).timeout


func key(code: Key, down := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	game._unhandled_key_input(event)


func tap(code: Key) -> void:
	key(code)
	key(code, false)


# Piloto de cada reto. early: metros antes del obstáculo en los que usa la habilidad.
func pilot(id: String, early: float) -> Dictionary:
	var me: Dictionary = game.race.racers[0]
	var s: float = me.distance
	var order := {"steer": 0.0, "throttle": 1.0}
	var marks := []
	var lane := 0.0
	match id:
		"air": marks = PracticeRace.FIELDS.slice(0, 2)
		"dig": marks = PracticeRace.WALLS.slice(0, 2)
		"wire": marks = [PracticeRace.FIELDS[2]]
		"water": marks = [PracticeRace.SURF_ORBS[0].x]
	for mark in marks:
		if mark - s > 0.0 and mark - s < early:
			order.dash = me.dash_cd == 0.0
	for orb in PracticeRace.SURF_ORBS + PracticeRace.WIRE_ORBS:
		if orb.x > s and orb.x - s < 30.0:
			lane = orb.y
			break
	if id in ["water", "wire"]:
		order.steer = clampf((lane - me.lane) * 1.4, -1.0, 1.0)
	if id == "water":
		order.jump = lane > PracticeRace.SHORE and me.lane > 3.0 and me.lane <= PracticeRace.SHORE
	return order


func drive(brain: Callable) -> Dictionary:
	game.restart("racing")
	var guard := 0
	while game.phase == "racing" and guard < 3600:
		guard += 1
		game.advance(1.0 / 60.0, brain.call())
		game.update_view(1.0 / 60.0)
	check(game.phase == "results", "el reto termina siempre")
	var elapsed: float = game.race.elapsed
	game._physics_process(1.0 / 60.0)
	check(game.race.elapsed == elapsed, "el reto se detiene en meta")
	if game.challenge().id == "dig":
		check(game.orbs == 0, "los muros no son orbes")
	return game.outcome


func check_challenges() -> void:
	for i in Challenges.LIST.size():
		var item: Dictionary = Challenges.LIST[i]
		var options := Challenges.runners(game.Race, item.id)
		check(options.size() >= 2, "varios personajes en " + item.title)
		for character in options:
			game.picks[i] = character
			game.choose(i)
			var label: String = "%s con %s" % [item.title, game.Hud.NAMES[character]]
			check(game.race.racers[0].character == character and game.actors[0]._kind == character, label + ": personaje")
			# Margen: habilidades usadas con distinta antelación.
			var golds := []
			var times := []
			for early in [2.0, 4.0, 6.0, 9.0, 12.0]:
				var done := drive(pilot.bind(item.id, early))
				if done.medal == 3:
					golds.append(early)
				times.append(snappedf(done.time, 0.01) if done.passed else 0.0)
			print("%-22s oro con antelación %s, tiempos %s" % [label, golds, times])
			check(golds.size() >= 2, label + ": oro posible con cierto margen")
			check(not drive(func(): return {"throttle": 1.0}).passed, label + ": no se supera corriendo recto")
			# Saltar no sustituye a la modalidad.
			var jumped := drive(func():
				var me: Dictionary = game.race.racers[0]
				return {"throttle": 1.0, "jump": (PracticeRace.FIELDS + PracticeRace.WALLS).any(
					func(s): return s - me.distance > 0.0 and s - me.distance < 2.5)})
			check(not jumped.passed and (item.id == "water" or game.hits > 0), label + ": un salto no basta")


func check_flow() -> void:
	game.focused = true # Con ventana, la captura puede haber perdido el foco.
	game.choose(0)
	check(game.phase == "title" and game.preview_stage == 2, "menú con el corredor adulto")
	tap(KEY_E)
	check(game.index == 1, "E pasa al siguiente reto")
	tap(KEY_Q)
	tap(KEY_Q)
	check(game.index == 3, "Q vuelve atrás y da la vuelta")
	tap(KEY_1)
	check(game.index == 0, "1 elige el primero")
	var first: int = game.selected
	tap(KEY_D)
	check(game.selected != first and game.Race.travel_kind(game.selected) == "air", "D cambia a otro volador")
	var second: int = game.selected
	tap(KEY_2)
	tap(KEY_1)
	check(game.selected == second, "cada reto recuerda su corredor")
	for other in [KEY_T, KEY_P, KEY_G]:
		tap(other)
	check(game.phase == "title" and not game.time_trial and not game.tutorial.active, "sin otros modos del menú")
	key(KEY_W)
	tap(KEY_ENTER)
	check(game.phase == "count" and game.held.has(KEY_W), "empieza con el acelerador preparado")
	for i in 100:
		game._physics_process(1.0 / 60.0)
	check(game.phase == "racing" and game.race.racers[0].speed > 5.0, "corre tras la cuenta corta")
	tap(KEY_SHIFT)
	game._physics_process(1.0 / 60.0)
	check(game.Race.travel_mode(game.race.racers[0]) == "air" and game.used, "la tecla de impulso hace volar")
	tap(KEY_ESCAPE)
	check(game.phase == "paused", "pausa")
	tap(KEY_R)
	check(game.phase == "count" and game.race.racers[0].distance == Challenges.LIST[0].start and game.race.elapsed == 0.0
		and game.hits == 0 and not game.used, "R repite el reto desde el principio")
	game.phase = "racing"
	drive(func(): return {"throttle": 1.0})
	tap(KEY_N)
	check(game.phase == "count" and game.index == 1, "N pasa al siguiente reto")
	game.phase = "results"
	game.outcome = {"passed": false}
	tap(KEY_ESCAPE)
	check(game.phase == "title", "Esc vuelve a los retos")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = game.Screen.card(2).get_center()
	game._input(click)
	check(game.index == 2 and game.phase == "title", "clic elige un reto")
	game._input(click)
	check(game.phase == "count", "otro clic lo empieza")


func check_storage() -> void:
	var saved: Dictionary = game.best.duplicate(true)
	check(saved.size() == 4 and saved.values().all(func(b): return b.medal == 3), "cuatro oros guardados")
	game.choose(0)
	drive(func(): return {"throttle": 1.0, "dash": true})
	check(game.best == saved, "una marca peor no sustituye a la buena")
	await stop()
	start()
	var same := func(id): return game.best[id].medal == saved[id].medal and is_equal_approx(game.best[id].time, saved[id].time)
	check(game.best.size() == 4 and saved.keys().all(same), "las marcas se recuperan al abrir")
	await stop()
	for text in ["basura [", "[practica]\nversion=1\n[air]\nmedal=9\ntime=-1.0\n[dig]\nmedal=\"3\"\ntime=2.0\n"]:
		var file := FileAccess.open(SAVE, FileAccess.WRITE)
		file.store_string(text)
		file.close()
		var probe = load("res://practice/practice.gd").new()
		probe.save_path = SAVE
		if text.begins_with("["):
			probe.load_best()
			check(probe.best.is_empty(), "se descartan marcas imposibles")
		for node in [probe.track, probe.ui, probe.effects.wind, probe.effects, probe.camera, probe.sun, probe.speed_mix]:
			node.free()
		probe.free()


func captures() -> void:
	if not OS.get_cmdline_user_args().has("--captures"):
		return
	game.choose(0)
	await shot("practica_menu")
	for sample in [[0, 222.0, 8.0], [1, 88.0, 8.0], [2, 428.0, 0.0], [3, 655.0, 8.0]]:
		game.choose(sample[0])
		game.restart("racing")
		while game.phase == "racing" and game.race.racers[0].distance < sample[1] + (10.0 if sample[2] else 0.0):
			game.advance(1.0 / 60.0, pilot(game.challenge().id, sample[2]))
			game.update_view(1.0 / 60.0)
		await shot("practica_" + game.challenge().id)
	drive(pilot.bind("wire", 6.0))
	await shot("practica_resultado")


func shot(label: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png("res://build/%s.png" % label) == OK, "captura " + label)


func run() -> void:
	DirAccess.remove_absolute(SAVE)
	start()
	check(game.effects.markers.size() == game.race.items.size(), "un marcador por obstáculo")
	check_challenges()
	await captures()
	check_flow()
	await check_storage()
	DirAccess.remove_absolute(SAVE)
