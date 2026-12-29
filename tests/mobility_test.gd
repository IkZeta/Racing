extends "res://tests/harness.gd"

const Mobility = preload("res://mobility.gd")
const TICK := 1.0 / 60.0


func run() -> void:
	check_flight()
	check_dig()
	check_timeout()
	check_jump()
	check_terrain()
	check_lateral()


func racer(values: Dictionary = {}) -> Dictionary:
	return {"height": 0.0, "vertical": 0.0, "depth": 0.0, "stage": 2,
		"travel_left": 10.0, "distance": 280.0, "speed": 0.0}.merged(values, true)


# Avanza como la carrera: resta el tiempo, pilota y desplaza. Devuelve el mayor
# cambio de altura en un tick y los extremos alcanzados.
func fly(r: Dictionary, mode: String, axis: float, ticks: int) -> Dictionary:
	var seen := {"step": 0.0, "height": 0.0, "depth": 0.0, "ticks": 0}
	for i in ticks:
		r.travel_left = maxf(0.0, r.travel_left - TICK)
		if r.travel_left == 0.0:
			break
		var before: float = r.height - r.depth
		Mobility.pilot(r, mode, axis, TICK)
		r.distance += r.speed * TICK
		seen.step = maxf(seen.step, absf(r.height - r.depth - before))
		seen.height = maxf(seen.height, r.height)
		seen.depth = maxf(seen.depth, r.depth)
		seen.ticks += 1
	return seen


func check_flight() -> void:
	for stage in [1, 2]:
		var limit: float = Mobility.AIR_LIMIT[stage]
		var r := racer({"stage": stage})
		var seen := fly(r, "air", 1.0, 180)
		check(seen.height <= limit and r.height > limit - 0.05, "sube hasta su límite %d" % stage)
		check(absf(r.vertical) < 0.05 and seen.step < 0.2, "llega al techo sin saltos")
		fly(r, "air", 0.0, 60)
		check(r.height < limit and r.height > limit - 1.0, "planea perdiendo poca altura")
		seen = fly(r, "air", -1.0, 180)
		check(r.height == 0.0 and r.vertical == 0.0 and r.travel_left == 0.0, "aterriza cuando quiere")
		check(seen.step < 0.2, "desciende sin teletransporte")
		r = racer({"stage": stage})
		fly(r, "air", 0.0, 180)
		check(absf(r.height - Mobility.HOVER[stage]) < 0.01 and r.travel_left > 0.0, "sin órdenes se sostiene")


func check_dig() -> void:
	for stage in [1, 2]:
		var limit: float = Mobility.DIG_LIMIT[stage]
		var r := racer({"stage": stage})
		var seen := fly(r, "dig", -1.0, 120)
		check(seen.depth <= limit and r.depth > limit - 0.05, "excava hasta su límite %d" % stage)
		check(seen.step < 0.2 and r.height == 0.0, "se hunde de forma gradual")
		var held: float = r.depth
		fly(r, "dig", 0.0, 60)
		check(is_equal_approx(r.depth, held), "mantiene la profundidad")
		seen = fly(r, "dig", 1.0, 120)
		check(r.depth == 0.0 and r.travel_left == 0.0 and r.vertical > 0.0, "sale al mantener el ascenso")
		check(seen.step < 0.2, "sale sin teletransporte")
	var moving := racer()
	fly(moving, "dig", -1.0, 20)
	fly(moving, "dig", 0.0, 20)
	var middle: float = moving.depth
	fly(moving, "dig", 0.0, 60)
	check(middle > Mobility.TUNNEL and is_equal_approx(moving.depth, middle), "se detiene a media profundidad")
	var idle := racer()
	fly(idle, "dig", 0.0, 60)
	check(absf(idle.depth - Mobility.TUNNEL) < 0.01, "sin órdenes entra en un túnel poco profundo")


func check_timeout() -> void:
	for stage in [1, 2]:
		for left in [0.05, 0.3, 0.8, 1.25, 2.0]:
			for axis in [-1.0, 0.0, 1.0]:
				var r := racer({"stage": stage, "travel_left": left})
				var seen := fly(r, "dig", axis, 200)
				check(r.depth == 0.0 and r.travel_left == 0.0, "nunca queda enterrado %d/%.2f/%d" % [stage, left, axis])
				check(seen.step < 0.2, "la salida automática es gradual")
	# Si el tiempo se corta de golpe, seguir llamando también lo saca.
	var buried := racer({"depth": 3.0, "travel_left": 0.0})
	for i in 60:
		if buried.depth > 0.0:
			Mobility.pilot(buried, "dig", -1.0, TICK)
	check(buried.depth == 0.0, "sale aunque el tiempo ya sea cero")
	var falling := racer({"height": 5.0, "travel_left": 0.0})
	for i in 90:
		Mobility.pilot(falling, "air", 1.0, TICK)
	check(falling.height == 0.0 and falling.vertical == 0.0, "sin tiempo cae y aterriza")


func check_jump() -> void:
	var r := racer({"vertical": 13.0})
	var seen := fly(r, "air", 0.0, 60)
	check(seen.height > 3.4 and r.height > Mobility.HOVER[2], "el vuelo conserva el salto")
	r = racer({"vertical": 13.0})
	seen = fly(r, "dig", 0.0, 40)
	check(seen.height > 3.4 and r.depth == 0.0 and r.travel_left > 0.0, "el salto suspende la excavación")
	fly(r, "dig", 0.0, 90)
	check(r.height == 0.0 and r.depth > 0.0, "vuelve a excavar al tocar el suelo")


func check_terrain() -> void:
	var limits := [280.0, 100.0, 470.0, 640.0].map(Mobility.terrain_limit)
	check(limits[0] > limits[1] and limits[1] > limits[2] and limits[2] > limits[3], "cada terreno limita distinto")
	var steepest := 0.0
	var shallowest := INF
	for s in 1600:
		var here := Mobility.terrain_limit(s * 0.5)
		shallowest = minf(shallowest, here)
		steepest = maxf(steepest, absf(Mobility.terrain_limit(s * 0.5 + 0.5) - here))
	check(shallowest > Mobility.TUNNEL, "se puede excavar en toda la vuelta")
	check(steepest < 0.1, "el límite cambia de forma gradual")
	check(is_equal_approx(Mobility.terrain_limit(1880.0), Mobility.terrain_limit(280.0)), "igual en cada vuelta")
	# De los cerezos a la roca a toda velocidad, sin dejar de bajar.
	var r := racer({"distance": 320.0, "speed": 32.0})
	fly(r, "dig", -1.0, 60)
	check(r.depth > 3.3, "aprovecha la tierra blanda")
	var excess := 0.0
	var step := 0.0
	for i in 90:
		step = maxf(step, fly(r, "dig", -1.0, 1).step)
		excess = maxf(excess, r.depth - Mobility.terrain_limit(r.distance))
	check(excess < 0.05 and step < 0.2, "el terreno duro lo eleva con suavidad")
	check(r.depth > Mobility.TUNNEL and r.travel_left > 0.0, "sigue excavando en la roca")


func check_lateral() -> void:
	check(Mobility.lateral("air", racer()) > Mobility.lateral("air", racer({"stage": 1})), "la adulta gira más en vuelo")
	check(Mobility.lateral("dig", racer()) > Mobility.lateral("dig", racer({"depth": 3.5})), "a más profundidad gira menos")
	for mode in ["air", "dig"]:
		check(Mobility.lateral(mode, racer({"stage": 1, "depth": 2.0})) > Mobility.lateral("", racer()), "más ágil que en tierra")
