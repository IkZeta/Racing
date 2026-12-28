extends "res://tests/harness.gd"

const Race = preload("res://race.gd")


func run() -> void:
	var sim = Race.new(2)
	var me: Dictionary = sim.racers[0]
	me.merge({"distance": 67.0, "lane": 3.4, "speed": 25.0, "stage": 2}, true)
	var land: Dictionary = sim.racers[1]
	land.merge({"distance": 67.0, "lane": -3.4, "speed": 25.0, "stage": 2}, true)
	var crossings := 0
	var wet := false
	var restored := false
	var path := [10.0, 0.0, 14.0, 0.0]
	var index := 0
	for tick in 420:
		var target: float = path[index]
		if absf(me.lane - target) < 0.4 and index < 3:
			index += 1
		var order := {"throttle": 1.0, "steer": clampf((target - me.lane) * 1.5, -1.0, 1.0)}
		sim.advance_tick({0: order, 1: {"throttle": 1.0}})
		check(not Race.lagoon(land), "la carretera nunca obliga a entrar al agua")
		if Race.lagoon(me) != wet:
			wet = not wet
			crossings += 1
		if me.lane > 9.0 and not restored:
			check(Race.travel_mode(me) == "water", "surf sin activar impulso")
			var copy = Race.new()
			check(copy.restore(sim.snapshot()) and copy.racers[0].lane == me.lane, "restaurar en mar abierto")
			restored = true
		if me.distance >= 205.0:
			break
	check(crossings == 4 and restored, "entrar y salir del agua dos veces")
	check(me.distance >= 205 and me.lane <= Race.EDGE and not wet, "regreso a tierra")
	var shore = Race.new()
	var swimmer: Dictionary = shore.racers[0]
	swimmer.merge({"distance": 144.0, "lane": 22.0, "speed": 24.0}, true)
	for tick in 240:
		var before: float = swimmer.lane
		shore.advance_tick({0: {"steer": 1.0, "throttle": 1.0}})
		check(absf(swimmer.lane - before) < 0.38, "retorno continuo por la orilla")
	check(swimmer.lane <= Race.EDGE, "regreso por el extremo de la bahía")
