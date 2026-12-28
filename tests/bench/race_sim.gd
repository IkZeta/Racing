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


# pilot: "ai", "constante" (trazada de la IA, habilidades sin pausa) o "recto" (solo W).
# Devuelve un registro por puesto de salida.
static func run(characters: Array, pilot := "ai", pilot_slot := 0,
		level := Ai.NORMAL, race_seed := 0) -> Array:
	var race = Race.new(0, level, race_seed)
	var records := []
	for i in COUNT:
		race.racers[i].character = characters[i]
		records.append({"slot": i, "character": characters[i], "lap_rank": 0,
			"rank": 0, "time": 0.0, "hits_taken": 0, "rocks": 0})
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
		for event in race.events:
			if event.kind == "hit":
				records[event.target]["rocks" if event.source == event.target else "hits_taken"] += 1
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
