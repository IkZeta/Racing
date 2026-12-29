extends "res://main.gd"
# El juego normal, que además guarda cada carrera terminada. Con V se ve la última.
# La contrarreloj y la práctica no se graban.
const Tape = preload("res://replay/tape.gd")
var folder := Tape.FOLDER
var tape
var saved_path := ""
var _taped


# El escaparate privado pertenece solo a la carrera normal. Los modos derivados
# conservan su propio estado de cámara, jugador y simulación.
func _ready() -> void:
	super()
	if roster[1]._adult != null:
		selected = 1
		preview_stage = 2
		restart("title")


func restart(state) -> void:
	saved_path = ""
	tape = null
	_taped = null
	super(state)


func advance(dt, cmd) -> void:
	var normal: bool = not time_trial and not tutorial.active and not folder.is_empty()
	if normal and race != _taped:
		_taped = race
		saved_path = ""
		tape = Tape.begin(race)
	super(dt, cmd)
	if not normal or tape == null:
		return
	if not tape.add(race, {0: cmd}):
		tape = null
	elif phase == "results":
		saved_path = tape.save(folder)
		tape = null


func _open_world() -> void:
	get_tree().change_scene_to_file("res://world/world.tscn")


func _open_mode(replay: bool) -> void:
	get_tree().change_scene_to_file("res://replay/replay.tscn" if replay else "res://practice/practice.tscn")


func _unhandled_key_input(ev) -> void:
	if focused and settings.visible:
		settings.handle(ev)
		return
	if focused and not controls_menu.visible and phase in ["title","paused"] and ev.pressed and not ev.echo and ev.keycode == KEY_F2:
		show_pad = false
		settings.open()
		return
	if focused and not controls_menu.visible and ev.pressed and not ev.echo:
		if phase == "title" and ev.keycode == KEY_L:
			get_tree().change_scene_to_file("res://net/lobby.tscn")
			return
		if phase == "title" and ev.keycode == KEY_K:
			_open_world()
			return
		if phase == "title" and ev.keycode in [KEY_H, KEY_J]:
			_open_mode(ev.keycode == KEY_H)
			return
		if phase == "results" and saved_path and ev.keycode == KEY_V:
			_open_mode(true)
			return
	super(ev)


func _input(ev) -> void:
	if focused and settings.visible:
		if not ev is InputEventKey:
			settings.handle(ev)
		return
	if focused and not controls_menu.visible and phase in ["title","paused"]:
		var rect: Rect2 = settings.TITLE if phase == "title" else settings.PAUSE
		var pad: bool = ev is InputEventJoypadButton and ev.pressed and ev.button_index == JOY_BUTTON_LEFT_STICK
		if pad or (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and rect.has_point(ev.position)):
			show_pad = pad
			settings.open()
			return
	if focused and not controls_menu.visible:
		if ev is InputEventJoypadButton and ev.pressed:
			if phase == "title" and ev.button_index == JOY_BUTTON_RIGHT_STICK:
				get_tree().change_scene_to_file("res://net/lobby.tscn")
				return
			if phase == "title" and ev.button_index in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN]:
				_open_mode(ev.button_index == JOY_BUTTON_DPAD_UP)
				return
			if phase == "results" and saved_path and ev.button_index == JOY_BUTTON_Y:
				_open_mode(true)
				return
		if phase == "title" and ev is InputEventJoypadMotion and ev.axis == JOY_AXIS_TRIGGER_LEFT and ev.axis_value > 0.6:
			_open_world()
			return
		if phase == "title" and ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			if Hud.WORLD_RECT.has_point(ev.position):
				_open_world()
				return
			if not time_trial and Rect2(470,433,243,56).has_point(ev.position):
				toggle_free()
				return
			if Rect2(534, 670, 162, 38).has_point(ev.position):
				get_tree().change_scene_to_file("res://net/lobby.tscn")
				return
			if Rect2(65, 670, 225, 38).has_point(ev.position):
				_open_mode(true)
				return
			if Rect2(325, 670, 180, 38).has_point(ev.position):
				_open_mode(false)
				return
	super(ev)
