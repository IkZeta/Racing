extends "res://tests/harness.gd"
# Comparativa de corredores. La lanza tests/bench/run.sh, que reparte las carreras:
#   -- simular <piloto> <nivel> <parrilla> <inicio> <fin> <archivo.json>
#   -- informe <piloto> <nivel> <parrilla> <archivo.json>...
# Remontada: ganar al menos 4 posiciones entre el final de la vuelta 1 y la meta.
const Sim = preload("res://tests/bench/race_sim.gd")
const Hud = preload("res://hud.gd")
const COMEBACK := 4
const GRIDS := ["especies", "parejas"]
const KINDS := {"air": "Vuelo", "water": "Surf", "dig": "Túnel", "wire": "Túnel y cable"}
const LEVELS := ["facil", "normal", "dificil"]


func run() -> void:
	time_limit = 600.0
	var args := OS.get_cmdline_user_args()
	if args.size() == 7 and args[0] == "simular":
		_simulate(args[1], args[2], args[3], int(args[4]), int(args[5]), args[6])
	elif args.size() >= 5 and args[0] == "informe":
		_report(args[1], args[2], args[3], args.slice(4))
	else:
		check(false, "argumentos no válidos, usa tests/bench/run.sh")


func _simulate(pilot: String, level: String, kind: String, from: int, to: int, path: String) -> void:
	check(kind in GRIDS, "parrilla desconocida: " + kind)
	check(pilot in ["ai", "constante", "recto", "solo", "sinviaje"], "piloto desconocido: " + pilot)
	check(level in LEVELS, "nivel desconocido: " + level)
	var records := []
	for i in range(from, to):
		if pilot in ["solo", "sinviaje"]:
			records.append_array(Sim.solo(i % 12, LEVELS.find(level), floori(i / 12.0), pilot == "solo"))
			check(records[-1].time > 0.0, "carrera %d sin terminar" % i)
			continue
		var pilot_slot := (floori(i / 12.0) + i) % 12
		for record in Sim.run(Sim.grid(i) if kind == "especies" else Sim.pairs(i), pilot, pilot_slot, LEVELS.find(level), i):
			check(record.time > 0.0, "carrera %d sin terminar" % i)
			if pilot == "ai" or record.slot == pilot_slot:
				records.append(record)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(records))
	file.close()


func _report(pilot: String, level: String, kind: String, paths: Array) -> void:
	var all := []
	for path in paths:
		all.append_array(JSON.parse_string(FileAccess.get_file_as_string(path)))
	var races := all.size() / (12 if pilot == "ai" else 1)
	print("\nPiloto: %s. Nivel: %s. Parrilla: %s. Carreras: %d.\n" % [pilot, level, kind, races])
	if pilot in ["solo", "sinviaje"]:
		_travel_table("Personaje", all, func(r): return int(r.character), func(k): return Hud.NAMES[k])
		return
	if pilot != "ai":
		_table("Piloto", all, func(_r): return 0, func(_k): return pilot)
	_table("Personaje", all, func(r): return int(r.character), func(k): return Hud.NAMES[k])
	_table("Modalidad", all, _kind_of, func(k): return KINDS[k])
	_table("Puesto de salida", all, func(r): return int(r.slot), func(k): return str(k))
	_travel_table("Personaje", all, func(r): return int(r.character), func(k): return Hud.NAMES[k])
	_travel_table("Modalidad", all, _kind_of, func(k): return KINDS[k])


func _kind_of(record: Dictionary) -> String:
	var id := int(record.character)
	return "wire" if id in Sim.Race.WIRE_CHARACTERS else Sim.Race.travel_kind(id)


func _group(records: Array, key: Callable) -> Dictionary:
	var groups := {}
	for record in records:
		var k = key.call(record)
		if not groups.has(k):
			groups[k] = []
		groups[k].append(record)
	return groups


# Medias por carrera: evoluciones, segundos en cada modalidad y sinergias.
func _travel_table(title: String, records: Array, key: Callable, label: Callable) -> void:
	var groups := _group(records, key)
	var fields := ["time", "juvenile", "adult", "air", "water", "dig", "wire", "gust", "tide", "ember", "charge", "block", "dodge"]
	print("| %s | Tiempo (s) | Juvenil (s) | Adulta (s) | Vuelo (s) | Surf (s) | Túnel (s) | Cable (s) | Viento | Marea | Fuego | Rayo | Bloqueos | Esquivas |" % title)
	print("|" + "---|".repeat(fields.size() + 1))
	var keys := groups.keys()
	keys.sort()
	for k in keys:
		var line := "| %s |" % label.call(k)
		for field in fields:
			var sum := 0.0
			for r in groups[k]:
				sum += r[field]
			line += (" %.2f |" if field == "time" else " %.1f |") % (sum / groups[k].size())
		print(line)
	print("")


func _table(title: String, records: Array, key: Callable, label: Callable) -> void:
	var groups := _group(records, key)
	print("| %s | Victorias | Podios | Posición media (±IC 95 %%) | Tiempo medio (s) | Remontadas | Golpes | Rocas |" % title)
	print("|---|---|---|---|---|---|---|---|")
	var keys := groups.keys()
	keys.sort()
	for k in keys:
		var rows: Array = groups[k]
		var n := float(rows.size())
		var sum := {"win": 0.0, "podium": 0.0, "rank": 0.0, "square": 0.0, "time": 0.0, "back": 0.0, "hits": 0.0, "rocks": 0.0}
		for r in rows:
			sum.win += float(r.rank == 1)
			sum.podium += float(r.rank <= 3)
			sum.rank += r.rank
			sum.square += r.rank * r.rank
			sum.time += r.time
			sum.back += float(r.lap_rank - r.rank >= COMEBACK)
			sum.hits += r.hits_taken
			sum.rocks += r.rocks
		var mean: float = sum.rank / n
		var error := 1.96 * sqrt(maxf(0.0, sum.square / n - mean * mean) / n)
		print("| %s | %.1f %% | %.1f %% | %.2f ± %.2f | %.2f | %.1f %% | %.1f | %.2f |" % [label.call(k),
			100 * sum.win / n, 100 * sum.podium / n, mean, error, sum.time / n,
			100 * sum.back / n, sum.hits / n, sum.rocks / n])
	print("")
