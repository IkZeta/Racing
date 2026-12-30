extends "res://tests/harness.gd"
# Estado, contrarreloj y grabaciones de la isla sobre carreras simuladas.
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


# Piloto con memoria propia: una persona no cambia la del rival que ocupa su puesto.
func pilot(sim, mind: Dictionary) -> Dictionary:
	var r: Dictionary = sim.racers[0]
	var idle: Dictionary = r.brain
	r.brain = mind
	var order := Pilot.decide(sim, r)
	r.brain = idle
	return order


func drive(trial, sim, effort: float) -> void:
	var mind: Dictionary = sim.racers[0].brain.duplicate(true)
	while sim.racers[0].finish == 0.0 and sim.tick < 9000:
		var order := pilot(sim, mind)
		order.throttle *= effort
		sim.step({0: trial.take(order)})
		trial.follow(sim)


func records() -> void:
	Trial.folder = "user://prueba_contrarreloj"
	var trial := Trial.new()
	var sim = trial.start(2)
	check(trial.ghost == null and trial.peek(2) == 0.0, "sin récord no hay fantasma")
	drive(trial, sim, 0.8)
	var slow: float = sim.racers[0].finish
	check(slow > 0.0 and trial.new_record and trial.peek(2) == slow, "primera marca %.2f" % slow)
	# Otra partida lee el archivo y mejora la marca corriendo junto al fantasma.
	trial = Trial.new()
	check(trial.peek(2) == slow, "marca leída del archivo")
	var began := Time.get_ticks_msec()
	sim = trial.start(2)
	print("Cargar el récord: %d ms" % (Time.get_ticks_msec() - began))
	check(trial.ghost != null and trial.record.sectors.size() == 3, "fantasma con tres sectores")
	drive(trial, sim, 1.0)
	var fast: float = sim.racers[0].finish
	check(fast < slow and trial.new_record and trial.previous == slow, "marca mejorada %.2f" % fast)
	check(trial.gap(sim) < 0.0, "gana al fantasma: %.2f" % trial.gap(sim))
	sim = trial.start(2)
	drive(trial, sim, 0.8)
	check(not trial.new_record and trial.peek(2) == fast, "una vuelta peor no sustituye a la marca")
	check(trial.ghost.racers[0].finish == fast, "el fantasma repite su tiempo")
	var file := FileAccess.open(trial.path(2), FileAccess.READ_WRITE)
	file.seek(file.get_length() - 4000)
	file.store_8(77)
	file.close()
	check(Trial.new().start(2) != null and Trial.new().best(2).is_empty(), "un archivo alterado no se usa")


func tapes() -> void:
	var sim := Sim.new(5, 1, 40)
	var tape = Tape.begin(sim)
	var marks := {}
	var mind: Dictionary = sim.racers[0].brain.duplicate(true)
	while sim.racers[0].finish == 0.0 and sim.tick < 9000:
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
	check(playback.mismatch == -1 and playback.finishes.size() == 12, "misma carrera y doce llegadas")
	for at in [1500, 120, 121, 1, 119, 1500]:
		playback.seek(at)
		check(playback.race.snapshot() == marks[at], "salto exacto a %d" % at)
	var view = Perspective.new()
	for hero in 12:
		view.hero = hero
		view.copy(playback.race)
		check(view.racers[0].character == playback.race.racers[hero].character and view.original(view.seen(3)) == 3, "vista desde %d" % hero)


func run() -> void:
	states()
	records()
	tapes()
