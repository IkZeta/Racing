extends "res://tests/harness.gd"
const Sim = preload("res://tests/bench/race_sim.gd")

func run() -> void:
	var seen := {}
	for i in 12:
		var order := Sim.grid(i)
		for slot in 12:
			seen[Vector2i(slot, order[slot])] = true
	check(seen.size() == 144, "cada personaje ocupa una vez cada puesto")
	check(Sim.grid(0) != Sim.grid(12), "los bloques usan parrillas distintas")
	var first := Sim.run(Sim.grid(5))
	check(first == Sim.run(Sim.grid(5)), "la misma parrilla repite el mismo resultado")
	var ranks := first.map(func(r): return r.rank)
	ranks.sort()
	check(ranks == range(1, 13), "clasificación completa y sin repetidos")

	seen.clear()
	for i in 12:
		var order := Sim.pairs(i)
		check(order.slice(0, 6) == order.slice(6), "seis parejas")
		for slot in 12:
			seen[Vector2i(slot, order[slot])] = true
	check(seen.size() == 144, "cada personaje ocupa una vez cada puesto en las parejas")

	var digger: Dictionary = Sim.solo(5, 2, 3)[0]
	check(digger.time > 0.0 and digger.dig > 0.0 and digger.wire > 0.0 and digger.charge > 0,
		"la carrera sin rivales mide túnel, cable y descarga")
	check(digger.hits_taken == 0 and digger.juvenile > 0.0 and digger.adult > digger.juvenile, "evoluciona sin recibir golpes")
	var plain: Dictionary = Sim.solo(5, 2, 3, false)[0]
	check(plain.time > 0.0 and plain.dig == 0.0 and plain.wire == 0.0, "se puede retirar la modalidad")
