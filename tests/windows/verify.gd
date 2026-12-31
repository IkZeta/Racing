extends Node

var game
var capture := AudioEffectCapture.new()
var peak := 0.0
var frames := 0
var step := 0
var paused_at := 0.0
var start := Vector2.ZERO
var first_race
var progress := -1
var waypoint := 0
var stopped_at := 0

func _ready() -> void:
	process_priority = 100
	AudioServer.add_bus_effect(0, capture)
	# Marcas y repeticiones, a la copia temporal: nunca al perfil del jugador.
	var folder := OS.get_executable_path().get_base_dir().path_join("datos")
	load("res://replay/tape.gd").folder = folder.path_join("repeticiones")
	load("res://world/trial.gd").folder = folder.path_join("marcas")
	load("res://world/practice.gd").save_path = ""
	print("T018 os=", OS.get_name(), " driver=", AudioServer.get_driver_name(), " debug=", OS.is_debug_build())

func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _tap(code: Key) -> void:
	_key(code, true)
	_key(code, false)

func _fail(reason: String) -> void:
	printerr("T018 FAIL ", reason, " frame=", frames)
	set_process(false)
	get_tree().quit(1)

# La misma trazada indicada por las flechas, con órdenes de teclado.
func _steer(hero: Dictionary) -> void:
	var cup = game.Sim.Cup
	var road: Array = cup.legs[hero.gate]
	if progress != hero.gate:
		progress = hero.gate
		waypoint = 1
	while waypoint < road.size()-1 and hero.pos.distance_to(road[waypoint]) < 8.0:
		waypoint += 1
	var turn := wrapf(game.Map.bearing(hero.pos, road[waypoint]) - hero.heading, -PI, PI)
	_key(KEY_W, absf(turn)<0.85)
	_key(KEY_A, turn < -0.035)
	_key(KEY_D, turn > 0.035)
	if hero.energy >= 100.0 and hero.stage < 2:
		_tap(KEY_E)
	if not hero.incoming.is_empty() and hero.block_cd == 0.0:
		_tap(KEY_C)
	if game.race.tick % 3600 == 0:
		print("T099 ",hero.lap,"/",hero.gate," paso ", waypoint," ",hero.pos," etapa ",hero.stage)


