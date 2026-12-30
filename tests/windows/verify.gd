extends Node

var game
var capture := AudioEffectCapture.new()
var peak := 0.0
var frames := 0
var step := 0
var paused_at := 0.0
var start := Vector2.ZERO
var first_race
var road := PackedVector2Array()
var waypoint := 0
var stopped_at := 0

func _ready() -> void:
	process_priority = 100
	AudioServer.add_bus_effect(0, capture)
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

# Conducir por la carretera hasta la meta solo con el teclado.
func _steer(hero: Dictionary) -> void:
	if waypoint == 0:
		road = game.Map.highway()
	while waypoint < road.size() - 1 and hero.pos.distance_to(road[waypoint]) < 9.0:
		waypoint += 1
	var turn := wrapf(game.Map.bearing(hero.pos, road[waypoint]) - hero.heading, -PI, PI)
	_key(KEY_A, turn < -0.05)
	_key(KEY_D, turn > 0.05)


func _process(_delta: float) -> void:
	frames += 1
	if frames > 13000:
		_fail("timeout step=%d" % step)
		return
	if frames < 3:
		return
	if not game:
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
				if game.race.racers.size() != 12:
					_fail("race configuration")
					return
				capture.clear_buffer()
				peak = 0.0
				_key(KEY_W, true)
				step = 10
		10:
			var hero = game.race.racers[0]
			_steer(hero)
			if game.phase == "results":
				_key(KEY_W, false)
				_key(KEY_A, false)
				_key(KEY_D, false)
				if hero.finish <= 0 or game.race.racers.size() != 12:
					_fail("results")
					return
				if peak < 0.0001 or not is_finite(peak):
					_fail("silent or invalid audio")
					return
				print("T018 racers=12 meta=", hero.finish, " audio_peak=", peak)
				game.effects.set_muted(true)
				stopped_at = Time.get_ticks_msec()
				step = 11
			elif game.phase != "racing":
				_fail("unexpected race interruption")
		11:
			# Let the audio thread release stopped streams even under --fixed-fps.
			if Time.get_ticks_msec() - stopped_at >= 150:
				print("T018 PASS")
				set_process(false)
				get_tree().quit(0)
