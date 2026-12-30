extends "res://tests/harness.gd"
# Una sola escena para todos los intentos. El reloj de la simulación avanza
# mediante órdenes, sin esperar fotogramas ni volver a construir la isla.
const Practice = preload("res://world/practice.gd")
const PracticeScene = preload("res://world/practice.tscn")
const Map = preload("res://world/map.gd")
const Sim = preload("res://world/sim.gd")
const Combat = preload("res://world/combat.gd")

var game
var _events := {}
var _saw_shot := false
var _saw_water := false
var _saw_dig := false
var _saw_air := false
var _saw_wire := false
var _max_hops := 0


func run() -> void:
	time_limit = 45.0
	var previous_path := Practice.save_path
	Practice.save_path = ""
	game = PracticeScene.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.focused = true
	await capture("practica_lista")
	_navigation()
	if game.phase != "racing":
		game.begin()
	for i in Practice.LESSONS.size():
		var data: Dictionary = Practice.LESSONS[i]
		if game.lesson_index != i or game.phase != "racing":
			check(false, "%s: no se ha abierto la lección esperada" % data.id)
			game.lesson_index = i
			game.restart("racing")
		if game.site.is_empty():
			check(false, "%s: falta una salida válida" % data.id)
			continue
		_check_start(data.id)
		await capture("practica_" + data.id)
		_negative(data)
		_positive(data)
		if game.status != "done":
			# Un fallo no debe impedir diagnosticar las demás lecciones.
			if i + 1 < Practice.LESSONS.size():
				game.lesson_index = i + 1
				game.restart("racing")
			continue
		_finish_notice()
		if i + 1 < Practice.LESSONS.size():
			check(game.lesson_index == i + 1 and game.status == "wait", "%s: avance automático" % data.id)
			check(game.race.tick == 0, "%s: la siguiente salida espera al acelerador" % data.id)
	check(game.phase == "results", "pantalla final tras la última lección")
	check(game.passed.size() == Practice.LESSONS.size(), "las once lecciones quedan marcadas")
	await capture("practica_fin")
	if game.phase == "results":
		var tick: int = game.race.tick
		game._physics_process(Sim.TICK)
		check(game.race.tick == tick, "la pantalla final no deja correr a la IA")
		_key(KEY_ESCAPE)
		check(game.phase == "title", "Esc vuelve a la lista desde el final")
		check(game.passed.size() == Practice.LESSONS.size(), "volver a la lista conserva las marcas")
	game.queue_free()
	# El hilo de sonido suelta las pistas después de liberar la escena.
	await create_timer(0.25).timeout
	Practice.save_path = previous_path


func capture(label: String) -> void:
	if OS.get_cmdline_user_args().has("--captures"):
		game.update_view(Sim.TICK)
		game.ui.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png("res://build/%s.png" % label) == OK, "captura " + label)


func _key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	game._unhandled_key_input(ev)
	ev.pressed = false
	game._unhandled_key_input(ev)


func _navigation() -> void:
	check(game.phase == "title" and game.mode == "practice", "título de práctica")
	check(game.lesson_index == 0 and game.passed.is_empty(), "sin progreso con ruta vacía")
	check(game.ui.get_script() == preload("res://world/practice_screen.gd"), "pantalla propia")
	_key(KEY_DOWN)
	check(game.lesson_index == 1, "abajo elige la segunda lección")
	_key(KEY_UP)
	check(game.lesson_index == 0, "arriba vuelve a la primera")
	_key(KEY_UP)
	check(game.lesson_index == Practice.LESSONS.size() - 1, "selección circular hacia arriba")
	_key(KEY_DOWN)
	check(game.lesson_index == 0, "selección circular hacia abajo")
	_key(KEY_T)
	check(game.mode == "practice", "no se cambia al modo carrera")
	_key(KEY_ENTER)
	check(game.phase == "racing" and game.status == "wait", "Intro abre la práctica sin cuenta atrás")
	_key(KEY_ESCAPE)
	check(game.phase == "paused", "Esc pausa la práctica")
	_key(KEY_ESCAPE)
	check(game.phase == "racing", "Esc continúa la práctica")
	game.advance({0: {"throttle": 1.0}})
	check(game.race.tick == 1, "el acelerador pone en marcha la simulación")
	_key(KEY_R)
	check(game.race.tick == 0 and game.status == "wait", "R reinicia y espera al acelerador")
	_key(KEY_ESCAPE)
	_key(KEY_Q)
	check(game.phase == "title", "Q en la pausa vuelve a las lecciones")
	_key(KEY_ENTER)


