extends SceneTree
# Compara la ruta que elige la IA con ir siempre por tierra o siempre por mar.
# Uso: godot --headless --path . --script tests/routes/bench.gd -- NIVEL [carreras] [personajes, por ejemplo 0,1,2]
# Imprime una fila por personaje: tiempo de carrera con doce corredores, medido con las
# mismas parrillas y semillas para las tres rutas.
const Race = preload("res://tests/routes/forced_race.gd")
const Sim = preload("res://tests/bench/race_sim.gd")
const LEVELS := ["Fácil", "Normal", "Difícil"]


# Una carrera donde el personaje medido sale de un puesto distinto en cada bloque.
func race_time(character: int, level: int, index: int, route: String) -> Dictionary:
	var race = Race.new(0, level, 100 + index)
	var grid: Array = Sim.grid(index)
	for i in 12:
		race.racers[i].character = grid[i]
	var slot := grid.find(character)
	if route != "libre":
		race.routes[slot] = route
	var me: Dictionary = race.racers[slot]
	var sea := 0.0
	var hits := 0
	for tick in Sim.MAX_TICKS:
		race.advance_tick({})
		if Race.lagoon(me):
			sea += Race.TICK
		for event in race.events:
			hits += int(event.kind == "hit" and event.target == slot)
		if me.finish > 0.0:
			break
	return {"time": me.finish, "rank": race.rank_of(slot), "sea": sea, "hits": hits}


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var level := int(args[0])
	var count := int(args[1]) if args.size() > 1 else 12
	var chosen: Array = Array(args[2].split(",")).map(func(c): return int(c)) if args.size() > 2 else range(12)
	for character in chosen:
		var kind: String = Race.Base.travel_kind(character)
		var row := {}
		for route in ["tierra", "mar"]:
			row[route] = range(count).map(func(n): return race_time(character, level, n, route))
		# La IA lleva al mar a quien surfea y deja en tierra al resto (lo comprueba routes_test).
		row.libre = row.mar if kind == "water" else row.tierra
		var gain: Array = range(count).map(func(n): return row.tierra[n].time - row.mar[n].time)
		var mean := func(list): return list.reduce(func(a, b): return a + b, 0.0) / list.size()
		var average: float = mean.call(gain)
		var spread := sqrt(mean.call(gain.map(func(g): return (g - average) ** 2)) / maxf(1.0, count - 1.0))
		var of := func(route, key): return mean.call(row[route].map(func(r): return r[key]))
		print("| %s | %d | %s | %.2f | %.2f | %.2f | %+.2f ± %.2f | %.1f | %.1f / %.1f / %.1f |" % [LEVELS[level], character, kind,
			of.call("libre", "time"), of.call("tierra", "time"), of.call("mar", "time"), average, 1.96 * spread,
			of.call("libre", "sea"), of.call("libre", "rank"), of.call("tierra", "rank"), of.call("mar", "rank")])
	quit()
