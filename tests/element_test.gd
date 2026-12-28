extends "res://tests/harness.gd"
const Race = preload("res://race.gd")
const TICK := 1.0 / 60.0


func duel(attacker: int, defender: int) -> RefCounted:
	var race = Race.new(attacker)
	race.racers[0].distance = 100.0
	race.racers[1].distance = 105.0
	race.racers[1].character = defender
	return race


func elements() -> void:
	# Los defensores 3, 4 y 5 comparten elementos con 0, 1 y 2.
	# Filas por atacante, columnas por defensor. Ninguno modifica el daño.
	var durations := [
		[0.4, 0.4, 0.65],
		[0.65, 0.4, 0.4],
		[0.4, 0.65, 0.4],
	]
	for attacker in range(3):
		for defender in range(3):
			var race = duel(attacker, defender + 3)
			race._attack(0)
			race._resolve_attack(1, Race.ATTACK_DELAY, false)
			check(is_equal_approx(race.racers[1].stun, durations[attacker][defender]),
				"duración del golpe de %d contra %d" % [attacker, defender + 3])


func protection(race: RefCounted, seconds: float, label: String) -> void:
	var target: Dictionary = race.racers[1]
	check(is_equal_approx(target.guard, seconds), label + ": duración inicial")
	# Un segundo atacante evita confundir la inmunidad con la recarga del primero.
	race.racers[2].distance = 101.0
	for tick in range(roundi(seconds / TICK) - 1):
		race._act(1, TICK, {})
	check(target.guard > 0.0 and target.stun == 0.0, label + ": último tick protegido")
	race.events.clear()
	race._act(2, TICK, {"attack": true})
	check(race.events.is_empty() and race.racers[2].attack_cd == 0.0,
		label + ": golpe bloqueado sin gastar recarga")
	# Margen de un tick para el redondeo de los temporizadores.
	race._act(1, TICK, {})
	race._act(1, TICK, {})
	check(target.guard == 0.0, label + ": protección agotada")
	race._act(2, TICK, {"attack": true})
	check(not target.incoming.is_empty(), label + ": aviso tras la protección")
	if not target.incoming.is_empty():
		race._resolve_attack(1, Race.ATTACK_DELAY, false)
	check(target.stun > 0.0 and race.racers[2].attack_cd > 0.0, label + ": vulnerable otra vez")


func run() -> void:
	elements()
	var race = duel(0, 5)
	race._attack(0)
	race._resolve_attack(1, Race.ATTACK_DELAY, false)
	protection(race, 2.2, "inmunidad tras impacto")

	race = duel(0, 1)
	race._act(1, TICK, {"dash": true})
	protection(race, 1.0, "escudo al correr")

	race = duel(0, 2)
	race._act(1, TICK, {"dash": true})
	check(race.racers[1].guard == 0.0, "el impulso normal no concede escudo")

	# El escudo protege frente a ataques, pero la roca conserva su efecto.
	race = Race.new(1)
	var idle := {}
	for i in range(1, race.racers.size()):
		idle[i] = {}
	var runner: Dictionary = race.racers[0]
	runner.distance = 70.9
	runner.speed = 22.0
	race.step(TICK, {"dash": true, "throttle": 1.0}, idle)
	check(is_equal_approx(runner.stun, 0.55) and runner.boost == 0.0,
		"la roca aturde y cancela el impulso con escudo")