func _check_start(id: String) -> void:
	check(game.mode == "practice" and game.tape == null and game.trial.ghost == null, "%s: sin grabación ni fantasma" % id)
	check(game.status == "wait" and game.race.tick == 0, "%s: espera inicial" % id)
	var active := 0
	for r in game.race.racers:
		if r.finish > 0.0:
			continue
		active += 1
		check(is_equal_approx(r.y, Map.probe(r.pos).y), "%s: altura del terreno" % id)
		check(r.safe.is_equal_approx(r.pos), "%s: posición de rescate" % id)
		check(is_equal_approx(r.safe_heading, r.heading), "%s: rumbo de rescate" % id)
		check(game.race.remaining(r) > 100.0, "%s: lejos de la meta" % id)
	check(active == (2 if id in ["block", "attack"] else 1), "%s: número de corredores activos" % id)
	var hero: Dictionary = game.race.racers[0]
	var initial: Vector2 = hero.pos
	for i in 20:
		game.advance({0: {"throttle": 0.0, "steer": 1.0, "jump": true, "dash": true}})
	check(game.race.tick == 0 and hero.pos == initial and game.status == "wait", "%s: se puede leer sin avanzar" % id)
	check(not game.instructions().contains("{"), "%s: instrucciones con controles asignados" % id)
	if id == "wire":
		check(Sim.can_wire(hero), "el corredor eléctrico sale al alcance del cable")
	if id == "water":
		check(Sim.route(hero) == "water" and "water" in Sim.routes(hero), "salida sobre agua practicable")
	if id == "attack":
		check(Combat.target(game.race.racers, 0) == 1, "el blanco empieza a tiro")
	if id == "block":
		var gap: Vector2 = game.race.racers[1].pos - hero.pos
		check(gap.dot(Map.direction(hero.heading)) < -8.0, "el atacante empieza detrás de la cámara")


func _negative(data: Dictionary) -> void:
	var id: String = data.id
	var ticks := ceili(data.limit / Sim.TICK) + 3
	var shots := 0
	for i in ticks:
		game.advance({0: {"throttle": 1.0, "steer": 0.0}})
		for event in game.race.events:
			if event.kind == "attack" and event.source == 1:
				shots += 1
		if game.status != "play":
			break
	check(game.status == "fail", "%s: solo acelerar no basta, estado %s" % [id, game.status])
	check(not game.passed.has(id), "%s: el fallo no concede la marca" % id)
	check(game.race.racers[0].finish == 0.0, "%s: el intento fallido no llega a meta" % id)
	if id == "block":
		check(shots >= 2, "el atacante vuelve a disparar si no se bloquea")
	if game.status == "fail":
		check(not game.reason.is_empty(), "%s: se explica el fallo" % id)
		var index: int = game.lesson_index
		_finish_notice()
		check(game.lesson_index == index and game.status == "wait" and game.race.tick == 0, "%s: reintento automático" % id)
	else:
		game.restart("racing")


