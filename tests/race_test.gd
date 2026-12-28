extends "res://tests/harness.gd"
const Race = preload("res://race.gd")

func run() -> void:
	for i in range(12):
		var r = Race.new(i)
		check(r.racers[0].character == i, "personaje %d en el puesto 0" % i)
		check(r.racers.size() == 12, "doce corredores")
		r.racers[1].distance = 1.0
		r._attack(0)
		r._resolve_attack(1, Race.ATTACK_DELAY, false)
		check(r.racers[1].stun > 0.0, "el ataque del personaje %d aturde" % i)
		check(r._ai(1, 100.0).throttle == 1.0, "la IA rezagada acelera a fondo")
	var race = Race.new(7)
	race.step(1.0 / 60.0, {}, {1: {"throttle": 0.0}})
	check(race.racers[1].speed == 0 and race.racers[2].speed > 0,
		"un comando externo sustituye a la IA solo en su puesto")
	race = Race.new(7)
	for tick in range(8000):
		race.step(1.0 / 60.0, race._ai(0, race.racers[0].distance))
	for r in race.racers:
		print(r.character, " ", r.finish, " ", r.stage)
		check(r.stage == 2 and r.finish > 0 and r.distance == 2400,
			"el personaje %d termina en forma final" % r.character)
