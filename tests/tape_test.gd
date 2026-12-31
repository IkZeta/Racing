extends "res://tests/harness.gd"
# Grabaciones: archivo, saltos exactos y vista desde los seis.
const Sim = preload("res://world/sim.gd")
const Pilot = preload("res://world/pilot.gd")
const Trial = preload("res://world/trial.gd")
const Tape = preload("res://replay/tape.gd")
const Playback = preload("res://replay/playback.gd")
const Perspective = preload("res://replay/perspective.gd")


# Piloto con memoria propia: una persona no cambia la del rival que ocupa su puesto.
func pilot(sim, mind: Dictionary) -> Dictionary:
	var r: Dictionary = sim.racers[0]
	var idle: Dictionary = r.brain
	r.brain = mind
	var order := Pilot.decide(sim, r)
	r.brain = idle
	return order


func tapes() -> void:
	var sim := Sim.new(5, 1, 40)
	var tape = Tape.begin(sim)
	var marks := {}
	var mind: Dictionary = sim.racers[0].brain.duplicate(true)
	while sim.racers[0].finish == 0.0 and sim.tick < 60000:
		var order := pilot(sim, mind)
		order.steer = clampf(order.steer + 0.1 * sin(sim.tick * 0.05), -1.0, 1.0)
		sim.step({0: order})
		tape.add(sim, {0: order})
		if sim.tick in [1, 119, 120, 121, 1500]:
			marks[sim.tick] = sim.snapshot()
	var bytes: PackedByteArray = tape.to_bytes()
	print("Repetición: %d bytes, %d pasos" % [bytes.size(), tape.ticks])
	var copy = Tape.from_bytes(bytes)
	check(copy != null and Tape.from_bytes(bytes.slice(0, -5)) == null, "lee el archivo y rechaza uno cortado")
	var playback = Playback.new(copy)
	playback.prepare()
	check(playback.mismatch == -1 and playback.finishes.size() == 6, "misma carrera y seis llegadas")
	for at in [1500, 120, 121, 1, 119, 1500]:
		playback.seek(at)
		check(playback.race.snapshot() == marks[at], "salto exacto a %d" % at)
	var view = Perspective.new()
	for hero in 6:
		view.hero = hero
		view.copy(playback.race)
		check(view.racers[0].character == playback.race.racers[hero].character and view.original(view.seen(3)) == 3, "vista desde %d" % hero)


func run() -> void:
	time_limit = 180.0
	tapes()
