extends RefCounted
# Rivales del mundo abierto. En cada nudo eligen el siguiente tramo según lo que
# falta hasta la meta. Usan las mismas órdenes que una persona.
const Cup = preload("res://world/cup.gd")
const Map = preload("res://world/map.gd")
const Combat = preload("res://world/combat.gd")

# Error al estimar el tiempo de cada ruta y acelerador, por dificultad.
const DOUBT := [0.35, 0.16, 0.05]
const EFFORT := [0.91, 0.96, 1.0]
# Por segundo con un rival a tiro, probabilidad de defenderse y segundos de reacción.
const ATTACK := [0.05, 0.1, 0.18]
const DEFEND := [0.05, 0.13, 0.23]
const REACT := [0.38, 0.29, 0.24]
const SPEED := {"land": 23.0, "water": 26.5, "lava": 28.5, "wind": 26.0, "wire": 29.0, "air": 22.0, "dig": 22.0, "leaf": 22.8}


static func begin(r: Dictionary, level: int, race_seed: int) -> Dictionary:
	var brain := {"level": level, "seed": race_seed, "turns": 0, "node": Map.START, "bias": "", "route": "", "line": [], "next": 1, "still": 0.0, "away": 0.0}
	brain.route = "land"
	brain.line = Map.LEGS[0][1]
	return brain


static func price(leg: Array, bias := "") -> float:
	return Map.length_of(leg[1]) / SPEED[leg[0]] * (0.35 if leg[0] == bias else 1.0)


# Segundos hasta la meta desde cada nudo por los tramos abiertos. Se guarda por permisos.
static var _outlook := {}


static func outlook(open: Array, bias := "") -> Dictionary:
	var key := ",".join(open) + bias
	if not _outlook.has(key):
		var left := {Map.GOAL: 0.0}
		for n in Map.LEGS.size():
			var changed := false
			for leg in Map.LEGS:
				var end: Vector2 = leg[1][-1]
				if leg[0] in open and left.has(end) and left[end] + price(leg, bias) < left.get(leg[1][0], INF) - 0.001:
					left[leg[1][0]] = left[end] + price(leg, bias)
					changed = true
			if not changed:
				break
		_outlook[key] = left
	return _outlook[key]


static func itinerary(r: Dictionary) -> Array:
	# La elección se conserva al retomar una partida.
	if r.gate == 6 and _luck(r.brain, 6, 18) < 0.52:
		return Map.ORCHARD
	if r.gate == 15 and _luck(r.brain, 15, 19) < 0.52:
		return Map.RIDGE
	return Cup.legs[r.gate]


static func _rejoin(r: Dictionary, brain: Dictionary) -> void:
	var line := itinerary(r)
	brain.turns = r.lap * Cup.legs.size() + r.gate
	brain.still = 0.0
	brain.away = 0.0
	var best := INF
	for k in range(1, line.size()):
		var foot := Geometry2D.get_closest_point_to_segment(r.pos, line[k-1], line[k])
		var gap: float = r.pos.distance_squared_to(foot)
		if gap <= best:
			best = gap
			brain.next = k


