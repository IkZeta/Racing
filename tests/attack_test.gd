extends "res://tests/harness.gd"
const Race = preload("res://race.gd")
const TICK := 1.0 / 60.0


# Atacante en 100 m. Cada rival es [distancia por delante, escudo, meta].
# El resto queda detrás, fuera de la selección.
func duel(rivals: Array, character := 0) -> RefCounted:
	var race = Race.new(character)
	for racer in race.racers:
		racer.distance = 0.0
	race.racers[0].distance = 100.0
	for i in rivals.size():
		var rival: Dictionary = race.racers[i + 1]
		rival.distance = 100.0 + rivals[i][0]
		rival.guard = rivals[i][1]
		rival.finish = rivals[i][2]
	return race


func expect_target(label: String, rivals: Array, expected: int, character := 0) -> void:
	var race = duel(rivals, character)
	check(race.attack_target(0) == expected, label + ": objetivo anticipado")
	check(race.events.is_empty() and race.racers[0].attack_cd == 0.0, label + ": consulta sin disparar")
	race._attack(0)
	var targets := []
	for event in race.events:
		if event.kind == "attack":
			targets.append(event.target)
	check(targets == ([] if expected == -1 else [expected]), "%s: objetivos %s" % [label, targets])
	for i in range(1, race.racers.size()):
		check(race.racers[i].incoming.is_empty() == (i != expected), "%s: aviso al puesto %d" % [label, i])
		if not race.racers[i].incoming.is_empty():
			race._resolve_attack(i, Race.ATTACK_DELAY, false)
		check((race.racers[i].stun > 0.0) == (i == expected), "%s: aturdimiento del puesto %d" % [label, i])
	check((race.racers[0].attack_cd > 0.0) == (expected != -1), "%s: recarga" % label)
	if expected == -1:
		check(race.events.is_empty(), "%s: sin eventos" % label)


func run() -> void:
	# Regresión: un rival protegido no debe anular el ataque.
	expect_target("protegido cerca, vulnerable detrás", [[5.0, 2.0, 0.0], [8.0, 0.0, 0.0]], 2)
	expect_target("dos protegidos", [[3.0, 2.0, 0.0], [5.0, 0.1, 0.0], [9.0, 0.0, 0.0]], 3)
	expect_target("el orden de los puestos no influye", [[20.0, 0.0, 0.0], [5.0, 2.0, 0.0], [12.0, 0.0, 0.0]], 3)
	expect_target("vulnerable cerca, protegido lejos", [[5.0, 0.0, 0.0], [8.0, 2.0, 0.0]], 1)
	expect_target("ignora a quien ya llegó", [[5.0, 0.0, 90.0], [8.0, 0.0, 0.0]], 2)

	expect_target("sin rivales delante", [], -1)
	expect_target("todos protegidos", [[5.0, 2.0, 0.0], [8.0, 2.0, 0.0]], -1)
	expect_target("vulnerable fuera de alcance", [[5.0, 2.0, 0.0], [30.1, 0.0, 0.0]], -1)
	expect_target("límite de alcance", [[30.0, 0.0, 0.0]], 1)
	expect_target("alcance ampliado del personaje 3", [[5.0, 2.0, 0.0], [42.0, 0.0, 0.0]], 2, 3)
	expect_target("fuera del alcance ampliado", [[42.1, 0.0, 0.0]], -1, 3)

	# La misma regla a través de step(), como en una carrera.
	var race = duel([[5.0, 2.0, 0.0], [8.0, 0.0, 0.0]])
	var idle := {}
	for i in range(1, race.racers.size()):
		idle[i] = {}
	race.step(TICK, {"attack": true}, idle)
	check(race.racers[2].stun == 0.0 and not race.racers[2].incoming.is_empty(), "avisar antes de aturdir")
	for tick in range(roundi(Race.ATTACK_DELAY / TICK) - 1):
		race.step(TICK, {}, idle)
	check(race.racers[1].stun == 0.0 and race.racers[2].stun > 0.0, "ataque desde step()")

	# Comportamiento acordado: el escudo no protege de las rocas.
	race = duel([])
	race.racers[0].distance = 70.9
	race.racers[0].speed = 22.0
	race.racers[0].guard = 2.0
	race.step(TICK, {"throttle": 1.0}, idle)
	check(race.racers[0].stun == 0.55, "la roca aturde aunque haya escudo")
