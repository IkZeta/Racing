extends "res://world/world.gd"
# Reproductor de carreras. Hereda de world.gd el mundo, la cámara y los efectos, y le
# da como carrera una vista de la grabación desde el corredor elegido.
# Uso e integración: replay/README.md
const Playback = preload("res://replay/playback.gd")
const Perspective = preload("res://replay/perspective.gd")
const Overlay = preload("res://replay/overlay.gd")
const SPEEDS := [0.5, 1.0, 2.0]
const JUMP := 300
# Tiempo por fotograma para preparar la grabación sin congelar la ventana.
const BUDGET_MS := 12

var playback
var speed := 1.0
var hero := 0
var folder: String = Tape.folder
var view := Perspective.new()
var file := ""
var notice := ""
var _debt := 0.0


func _init() -> void:
	ui.free()
	ui = Overlay.new()
	mode = "replay"


func _ready() -> void:
	view.pull = _pull
	super()
	phase = "paused"
	get_window().files_dropped.connect(func(paths): open_file(paths[0]))
	var asked: String = Tape.asked
	Tape.asked = ""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--repeticion="):
			asked = argument.trim_prefix("--repeticion=")
	if asked.is_empty():
		var files := Tape.saved(folder)
		if not files.is_empty():
			asked = files[-1]
	if asked.is_empty() or not open_file(asked):
		var problem := notice
		exhibition()
		notice = problem if problem else "Sin repeticiones guardadas. Carrera de muestra."


func open_file(path: String) -> bool:
	var tape = Tape.read(path)
	if tape == null:
		notice = "No se puede leer %s" % path.get_file()
		ui.queue_redraw()
		return false
	file = path
	play(tape)
	return true


# Carrera solo con IA para probar el reproductor sin haber grabado nada.
func exhibition() -> void:
	var tape = Tape.begin(Sim.new(randi() % 12, 1, randi()))
	tape.add(Sim.new(), {})
	file = ""
	play(tape)


func play(tape) -> void:
	playback = Playback.new(tape)
	notice = ""
	phase = "paused"
	speed = 1.0
	watch(0)


func ready_to_play() -> bool:
	return playback != null and playback.ready


func _new_race(_state: String):
	return view


func _mute() -> void:
	effects.set_muted(not effects.muted)


func _exit() -> void:
	open_scene("res://world/world.tscn")


func watch(slot: int) -> void:
	hero = posmod(slot, view.racers.size())
	view.hero = hero
	colors = range(view.racers.size()).map(func(i): return Screen.COLORS[playback.race.racers[view.original(i)].character])
	message_left = 0.0
	_refresh()


func seek(target: int) -> void:
	if not ready_to_play():
		return
	playback.seek(target)
	message_left = 0.0
	_refresh()


func set_playing(on: bool) -> void:
	if not ready_to_play() or on == (phase == "racing"):
		return
	if on:
		if playback.position() >= playback.total:
			seek(0)
		phase = "racing"
	else:
		_pause()
	ui.queue_redraw()


func set_speed(index: int) -> void:
	speed = SPEEDS[clampi(index, 0, SPEEDS.size() - 1)]
	ui.queue_redraw()


# Salto: sin puntos intermedios, efectos ni sonidos del momento anterior.
func _refresh() -> void:
	clock = playback.position() * Sim.TICK
	_debt = 0.0
	view.forget()
	speed_mix.stop()
	effects.stop_audio()
	effects.clear_fx()
	view.copy(playback.race)
	# Los avisos de sector y los adelantamientos son del jugador que corrió, no de la vista.
	sheet.start(view)
	sheet.sectors = [{}, {}, {}]
	evolution_age = 9.0
	impulse_age = 1.0
	hold = 0.0
	update_view(0.0)


func _pull(_command: Dictionary) -> void:
	view.remember(playback.race)
	playback.advance()
	view.copy(playback.race)


