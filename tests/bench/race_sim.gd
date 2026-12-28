extends RefCounted
# Una carrera completa sin gráficos, con parrilla y piloto configurables.
const Race = preload("res://race.gd")
const Ai = preload("res://ai.gd")
const COUNT := 12
const TICK := 1.0 / 60.0
const MAX_TICKS := 12000


# Parrilla equilibrada: cada bloque de 12 carreras baraja los personajes con una
# semilla y los rota, de modo que todos pasan una vez por cada puesto.
static func grid(race_index: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1000 + floori(race_index / float(COUNT))
	var order := range(COUNT)
	for i in range(COUNT - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var kept = order[i]
		order[i] = order[j]
		order[j] = kept
	var shift := race_index % COUNT
	return order.slice(shift) + order.slice(0, shift)


# Las 6 parejas del menú: seis personajes seguidos, repetidos en la segunda mitad.
# En 12 carreras cada personaje pasa por todos los puestos que puede ocupar.
static func pairs(race_index: int) -> Array:
	var half := range(6).map(func(i): return (race_index + i) % COUNT)
	return half + half


# Un personaje sin rivales. Con travel = false se le retiran vuelo, túnel, surf y cable,
# para medir qué aporta su modalidad. El surf libre de la laguna no se puede retirar.
static func solo(character: int, level: int, race_seed: int, travel := true) -> Array:
	var race = Race.new(character, level, race_seed)
	# Un corredor que ya ha terminado no se mueve, no ataca y no es objetivo.
	for i in range(1, COUNT):
		race.racers[i].finish = 0.001
	var record := _record(0, character)
	for tick in MAX_TICKS:
		race.advance_tick({})
		if not travel:
			race.racers[0].travel_left = 0.0
			race.racers[0].wire = {}
		_observe(race, [record])
		if race.racers[0].finish > 0.0:
			break
	record.time = race.racers[0].finish
	return [record]


static func _record(slot: int, character: int) -> Dictionary:
	return {"slot": slot, "character": character, "lap_rank": 0, "rank": 0, "time": 0.0,
		"hits_taken": 0, "rocks": 0, "juvenile": 0.0, "adult": 0.0, "air": 0.0, "water": 0.0, "dig": 0.0,
		"wire": 0.0, "gust": 0, "tide": 0, "ember": 0, "charge": 0, "block": 0, "dodge": 0}


# Segundos en cada modalidad, momento de cada evolución y sinergias activadas.
static func _observe(race, records: Array) -> void:
	for event in race.events:
		if event.target >= records.size():
			continue
		var record: Dictionary = records[event.target]
		match event.kind:
			"hit": record["rocks" if event.source == event.target else "hits_taken"] += 1
			"evolve": record["juvenile" if race.racers[event.target].stage == 1 else "adult"] = race.elapsed
			"gust", "tide", "ember", "charge", "block", "dodge": record[event.kind] += 1
	for record in records:
		var mode: String = Race.travel_mode(race.racers[record.slot])
		if mode:
			record[mode] += TICK


# pilot: "ai", "constante" (trazada de la IA, habilidades sin pausa) o "recto" (solo W).
# Devuelve un registro por puesto de salida.
static func run(characters: Array, pilot := "ai", pilot_slot := 0,
		level := Ai.NORMAL, race_seed := 0) -> Array:
	var race = Race.new(0, level, race_seed)
	var records := []
	for i in COUNT:
		race.racers[i].character = characters[i]
		records.append(_record(i, characters[i]))
	for tick in MAX_TICKS:
		var lead := 0.0
		for racer in race.racers:
			lead = maxf(lead, racer.distance)
		var commands := {}
		if race.racers[0].finish == 0.0:
			commands[0] = race._ai(0, lead)
		if pilot != "ai":
			commands[pilot_slot] = _pilot(race, pilot, pilot_slot)
		race.step(TICK, commands.get(0, {}), commands)
		_observe(race, records)
		var running := false
		for i in COUNT:
			if records[i].lap_rank == 0 and race.racers[i].distance >= Race.LENGTH:
				records[i].lap_rank = race.rank_of(i)
			running = running or race.racers[i].finish == 0.0
		if not running:
			break
	for i in COUNT:
		records[i].rank = race.rank_of(i)
		records[i].time = race.racers[i].finish
	return records


static func _pilot(race, pilot: String, slot: int) -> Dictionary:
	if pilot == "recto":
		return {"throttle": 1.0}
	var me: Dictionary = race.racers[slot]
	# La trazada es siempre la del nivel difícil para comparar niveles entre sí.
	var level: int = race.difficulty
	race.difficulty = Ai.HARD
	var command: Dictionary = race._ai(slot, me.distance)
	race.difficulty = level
	command.throttle = 1.0
	command.dash = me.boost == 0.0
	command.attack = true
	return command
