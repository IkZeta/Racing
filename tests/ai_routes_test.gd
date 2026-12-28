extends "res://tests/harness.gd"
const Race = preload("res://race.gd")
const Ai = preload("res://ai.gd")


# Un corredor en el puesto 0 con el impulso listo y los rivales en la salida.
func setup(character: int, stage: int, distance: float, level := Ai.HARD, race_seed := 1) -> RefCounted:
	var race = Race.new(character, level, race_seed)
	for racer in race.racers:
		racer.distance = 0.0
	race.racers[0].merge({"stage": stage, "evolved": stage > 0, "distance": distance, "speed": 25.0}, true)
	return race


func decide(race) -> Dictionary:
	return race._ai(0, race.racers[0].distance)


# Impulsa en algún momento del minuto, sin avanzar la carrera.
func dashes(race) -> bool:
	for window in 50:
		race.elapsed = window * Ai.WINDOW
		if decide(race).dash:
			return true
	return false


func shoot(race, lane := 0.0, remaining := 0.4, source := 1) -> void:
	race.racers[0].incoming = {"source": source, "lane": lane, "remaining": remaining}


# Deja correr a la IA hasta que se resuelve el disparo. Devuelve los eventos.
func resolve(race) -> Dictionary:
	var seen := {}
	for tick in 45:
		race.advance_tick({0: decide(race)})
		for event in race.events:
			if event.target == 0 or event.source == 0:
				seen[event.kind] = true
	return seen


func run() -> void:
	check_launches()
	check_defense()
	check_attack()
	check_races()


func check_launches() -> void:
	# Turbos en 48 y 148, roca en 71.
	check(dashes(setup(0, 2, 950.0)), "vuela justo después de un turbo")
	check(not dashes(setup(0, 2, 1015.0)), "no vuela por encima de un turbo")
	check(dashes(setup(2, 2, 1015.0)), "el surf no tiene esa limitación")
	check(dashes(setup(4, 2, 1015.0)), "el túnel tampoco")
	check(not dashes(setup(0, 2, 968.0)), "no despega pegado a una roca")
	var tail = setup(0, 2, 990.0)
	tail.racers[0].boost = 0.3
	check(dashes(tail), "despega con el turbo casi agotado")
	tail.racers[0].boost = 0.6
	check(not dashes(tail), "no malgasta medio turbo")
	var wire = setup(11, 2, 850.0)
	wire.racers[0].boost = 0.9
	check(Race.can_wire(wire.racers[0]) and dashes(wire), "Cobre adulto se engancha con turbo porque recupera otro")
	check(not dashes(setup(11, 2, 833.0)), "no se engancha antes de un turbo")
	# El vuelo elegido termina en el suelo antes del siguiente turbo, sin chocar.
	for stage in [1, 2]:
		for start in range(900, 1000):
			var race = setup(0, stage, float(start))
			if not dashes(race):
				continue
			var me: Dictionary = race.racers[0]
			var order := {"dash": true, "throttle": 1.0}
			var pad := 948.0 if start < 948 else 1048.0
			while me.distance < pad:
				race.advance_tick({0: order})
				order = {"throttle": 1.0, "jump": decide(race).jump}
			check(me.height <= 0.25 or order.jump, "etapa %d desde %d: aterriza antes del turbo" % [stage, start])


