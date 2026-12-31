extends "res://tests/harness.gd"
# Ataque y defensa en el mundo abierto.
const Map = preload("res://world/map.gd")
const Sim = preload("res://world/sim.gd")
const Combat = preload("res://world/combat.gd")
const Screen = preload("res://world/screen.gd")
const RUN := {"throttle": 1.0}


# Un atacante y un rival 12 m por delante, en campo abierto.
func duel(attacker := 0, rival := 3) -> Sim:
	var sim := Sim.new(attacker)
	sim.racers.resize(2)
	sim.racers[1].character = rival
	for i in 2:
		var r: Dictionary = sim.racers[i]
		r.pos = Map.START + Vector2(0, 12.0 * i)
		r.safe = r.pos
		r.y = Map.probe(r.pos).y
		r.speed = 22.0
	return sim


func play(sim: Sim, attacker: Dictionary, defender: Dictionary, ticks := 60) -> Array:
	var kinds := []
	for i in ticks:
		var first := RUN.duplicate()
		var second := RUN.duplicate()
		if i == 0:
			first.merge(attacker, true)
		if i >= 6 and (i == 6 or not defender.has("dash")):
			second.merge(defender, true)
		sim.step({0: first, 1: second})
		for event in sim.events:
			kinds.append(event.kind)
	return kinds


# --balance 0|1|2 tras -- para repetir la comparación con la misma parrilla.
func balance(level: int) -> void:
	var places := PackedInt32Array()
	places.resize(12)
	var hits := PackedInt32Array()
	hits.resize(12)
	for race_seed in 12:
		var sim := Sim.new(race_seed, level, race_seed)
		var finished := 0
		while finished < 6 and sim.elapsed < 850.0:
			sim.step()
			for event in sim.events:
				if event.kind == "finish":
					finished += 1
				elif event.kind == "strike":
					hits[sim.racers[event.source].character] += 1
		check(finished == 6, "nivel %d semilla %d, llegan %d" % [level, race_seed, finished])
		for i in sim.racers.size():
			places[sim.racers[i].character] += sim.rank_of(i)
	print("nivel %d, suma de puestos en 12 carreras %s, aciertos %s" % [level, places, hits])


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == "--balance":
		balance(int(args[1]))
		return
	for kind in [4, 2]:
		var close := duel(kind)
		var other: Dictionary = close.racers[1]
		check(Combat.target(close.racers, 0) < 0, "el golpe corto no alcanza a 12 m")
		other.pos = Map.START - Vector2(0, 3)
		check((Combat.target(close.racers, 0) == 1) == (kind == 2), "solo la patada alcanza por detrás")
		other.pos = Map.START + Vector2(0, 3)
		var hits := play(close, {"attack": true}, {}, 28)
		check("strike" in hits, "contacto en menos de medio segundo")
		close = duel(kind)
		close.racers[1].pos = Map.START + Vector2(0, 3)
		Combat.attack(close, 0)
		close.racers[1].pos += Vector2(0, 20)
		for frame in 26:
			Combat.resolve(close, 1, false)
		check(close.racers[1].blow.is_empty(), "alejarse evita el contacto")
	var sim := duel()
	check(Combat.target(sim.racers, 0) == 1 and Combat.target(sim.racers, 1) == -1, "solo se apunta hacia delante")
	var kinds := play(sim, {"attack": true}, {})
	check(kinds.count("attack") == 1 and "strike" in kinds, "alcanza a quien sigue recto: %s" % [kinds])
	check(sim.racers[1].guard > 0.0 and sim.racers[1].speed < sim.racers[0].speed, "frena y queda protegido")
	check(sim.racers[0].attack_cd > 2.0, "recarga")

	sim = duel()
	kinds = play(sim, {"attack": true}, {"block": true})
	check("block" in kinds and "strike" not in kinds and sim.racers[1].block_cd > 0.0, "bloquear")
	sim = duel()
	kinds = play(sim, {"attack": true}, {"steer": 1.0})
	check("dodge" in kinds and "strike" not in kinds, "girar esquiva: %s" % [kinds])
	sim = duel()
	kinds = play(sim, {"attack": true}, {"jump": true})
	check("dodge" in kinds, "saltar esquiva: %s" % [kinds])
	sim = duel(0, 8)
	kinds = play(sim, {"attack": true}, {"dash": true}, 50)
	check("strike" not in kinds, "bajo tierra no alcanza: %s" % [kinds])

	# Quien ya iba girando y mantiene la curva no esquiva sin querer.
	sim = duel()
	sim.racers[1].steer = 0.4
	for i in 60:
		var order := RUN.duplicate()
		order.attack = i == 0
		sim.step({0: order, 1: {"throttle": 1.0, "steer": 0.4}})
		if sim.events.any(func(e): return e.kind == "strike"):
			kinds = ["curva"]
	check(kinds == ["curva"], "el tiro sigue la curva")

	for spoil in [{"pos": Map.START + Vector2(0, 80)}, {"y": 60.0}, {"guard": 1.0}, {"finish": 9.0}, {"mode": "dig"}, {"pos": Map.START - Vector2(0, 10)}]:
		sim = duel()
		sim.racers[1].merge(spoil, true)
		check(Combat.target(sim.racers, 0) == -1, "sin blanco con %s" % spoil)

	# Los rivales atacan y se defienden, más cuanto mayor es la dificultad.
	var totals := []
	for level in 3:
		var count := {"attack": 0, "block": 0, "dodge": 0, "strike": 0}
		sim = Sim.new(4, level, 7)
		while sim.elapsed < 45.0:
			sim.step()
			for event in sim.events:
				if count.has(event.kind):
					count[event.kind] += 1
		print("nivel %d: %s" % [level, count])
		check(count.attack == count.block + count.dodge + count.strike + sim.racers.filter(func(r): return not r.incoming.is_empty()).size()
			or sim.racers.any(func(r): return r.finish > 0.0), "todo ataque se resuelve")
		totals.append(count.attack)
	check(totals[0] > 0 and totals[2] > totals[0], "más ataques en difícil: %s" % [totals])

	# Avisos de desvío: solo los de delante y con lo que hace falta.
	sim = Sim.new(0)
	var r: Dictionary = sim.racers[0]
	var seen := {}
	for leg in Map.LEGS:
		var start: Vector2 = leg[1][0]
		r.pos = start - Vector2(0, 40)
		for sign in Screen.detours(r, 0.0):
			seen[sign.state] = true
			check(sign.gap <= Screen.DETOUR and sign.at.y > r.pos.y, "desvío por delante")
			check((sign.state == "open") == (sign.kind in Sim.routes(r)), "estado del desvío")
	check(seen.has("open"), "hay desvíos señalados")
