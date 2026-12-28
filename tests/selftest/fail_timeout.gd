extends "res://tests/harness.gd"

func run() -> void:
	time_limit = 1.0
	await create_timer(600.0).timeout
