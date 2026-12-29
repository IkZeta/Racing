extends RefCounted
# Rivales del mundo abierto. Eligen una ruta de su tipo para llegar a la plaza
# central y otra desde allí a la meta. Usan las mismas órdenes que una persona.
const Map = preload("res://world/map.gd")

# Error al estimar el tiempo de cada ruta y acelerador, por dificultad.
const DOUBT := [0.35, 0.16, 0.05]
const EFFORT := [0.88, 0.95, 1.0]
const SPEED := {"land": 23.0, "water": 29.0, "lava": 28.0, "wind": 25.0, "wire": 29.0, "air": 23.0, "dig": 22.0}


static func begin(r: Dictionary, level: int, race_seed: int) -> Dictionary:
	var brain := {"level": level, "seed": race_seed, "half": 0, "route": "", "line": [], "next": 1, "still": 0.0, "away": 0.0}
	choose(r, brain)
	return brain


static func estimate(from: Vector2, leg: Array) -> float:
	return (from.distance_to(leg[1][0]) + Map.length_of(leg[1])) / SPEED[leg[0]]


static func choose(r: Dictionary, brain: Dictionary) -> void:
	var open := Map.routes_for(r.character, r.stage)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([brain.seed, brain.half])
	var best := INF
	for leg in [Map.SOUTH, Map.NORTH][brain.half]:
		var luck: float = 1.0 + rng.randf_range(-1.0, 1.0) * DOUBT[brain.level]
		if leg[0] not in open:
			continue
		var cost: float = estimate(r.pos, leg) * luck
		if cost < best:
			best = cost
			brain.route = leg[0]
			brain.line = leg[1]
	brain.next = 1 if brain.half == 0 else 0


static func decide(sim, r: Dictionary) -> Dictionary:
	var brain: Dictionary = r.brain
	var order := {"steer": 0.0, "throttle": EFFORT[brain.level], "evolve": r.stage < 2 and r.energy >= 100.0}
	if r.mode == "wire":
		return order
	var line: Array = brain.line
	var aim: Vector2 = line[brain.next]
	# El punto cuenta al acercarse o al dejarlo atrás.
	var passed: bool = brain.next > 0 and (r.pos - aim).dot(aim - line[brain.next - 1]) > 0.0 and r.pos.distance_to(aim) < 45.0
	if r.pos.distance_to(aim) < 11.0 or passed:
		if brain.next < line.size() - 1:
			brain.next += 1
		elif brain.half == 0:
			brain.half = 1
			choose(r, brain)
		aim = brain.line[brain.next]
	var turn := wrapf(Map.bearing(r.pos, aim) - r.heading, -PI, PI)
	order.steer = clampf(turn * 2.6, -1.0, 1.0)
	if absf(turn) > 1.1:
		order.throttle = 0.45
	var ahead := Map.direction(r.heading)
	match brain.route:
		"wire":
			if sim.can_wire(r) and absf(turn) < 2.0 and r.pos.distance_to(brain.line[-1]) > 120.0:
				order.dash = true
		"dig":
			var close: bool = Map.zone(r.pos + ahead * 12.0) == Map.WALL or Map.zone(r.pos + ahead * 4.0) == Map.WALL
			if r.mode == "" and close and r.breath > 0.6:
				order.dash = true
			elif r.mode == "dig" and not close and Map.zone(r.pos) == Map.LAND:
				order.dash = true
		"air":
			_fly(r, order, ahead)
	if brain.route != "air" and r.mode == "":
		_leap(sim, r, order, ahead)
	_unstick(r, brain, order)
	return order


static func _fly(r: Dictionary, order: Dictionary, ahead: Vector2) -> void:
	var top := 0.0
	var landing := true
	for k in 6:
		var spot := Map.probe(r.pos + ahead * (k * 11.0))
		top = maxf(top, spot.y)
		# Con poco aire se apura más antes del siguiente muro para posarse y recargar.
		if int(spot.x) != Map.LAND and (r.breath > 0.6 or k < 3):
			landing = false
	if r.mode == "air":
		if landing:
			order.dive = true
		elif r.y < top + 5.0:
			order.rise = true
	elif not r.airborne and not landing and r.breath > 0.7:
		order.dash = true


# Salta las rocas que tiene delante.
static func _leap(sim, r: Dictionary, order: Dictionary, ahead: Vector2) -> void:
	for item in sim.items:
		if item.kind != "rock" or absf(item.at.y - r.pos.y) > 12.0:
			continue
		var to: Vector2 = item.at - r.pos
		var depth := to.dot(ahead)
		if depth > 2.0 and depth < 7.5 and absf(to.cross(ahead)) < 2.4:
			order.jump = true


# Si no avanza, retrocede un punto de la ruta. Si insiste, toma el camino de todos.
static func _unstick(r: Dictionary, brain: Dictionary, order: Dictionary) -> void:
	brain.still = brain.still + 1.0 / 60.0 if r.speed < 4.0 and r.stun == 0.0 else 0.0
	if brain.still > 2.5:
		brain.still = 0.0
		brain.away += 1.0
		brain.next = maxi(0, brain.next - 1)
		if brain.away >= 3.0:
			brain.away = 0.0
			var leg: Array = [Map.SOUTH, Map.NORTH][brain.half][0]
			brain.route = leg[0]
			brain.line = leg[1]
			brain.next = 0
		order.steer = 1.0
