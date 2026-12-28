extends "res://tests/harness.gd"

func run() -> void:
	await process_frame
	var nothing = null
	nothing.missing()
