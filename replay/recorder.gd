extends "res://main.gd"
# El juego normal, que además guarda cada carrera terminada. Con V se ve la última.
# La contrarreloj y la práctica no se graban.
const Tape = preload("res://replay/tape.gd")
var folder := Tape.FOLDER
var tape
var saved_path := ""
var _taped


func advance(dt, cmd) -> void:
	var normal: bool = not get("time_trial") and not (get("tutorial") and get("tutorial").active)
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


func _unhandled_key_input(ev) -> void:
	if phase == "results" and saved_path and ev.pressed and not ev.echo and ev.keycode == KEY_V:
		get_tree().change_scene_to_file("res://replay/replay.tscn")
		return
	super(ev)
