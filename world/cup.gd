extends RefCounted
# Tramos entre controles. El camino dibujado es una sugerencia. Se puede cortar
# por cualquier superficie permitida sin saltarse un control.
const Map = preload("res://world/map.gd")
const SIZE := 6
const LAPS := 3
const RADIUS := 23.0
const NAMES := ["Duna", "Volcán", "Mercado", "Puerta de roca", "Cerezos", "Mirador",
	"Bahía", "Cabo", "Poniente", "Viaducto", "Cornisa", "Colada", "Molinos",
	"Cruce", "Acantilado", "Palmeral", "Playa", "Alba"]
static var legs := []
static var lengths := []
static var left := []
static var total := 0.0


static func prepare() -> void:
	if not legs.is_empty():
		return
	var h := Map.HIGHWAY
	var t := Map.TRAILS
	legs = [
		h.slice(0, 3),
		[h[2], h[3], t[1][1], t[1][2], t[1][3]],
		t[1].slice(3),
		[t[3][3], t[3][2], t[3][1], h[4], h[5], h[6]],
		h.slice(6, 10),
		h.slice(9, 12),
		[h[11], h[12], t[6][1], t[6][2]],
		[t[6][2], t[6][3], h[17], h[18], h[19], Map.GOAL],
		t[7].slice(0, 4),
		[t[7][3], t[7][4], t[7][5], h[16], h[15], h[14]],
		[h[14], h[13], h[12], h[11]],
		[h[11], t[2][5], t[2][4], t[2][3], t[2][2]],
		[t[2][2], t[2][1], t[3][3], t[3][2]],
		[t[3][2], t[3][1], h[4], h[5], h[6]],
		[h[6], t[0][6], t[0][5], t[0][4]],
		[t[0][4], t[0][3], t[8][1], t[8][2]],
		t[8].slice(2, 6),
		t[8].slice(5),
	]
	for line in legs:
		lengths.append(Map.length_of(line))
		total += lengths[-1]
	var distance := total
	for length in lengths:
		distance -= length
		left.append(maxf(distance, 0.0))


static func goal(r: Dictionary) -> Vector2:
	return legs[r.gate][-1]


static func remaining(r: Dictionary) -> float:
	if r.finish > 0.0:
		return 0.0
	var g: int = r.gate
	var length: float = lengths[g]
	# La clasificación conserva el orden de los controles incluso al tomar un atajo.
	var ratio := clampf(r.pos.distance_to(goal(r)) / goal(r).distance_to(legs[g][0]), 0.0, 1.0)
	return total * (LAPS - 1 - r.lap) + left[g] + length * ratio


static func advance(sim, i: int, r: Dictionary) -> void:
	if r.pos.distance_squared_to(goal(r)) > RADIUS * RADIUS:
		return
	r.gate += 1
	r.brain.next = 1
	r.brain.still = 0.0
	r.brain.away = 0.0
	if r.gate == legs.size():
		r.gate = 0
		r.taken.clear()
		if r.lap == LAPS - 1:
			r.finish = sim.elapsed + sim.TICK
			r.speed = 0.0
			sim._event("finish", i)
			return
		r.lap += 1
	sim._event("gate", i)
