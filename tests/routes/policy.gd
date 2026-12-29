extends SceneTree
# Compara carreras enteras: los doce eligen ruta o los doce usan la regla fija anterior
# (surf por mar y el resto por carretera). Mismas parrillas y semillas.
# Uso: godot --headless --path . --script tests/routes/policy.gd -- NIVEL [carreras] [libre]
const Race = preload("res://tests/routes/forced_race.gd")
const Base = preload("res://race.gd")
const Sim = preload("res://tests/bench/race_sim.gd")
const LEVELS := ["Fácil", "Normal", "Difícil"]
const KINDS := {"air": "vuelo", "water": "surf", "dig": "túnel"}


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var level := int(args[0])
	var count := int(args[1]) if args.size() > 1 else 24
	var free := "libre" in args
	var rows := {}
	for kind in KINDS:
		rows[kind] = {"fija": [], "elige": [], "mar": 0, "aros": 0, "puente": 0, "vueltas": 0, "rocas": 0}
	var spread := {"fija": [], "elige": []}
	for n in count:
		var grid: Array = Sim.grid(n)
		for policy in ["fija", "elige"]:
			var race = Race.new(0, level, 100 + n, free)
			for i in 12:
				race.racers[i].character = grid[i]
				if policy == "fija":
					race.routes[i] = {"bay": "mar" if Base.travel_kind(grid[i]) == "water" else "tierra", "forest": "calzada"}
			_run(race, rows, policy)
			var times: Array = race.racers.map(func(r): return r.finish)
			spread[policy].append(times.max() - times.min())
	for kind in KINDS:
		var row: Dictionary = rows[kind]
		var gain: Array = range(row.fija.size()).map(func(k): return row.fija[k] - row.elige[k])
		var mean := _mean(gain)
		var error := 1.96 * sqrt(_mean(gain.map(func(g): return (g - mean) ** 2)) / maxf(1.0, gain.size() - 1.0))
		print("| %s%s | %s | %.2f | %.2f | %+.2f ± %.2f | %d %% | %d %% | %d %% | %d |" % [LEVELS[level], ", libre" if free else "", KINDS[kind],
			_mean(row.fija), _mean(row.elige), mean, error, roundi(100.0 * row.mar / row.vueltas), roundi(100.0 * row.aros / row.vueltas), roundi(100.0 * row.puente / row.vueltas), row.rocas])
	print("%s: entre el primero y el último, %.2f s → %.2f s" % [LEVELS[level], _mean(spread.fija), _mean(spread.elige)])
	quit()


func _run(race, rows: Dictionary, policy: String) -> void:
	var on := []
	on.resize(12)
	on.fill("")
	while race.tick < Sim.MAX_TICKS and race.racers.any(func(r): return r.finish == 0.0):
		race.advance_tick({})
		if policy == "fija":
			continue
		for event in race.events:
			if event.kind == "hit" and event.source == event.target:
				rows[Base.travel_kind(race.racers[event.target].character)].rocas += 1
		for i in 12:
			var r: Dictionary = race.racers[i]
			var now := ""
			if r.lane < -11.0:
				now = "puente"
			elif r.lane > 7.0:
				now = "aros" if r.piloting else "mar"
			# Una ruta por visita: caer al agua durante el vuelo cuenta como la misma.
			if now and on[i].is_empty():
				rows[Base.travel_kind(r.character)][now] += 1
			on[i] = now
	for r in race.racers:
		var row: Dictionary = rows[Base.travel_kind(r.character)]
		row[policy].append(r.finish)
		if policy == "elige":
			row.vueltas += Race.LAPS


func _mean(list: Array) -> float:
	return list.reduce(func(a, b): return a + b, 0.0) / list.size()
