extends "res://tests/harness.gd"
# Instantáneas: restaurar da la misma carrera y se rechazan datos imposibles.
const Sim = preload("res://world/sim.gd")
const Pilot = preload("res://world/pilot.gd")
const Trial = preload("res://world/trial.gd")
const Tape = preload("res://replay/tape.gd")
const Playback = preload("res://replay/playback.gd")
const Perspective = preload("res://replay/perspective.gd")


# El paso siguiente a restaurar en otra carrera tiene que ser idéntico.
func states() -> void:
	for level in 3:
		var sim := Sim.new(level * 4, level, 11 + level)
		for part in 6:
			for i in 420:
				sim.step()
			var saved := sim.snapshot()
			var other := Sim.new()
			check(other.restore(bytes_to_var(var_to_bytes(saved))) and other.snapshot() == saved, "ida y vuelta en %d" % sim.tick)
			for i in 90:
				sim.step()
				other.step()
			check(sim.snapshot() == other.snapshot(), "misma carrera tras restaurar en %d" % saved.tick)
	var good := Sim.new().snapshot()
	for change in [["character", 12], ["stage", 3], ["mode", "nada"], ["wire", 99], ["pos", Vector2(INF, 0)], ["pos", Vector2(9999, 0)],
			["speed", -1.0], ["energy", NAN], ["used", 1 << 20], ["taken", PackedByteArray()], ["incoming", {"source": 40}], ["finish", "ya"]]:
		var bad: Dictionary = good.duplicate(true)
		bad.racers[4][change[0]] = change[1]
		var sim := Sim.new(3)
		var before := sim.snapshot()
		check(not sim.restore(bad) and sim.snapshot() == before, "rechaza %s = %s" % change)
	for change in [["line", 999], ["line", -999], ["next", 999], ["route", "x"]]:
		var bad: Dictionary = good.duplicate(true)
		bad.racers[4].brain[change[0]] = change[1]
		check(not Sim.new().restore(bad), "rechaza rival con %s = %s" % change)
	check(not Sim.new().restore(null) and not Sim.new().restore({}), "rechaza otros datos")


func run() -> void:
	states()