func _positive(data: Dictionary) -> void:
	var id: String = data.id
	_events.clear()
	_saw_shot = false
	_saw_water = false
	_saw_dig = false
	_saw_air = false
	_saw_wire = false
	_max_hops = 0
	var ticks := ceili(data.limit / Sim.TICK) + 3
	for i in ticks:
		var hero: Dictionary = game.race.racers[0]
		var order := _order(id, hero)
		game.advance({0: order})
		_observe(hero)
		if game.status != "play":
			break
	var result: String = "%s: %s en %.2f s, %s" % [id, game.status, game.race.elapsed, game.reason]
	check(game.status == "done", result)
	check(game.passed.has(id), "%s: se registra la lección superada" % id)
	check(game.race.racers[0].finish == 0.0 and not _events.has("finish"), "%s: sin meta" % id)
	match id:
		"run":
			var taken: Dictionary = game.race.racers[0].taken
			check(taken.has(game.site.first) and taken.has(game.site.second), "se recogen los dos orbes reales")
		"jump":
			check(_events.has("jump") and not _events.has("hit"), "salto sin impacto")
		"drift":
			check(_events.has("drift") and _events.has("turbo"), "el derrape produce un miniturbo")
		"evolve":
			check(_events.has("evolve") and game.race.racers[0].stage == 2, "forma adulta")
		"block":
			check(_saw_shot and _events.has("block"), "bloqueo durante un ataque real")
		"attack":
			check(_events.has("attack") and _events.has("strike"), "el disparo alcanza al rival")
		"air":
			check(_saw_air and _events.has("dash"), "vuelo real")
		"dig":
			check(_saw_dig and not _events.has("hit"), "excavación sin impacto")
		"water":
			check(_saw_water and _events.has("dash") and _events.has("pickup"), "impulso y orbe en el río")
		"wire":
			check(_saw_wire and _events.has("dash"), "viaje real por el cable")
		"leaf":
			check(_events.has("spring") and _max_hops >= Practice.LEAF_HOPS, "seta y dos rebotes consecutivos")


func _observe(hero: Dictionary) -> void:
	for event in game.race.events:
		if event.source == 0 or event.target == 0:
			_events[event.kind] = true
	_saw_shot = _saw_shot or not hero.incoming.is_empty()
	_saw_water = _saw_water or Sim.route(hero) == "water"
	_saw_dig = _saw_dig or hero.mode == "dig"
	_saw_air = _saw_air or hero.mode == "air"
	_saw_wire = _saw_wire or hero.mode == "wire"
	_max_hops = maxi(_max_hops, hero.hop)


# Las pruebas solo dan órdenes. El giro se corrige mirando hacia el objeto,
# sin colocar al corredor sobre él ni concederle eventos o estados a mano.
func _steer_to(hero: Dictionary, at: Vector2) -> float:
	var error := wrapf(Map.bearing(hero.pos, at) - hero.heading, -PI, PI)
	return clampf(error * 5.0, -1.0, 1.0)


func _order(id: String, hero: Dictionary) -> Dictionary:
	var order := {"throttle": 1.0, "steer": 0.0}
	var tick: int = game.race.tick
	match id:
		"run":
			var index: int = game.site.second if hero.taken.has(game.site.first) else game.site.first
			order.steer = _steer_to(hero, game.race.items[index].at)
		"jump":
			var rock: Dictionary = game.race.items[game.site.first]
			if not _events.has("jump") and hero.pos.distance_to(rock.at) < 10.5:
				order.jump = true
		"drift":
			if hero.slide < Sim.DRIFT_LEVELS[0] and not _events.has("turbo"):
				order.steer = 1.0
				order.dive = true
		"evolve":
			order.evolve = tick == 6
		"block":
			if not hero.incoming.is_empty() and hero.incoming.remaining < Combat.DELAY - 0.1:
				order.block = true
		"attack":
			order.attack = tick == 8
		"air":
			order.dash = tick == 2
			order.rise = hero.mode == "air"
		"dig", "water", "wire":
			order.dash = tick == 2
		"leaf":
			var spring: Dictionary = game.race.items[game.site.first]
			var at: Vector2 = spring.at
			if _events.has("spring"):
				var grove: Dictionary = Map.canopies()[spring.grove]
				var top: Vector3 = grove.spots[mini(hero.hop, grove.spots.size() - 1)]
				at = Vector2(top.x, top.z)
			order.steer = _steer_to(hero, at)
	return order


func _finish_notice() -> void:
	var tick: int = game.race.tick
	var steps := ceili(Practice.NOTICE_TIME / Sim.TICK) + 2
	for i in steps:
		if game.phase != "racing" or game.status not in ["done", "fail"]:
			return
		game.advance({0: {"throttle": 1.0}})
		if game.status in ["done", "fail"] and game.phase == "racing":
			check(game.race.tick == tick, "la simulación se detiene durante el aviso")
