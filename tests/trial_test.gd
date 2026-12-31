extends "res://tests/harness.gd"
# Contrarreloj: marcas, fantasma y archivos dañados.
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


func drive(trial, sim, effort: float) -> void:
	var mind: Dictionary = sim.racers[0].brain.duplicate(true)
	while sim.racers[0].finish == 0.0 and sim.tick < 60000:
		var order := pilot(sim, mind)
		order.throttle *= effort
		sim.step({0: trial.take(order)})
		trial.follow(sim)


func records() -> void:
	Trial.folder = "user://prueba_contrarreloj_%d" % OS.get_process_id()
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


# Si el disco falla no se pierde la marca buena ni se anuncia otra que no existe.
func unwritable() -> void:
	var folder := Trial.folder
	Trial.folder = "user://prueba_marca_bloqueada"
	DirAccess.make_dir_recursive_absolute(Trial.folder)
	# Una carpeta con el nombre del archivo temporal impide escribirlo.
	DirAccess.make_dir_recursive_absolute(Trial.folder.path_join("4.bin.tmp"))
	var trial := Trial.new()
	var race = trial.start(4)
	var mind: Dictionary = race.racers[0].brain.duplicate(true)
	while race.racers[0].finish == 0.0 and race.tick < 60000:
		race.step({0: trial.take(pilot(race, mind))})
		trial.follow(race)
	check(trial.new_record and trial.unsaved, "se avisa de que no se ha guardado")
	check(trial.best(4).is_empty() and trial.peek(4) == 0.0, "la marca sin guardar no cuenta")
	Trial.folder = folder


func run() -> void:
	time_limit = 180.0
	records()
	unwritable()