func check_defense() -> void:
	var blocked := {}
	for character in 12:
		var saved := 0
		for race_seed in 40:
			var race = setup(character, 2, 1100.0, Ai.HARD, race_seed) # Recta sin desvío de agua.
			# En su carril y sin necesidad de cambiarlo: solo se salva si reacciona.
			race.racers[0].dash_cd = 3.0
			for step in 40:
				race.racers[0].lane = clampf(race.racers[0].lane + decide(race).steer * 0.5, -3.9, 3.9)
			shoot(race, race.racers[0].lane)
			var seen := resolve(race)
			saved += int(not seen.has("hit"))
			for kind in seen:
				blocked[Vector2i(character, ["block", "dodge", "hit", "tide", "gust", "dash", "pickup", "evolve", "charge", "ember", "attack"].find(kind))] = true
		check(saved >= 22 and saved < 40, "%d: se defiende casi siempre, no siempre (%d de 40)" % [character, saved])
	for character in [2, 5, 8]:
		check(blocked.has(Vector2i(character, 3)), "%d: Agua bloquea y gana marea" % character)
	for character in [0, 3, 6, 9]:
		check(blocked.has(Vector2i(character, 4)), "%d: Viento esquiva y gana turbo" % character)

	# Una marca por disparo: la misma decisión durante todo el aviso.
	for race_seed in 20:
		var race = setup(4, 0, 900.0, Ai.NORMAL, race_seed)
		var answers := {}
		for step in 12:
			shoot(race, 0.0, 0.38 - step * 0.03)
			race.elapsed = step * 0.03
			answers[decide(race).block] = true
		check(answers.size() == 1, "no vuelve a tirar en cada tick")
	var rates := []
	for level in [Ai.EASY, Ai.NORMAL, Ai.HARD]:
		var count := 0
		for race_seed in 200:
			var race = setup(4, 0, 900.0, level, race_seed)
			shoot(race, 0.0, 0.1)
			count += int(decide(race).block)
		rates.append(count)
	check(rates[0] > 10 and rates[0] < rates[1] and rates[1] < rates[2], "defiende más con cada nivel: %s" % [rates])
	var early = setup(4, 0, 900.0)
	for race_seed in 40:
		early.rng_seed = race_seed
		shoot(early, 0.0, 0.65)
		check(not decide(early).block, "no responde antes de su tiempo de reacción")
	# El túnel se usa como defensa aunque quede turbo, y la roca no lo interrumpe.
	var dug := 0
	for race_seed in 40:
		var race = setup(4, 1, 962.0, Ai.HARD, race_seed)
		race.racers[0].boost = 1.0
		shoot(race)
		var order := decide(race)
		dug += int(order.dash and not order.jump)
	check(dug > 20, "se oculta bajo tierra (%d de 40)" % dug)


func check_attack() -> void:
	# Loto es de Fuego: el 11 (Cobre) no es débil a Fuego y está lejos.
	var race = setup(10, 2, 900.0)
	race.racers[1].distance = 925.0
	race.racers[1].stage = 2
	check(not Race.Affinity.advantage(Race.ELEMENTS, race.racers[0], race.racers[1]), "preparar sin ventaja")
	check(not Ai._worth_attacking(race, 0), "sin ventaja ni recarga pendiente, reserva el ataque")
	race.racers[0].dash_cd = 3.0
	check(Ai._worth_attacking(race, 0), "Fuego ataca para recuperar el impulso")
	race.racers[1].merge({"travel_left": 1.2, "distance": 905.0}, true)
	check(Race.travel_mode(race.racers[1]) == "dig" and not Ai._worth_attacking(race, 0), "no dispara a quien está bajo tierra")


# Carreras completas: cada sinergia aparece y nadie se estrella por volar.
func check_races() -> void:
	var seen := {}
	var rocks := 0
	for race_seed in 3:
		var race = Race.new(race_seed * 5, Ai.HARD, race_seed)
		for tick in 7000:
			race.advance_tick({})
			for event in race.events:
				seen[event.kind] = true
				rocks += int(event.kind == "hit" and event.source == event.target)
			for racer in race.racers:
				seen[Race.travel_mode(racer)] = true
		check(race.racers.all(func(racer): return racer.finish > 0.0), "todos terminan")
	check(seen.has_all(["gust", "tide", "ember", "charge", "block", "dodge", "air", "dig", "water", "wire"]),
		"se ven todas las modalidades y sinergias")
	check(rocks <= 4, "casi sin choques con rocas (%d en 3 carreras)" % rocks)