func _physics_process(dt: float) -> void:
	ui.queue_redraw()
	var heat := 0.5 if phase == "racing" else 0.0
	score.update(phase, heat, false, 0.0, effects.muted, dt)
	if playback == null:
		return
	if not playback.ready:
		if playback.prepare(BUDGET_MS):
			if playback.mismatch >= 0:
				notice = "Grabada con otras reglas: puede no coincidir desde %s" % ui.timer(playback.mismatch * Sim.TICK)
			watch(hero)
			set_playing(focused)
		ui.queue_redraw()
		return
	if phase != "racing":
		return
	clock += dt * speed
	message_left -= dt * speed
	_debt += speed
	while _debt >= 1.0 and phase == "racing":
		_debt -= 1.0
		if playback.position() >= playback.total:
			_pause()
			break
		# advance() de world.gd avanza un tick y lanza sus avisos, sonidos y efectos.
		advance({0: playback.orders().get(hero, {})})
		if phase == "results":
			phase = "racing"
	if speed < 1.0:
		# Se muestra con un tick de retraso para tener siempre dos puntos entre los que mezclar.
		view.copy(playback.race, _debt)
	update_view(dt * speed)


func _step_once(direction: int) -> void:
	set_playing(false)
	seek(playback.position() + direction)


func _next_file(direction: int) -> void:
	var files := Tape.saved(folder)
	if not files.is_empty():
		open_file(files[posmod(files.find(file) + direction, files.size())])


func _unhandled_key_input(ev) -> void:
	if not ev.pressed or playback == null:
		return
	show_pad = false
	match ev.keycode:
		KEY_LEFT: seek(playback.position() - JUMP)
		KEY_RIGHT: seek(playback.position() + JUMP)
		KEY_COMMA: _step_once(-1)
		KEY_PERIOD: _step_once(1)
	if ev.echo:
		return
	match ev.keycode:
		KEY_SPACE: set_playing(phase != "racing")
		KEY_1, KEY_KP_1: set_speed(0)
		KEY_2, KEY_KP_2: set_speed(1)
		KEY_3, KEY_KP_3: set_speed(2)
		KEY_A, KEY_UP: watch(hero - 1)
		KEY_D, KEY_DOWN: watch(hero + 1)
		KEY_HOME: seek(0)
		KEY_END: seek(playback.total)
		KEY_PAGEUP: _next_file(-1)
		KEY_PAGEDOWN: _next_file(1)
		KEY_N: exhibition()
		KEY_M: _mute()
		KEY_ESCAPE: _exit()


func _input(ev) -> void:
	if not focused:
		return
	if ev is InputEventJoypadButton and ev.pressed and ev.button_index == JOY_BUTTON_B:
		_exit()
		return
	if not ready_to_play():
		return
	if ev is InputEventJoypadButton and ev.pressed:
		show_pad = true
		match ev.button_index:
			JOY_BUTTON_A, JOY_BUTTON_START: set_playing(phase != "racing")
			JOY_BUTTON_DPAD_LEFT: seek(playback.position() - JUMP)
			JOY_BUTTON_DPAD_RIGHT: seek(playback.position() + JUMP)
			JOY_BUTTON_DPAD_UP: watch(hero - 1)
			JOY_BUTTON_DPAD_DOWN: watch(hero + 1)
			JOY_BUTTON_LEFT_SHOULDER: set_speed(SPEEDS.find(speed) - 1)
			JOY_BUTTON_RIGHT_SHOULDER: set_speed(SPEEDS.find(speed) + 1)
	elif ev is InputEventMouse and (ev is InputEventMouseButton or ev is InputEventMouseMotion):
		var clicked: bool = ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT
		var dragged: bool = ev is InputEventMouseMotion and ev.button_mask & MOUSE_BUTTON_MASK_LEFT
		if (clicked or dragged) and Overlay.BAR_AREA.has_point(ev.position):
			seek(roundi(playback.total * (ev.position.x - Overlay.BAR.position.x) / Overlay.BAR.size.x))
		elif clicked and Overlay.PLAY.has_point(ev.position):
			set_playing(phase != "racing")
		elif clicked:
			for i in SPEEDS.size():
				if Overlay.speed_rect(i).has_point(ev.position):
					set_speed(i)
			for row in view.racers.size():
				if Overlay.row_rect(row).has_point(ev.position):
					watch(ui.standings()[row])
