extends "res://tests/harness.gd"
const Race = preload("res://race.gd")
const Ai = preload("res://ai.gd")
const TICK := 1.0 / 60.0


func finish(level: int, race_seed: int) -> RefCounted:
	var race = Race.new(0, level, race_seed)
	for tick in 8000:
		var lead := 0.0
		for rival in race.racers:
			lead = maxf(lead, rival.distance)
		race.step(TICK, race._ai(0, lead))
	return race


# Un corredor listo para usar habilidades, con los demás detrás.
func ready_race(level := Ai.HARD) -> RefCounted:
	var race = Race.new(0, level, 1)
	for racer in race.racers:
		racer.distance = 0.0
	race.racers[0].distance = 30.0
	race.racers[0].speed = 22.0
	return race


# Cuántas veces ordena la acción a lo largo de un minuto, sin avanzar la carrera.
func count(race, action: String) -> int:
	var total := 0
	for window in 50:
		race.elapsed = window * Ai.WINDOW
		total += int(race._ai(0, race.racers[0].distance)[action])
	return total


func run() -> void:
	var times := []
	for level in [Ai.EASY, Ai.NORMAL, Ai.HARD]:
		var race = finish(level, 7)
		var mean := 0.0
		for racer in race.racers:
			check(racer.finish > 0.0 and racer.stage == 2, "nivel %d: todos terminan en forma final" % level)
			mean += racer.finish / race.racers.size()
		times.append(mean)
		if level == Ai.NORMAL:
			check(race.racers == finish(level, 7).racers, "la misma semilla repite la carrera")
			check(race.racers != finish(level, 8).racers, "otra semilla cambia la carrera")
	check(times[0] > times[1] and times[1] > times[2], "cada nivel es más rápido que el anterior: %s" % [times])

	# Sin sesgo por puesto: mismo estado, mismo acelerador.
	for level in [Ai.EASY, Ai.NORMAL, Ai.HARD]:
		var race = Race.new(0, level, 3)
		var throttles := {}
		for i in race.racers.size():
			race.racers[i].distance = 100.0
			throttles[race._ai(i, 100.0).throttle] = true
		check(throttles.size() == 1, "nivel %d: acelerador independiente del puesto" % level)

	var behind = ready_race(Ai.EASY)
	check(behind._ai(0, 30.0).throttle < behind._ai(0, 110.0).throttle, "el piloto 0 acelera para remontar")
	var race = ready_race()
	check(count(race, "dash") > 0, "impulsa cuando está disponible")
	race.racers[0].energy = 100.0
	check(count(race, "evolve") > 0 and count(race, "dash") == 0, "evolucionar conserva la recarga de impulso")
	race.racers[0].energy = 0.0
	race.racers[0].boost = 1.0
	check(count(race, "dash") == 0, "no impulsa con un turbo activo")
	race.racers[0].boost = 0.0
	race.racers[0].dash_cd = 1.0
	check(count(race, "dash") == 0, "no impulsa durante la recarga")
	check(count(race, "attack") == 0, "no ataca sin objetivo")

	race = ready_race()
	race.racers[1].distance = 35.0
	check(count(race, "attack") > 0, "ataca a un rival cercano")
	race.racers[1].guard = 2.0
	check(count(race, "attack") == 0, "no ataca a un rival protegido")

	# Nilo es de viento: tiene ventaja sobre el agua (2) y no sobre el fuego (1).
	race = ready_race()
	race.racers[1].distance = 55.0
	check(count(race, "attack") == 0, "reserva el ataque ante un rival lejano sin ventaja")
	race.racers[1].distance = 0.0
	race.racers[2].distance = 55.0
	check(count(race, "attack") > 0, "aprovecha la ventaja elemental a distancia")

	race = ready_race()
	var before := var_to_str(race.racers)
	race._ai(0, 200.0)
	check(var_to_str(race.racers) == before, "decidir no altera la carrera")