static func decide(sim, r: Dictionary) -> Dictionary:
	var brain: Dictionary = r.brain
	var order := {"steer": 0.0, "throttle": EFFORT[brain.level], "evolve": r.stage < 2 and r.energy >= 100.0}
	_fight(sim, r, brain, order)
	if r.mode == "wire":
		return order
	if r.gate == 1 and r.character in [5,11] and r.stun == 0.0:
		var cable := 5
		if r.pos.distance_to(Map.CABLES[cable][0]) < 7.5 and Map.direction(r.heading).dot(Map.CABLES[cable][1]-Map.CABLES[cable][0]) > 0.0:
			order.dash = true
			return order
	var line := itinerary(r)
	if brain.turns != r.lap * Cup.legs.size() + r.gate:
		brain.turns = r.lap * Cup.legs.size() + r.gate
		brain.next = 1
		brain.still = 0.0
	brain.next = clampi(brain.next, 1, line.size() - 1)
	var aim: Vector2 = line[brain.next]
	if brain.next < line.size() - 1 and r.pos.distance_to(aim) < 7.5:
		brain.next += 1
		aim = line[brain.next]
	# Diferentes trazadas y ritmos, sin modificar la velocidad física de nadie.
	var lane := (_luck(brain, brain.turns, 8) - 0.5) * 4.2
	var axis: Vector2 = (aim - line[brain.next - 1]).normalized()
	aim += Vector2(axis.y, -axis.x) * lane
	order.throttle *= 0.976 + 0.024 * _luck(brain, brain.turns, 9)
	if r.gate == 5 and brain.next == 1 and _luck(brain, 0, 14) < 0.6:
		var grove: Dictionary = Map.canopies()[-1]
		if not r.airborne and r.pos.x > grove.spring.x:
			aim = grove.spring
		elif r.airborne and r.perch + 1 < grove.spots.size():
			var top: Vector3 = grove.spots[r.perch + 1]
			aim = Vector2(top.x, top.z)
	var turn := wrapf(Map.bearing(r.pos, aim) - r.heading, -PI, PI)
	order.steer = clampf(turn * 3.1, -1.0, 1.0)
	if absf(turn) > 0.7:
		order.throttle = 0.32
	elif absf(turn) < 0.15 and r.dash_cd == 0.0 and Map.Species.travel_kind(r.character) == "water" and not sim.can_wire(r):
		order.dash = _luck(brain, int(sim.elapsed), 7) < 0.22
	# Recortar la curva de la colada desde arriba o bajo la roca.
	if r.gate == 2 and r.breath > 0.65 and r.mode == "" and not r.airborne and Map.Species.travel_kind(r.character) in ["air", "dig"]:
		order.dash = true
	if r.mode in ["air","dig"]:
		if r.gate == 2:
			brain.next = line.size() - 1
		elif Map.zone(r.pos) == Map.LAND:
			order.dash = true
	if r.mode == "":
		_leap(sim, r, order, Map.direction(r.heading))
		if not r.airborne and r.speed > 18.0 and absf(turn) < 0.09 and r.trick_cd == 0.0 and _luck(brain, int(sim.elapsed), 11) < 0.04:
			order.jump = true
	if order.has("evade"):
		order.steer = order.evade
		order.erase("evade")
	# Si un golpe lo deja contra una pared, retoma la entrada de ese tramo.
	var gap: float = r.pos.distance_to(aim)
	brain.still = brain.still + 1.0/60 if gap >= brain.away - 0.025 else 0.0
	brain.away = gap
	if brain.still > 2.8 and r.mode == "":
		brain.still = 0.0
		var point: Vector2 = line[brain.next - 1]
		r.pos = point
		r.y = Map.probe(point).y
		r.heading = Map.bearing(point, aim)
		r.airborne = false
		r.speed = 0.0
		sim._event("recover", sim.racers.find(r))
	return order


# Misma tirada durante todo el intervalo, para que no dependa de los pasos.
static func _luck(brain: Dictionary, window: int, salt: int) -> float:
	return float(hash([brain.seed, window, salt]) % 1000) / 1000.0


static func _fight(sim, r: Dictionary, brain: Dictionary, order: Dictionary) -> void:
	if r.stun > 0.0:
		return
	if not r.incoming.is_empty():
		var shot: int = roundi((sim.elapsed + r.incoming.remaining) * 60.0)
		if r.incoming.remaining > Combat.WINDUP[r.incoming.style] - REACT[brain.level] or _luck(brain, shot, 1) >= DEFEND[brain.level]:
			return
		if r.block_cd == 0.0:
			order.block = true
		elif r.mode == "" and not r.airborne:
			# Sin bloqueo, apartarse un momento de la trayectoria.
			order.evade = 1.0 if _luck(brain, shot, 2) < 0.5 else -1.0
		return
	if sim.elapsed >= 2.0 and r.attack_cd == 0.0 and _luck(brain, int(sim.elapsed), 3) < ATTACK[brain.level]:
		order.attack = Combat.target(sim.racers, sim.racers.find(r)) >= 0


# Salta las rocas que tiene delante.
static func _leap(sim, r: Dictionary, order: Dictionary, ahead: Vector2) -> void:
	for item in sim.obstacles:
		if absf(item.at.y - r.pos.y) > 12.0:
			continue
		var to: Vector2 = item.at - r.pos
		var depth := to.dot(ahead)
		if depth > 2.0 and depth < 7.5 and absf(to.cross(ahead)) < 2.4 and not r.airborne:
			order.jump = true
	# En difícil aprovechan algunos saltos para hacer una pirueta.
	if r.airborne and r.hop == 0 and r.vertical > 4.0 and r.trick_cd == 0.0:
		order.jump = _luck(r.brain, int(sim.elapsed), 5) < [0.35, 0.72, 0.95][r.brain.level]
