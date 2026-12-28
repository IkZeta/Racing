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