func _process(_delta: float) -> void:
	frames += 1
	if frames > 62000 or (step == 10 and game.race.tick > 58000):
		_fail("timeout step=%d" % step)
		return
	if frames < 3:
		return
	if not is_instance_valid(game):
		# Entre dos escenas no hay ninguna abierta: los pasos esperan con _opened().
		if step > 11:
			if get_tree().current_scene:
				game = get_tree().current_scene
			return
		game = get_tree().current_scene
		if not game or game.phase != "title":
			_fail("title")
			return
	var available := capture.get_frames_available()
	if available > 0:
		for sample in capture.get_buffer(available):
			peak = maxf(peak, sample.length())
	match step:
		0:
			_tap(KEY_F2)
			if not game.settings.visible:
				_fail("open settings")
				return
			_tap(KEY_E)
			_tap(KEY_ESCAPE)
			if game.settings.visible or game.phase != "title":
				_fail("close settings")
				return
			print("T070 settings OK")
			_tap(KEY_ENTER)
			step = 1
		1:
			if game.phase != "count":
				_fail("countdown")
				return
			step = 2
		2:
			if game.phase == "racing":
				first_race = game.race
				start = game.race.racers[0].pos
				_key(KEY_W, true)
				step = 3
		3:
			if game.race.racers[0].pos.distance_to(start) > 2.0:
				_key(KEY_W, false)
				_tap(KEY_ESCAPE)
				paused_at = game.race.elapsed
				step = 4
		4, 5, 6:
			if game.phase != "paused" or game.race.elapsed != paused_at:
				_fail("pause")
				return
			if step == 6:
				_tap(KEY_ESCAPE)
			step += 1
		7:
			if game.phase != "racing" or game.race.elapsed <= paused_at:
				_fail("resume")
				return
			_tap(KEY_R)
			step = 8
		8:
			if game.phase != "count" or game.race == first_race or game.race.elapsed != 0.0 or game.race.racers[0].pos != start:
				_fail("restart")
				return
			print("T018 start, pause, resume, restart OK")
			step = 9
		9:
			if game.phase == "racing":
				if game.race.racers.size() != 6:
					_fail("race configuration")
					return
				capture.clear_buffer()
				peak = 0.0
				_key(KEY_W, true)
				step = 10
		10:
			var hero = game.race.racers[0]
			_steer(hero)
			# Muestrear la cámara cada diez pasos conservando la física a 60 Hz
			# y las entradas de teclado en cada paso intermedio.
			for i in 9:
				if game.phase != "racing":
					break
				game.clock += 1.0 / 60.0
				game.advance({0:game.command()})
				_steer(hero)
			if game.phase == "results":
				_key(KEY_W, false)
				_key(KEY_A, false)
				_key(KEY_D, false)
				if hero.finish <= 0 or hero.stage != 2 or game.race.racers.size() != 6:
					_fail("results")
					return
				if peak < 0.0001 or not is_finite(peak):
					_fail("silent or invalid audio")
					return
				print("T018 racers=6 meta=", hero.finish, " audio_peak=", peak)
				step = 11
			elif game.phase != "racing":
				_fail("unexpected race interruption")
		11:
			var forms := 0
			for actor in game.actors:
				if actor._adult:
					forms += actor._adult._forms.size()
			print("T097 modelos privados=", forms)
			_tap(KEY_V)
			step = 12
		12:
			if _opened("res://replay/replay.tscn") and game.playback and game.playback.ready:
				if game.playback.mismatch != -1:
					_fail("replay mismatch")
					return
				if game.playback.position() > 120:
					print("T097 repeticion OK, pasos=", game.playback.total)
					_tap(KEY_ESCAPE)
					step = 13
		13:
			if _opened("res://world/world.tscn"):
				game.mode = "trial"
				_tap(KEY_ENTER)
				if game.phase != "count" or game.race.racers[5].finish == 0.0:
					_fail("time trial")
					return
				_tap(KEY_ESCAPE)
				_tap(KEY_Q)
				game.mode = "practice"
				_tap(KEY_ENTER)
				step = 14
		14:
			if _opened("res://world/practice.tscn"):
				print("T097 contrarreloj y practica OK")
				_tap(KEY_ESCAPE)
				step = 15
		15:
			if _opened("res://world/world.tscn"):
				game.mode = "lan"
				_tap(KEY_ENTER)
				step = 16
		16:
			if _opened("res://net/lobby.tscn"):
				# Solo este equipo: sin tocar la red ni el cortafuegos.
				game.listen = "127.0.0.1"
				_tap(KEY_ENTER)
				step = 17
		17:
			if game.screen == game.ROOM:
				print("T097 sala LAN OK")
				_tap(KEY_ESCAPE)
				_tap(KEY_ESCAPE)
				step = 18
			elif game.screen != game.CONNECTING:
				_fail("lan room: " + game.notice)
		18:
			if _opened("res://world/world.tscn"):
				game.effects.set_muted(true)
				stopped_at = Time.get_ticks_msec()
				step = 19
		19:
			# Let the audio thread release stopped streams even under --fixed-fps.
			if Time.get_ticks_msec() - stopped_at >= 150:
				print("T018 PASS")
				set_process(false)
				get_tree().quit(0)


# La escena pedida ya está abierta y lista para recibir teclas.
func _opened(path: String) -> bool:
	var scene = get_tree().current_scene
	if not scene or scene.scene_file_path != path or not scene.is_node_ready():
		return false
	game = scene
	game.focused = true
	return true
