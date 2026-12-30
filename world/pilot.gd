extends RefCounted
# Rivales del mundo abierto. En cada nudo eligen el siguiente tramo según lo que
# falta hasta la meta. Usan las mismas órdenes que una persona.
const Map = preload("res://world/map.gd")
const Combat = preload("res://world/combat.gd")

# Error al estimar el tiempo de cada ruta y acelerador, por dificultad.
const DOUBT := [0.35, 0.16, 0.05]
const EFFORT := [0.88, 0.95, 1.0]
# Por segundo con un rival a tiro, probabilidad de defenderse y segundos de reacción.
const ATTACK := [0.05, 0.1, 0.18]
const DEFEND := [0.2, 0.4, 0.6]
const REACT := [0.4, 0.3, 0.2]
const SPEED := {"land": 23.0, "water": 26.5, "lava": 28.5, "wind": 26.0, "wire": 29.0, "air": 23.0, "dig": 22.0, "leaf": 22.8}


static func begin(r: Dictionary, level: int, race_seed: int) -> Dictionary:
	var brain := {"level": level, "seed": race_seed, "turns": 0, "node": Map.START, "bias": "", "route": "", "line": [], "next": 1, "still": 0.0, "away": 0.0}
	choose(r, brain)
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


static func choose(r: Dictionary, brain: Dictionary) -> void:
	var open := Map.routes_for(r.character, r.stage)
	var left := outlook(open, brain.bias)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([brain.seed, brain.turns])
	brain.turns += 1
	var best := INF
	for leg in Map.LEGS:
		if leg[1][0] != brain.node:
			continue
		var luck: float = 1.0 + rng.randf_range(-1.0, 1.0) * DOUBT[brain.level]
		if leg[0] not in open or not left.has(leg[1][-1]):
			continue
		var cost: float = price(leg, brain.bias) * luck + left[leg[1][-1]]
		if cost < best:
			best = cost
			brain.route = leg[0]
			brain.line = leg[1]
	brain.next = 1


static func decide(sim, r: Dictionary) -> Dictionary:
	var brain: Dictionary = r.brain
	var order := {"steer": 0.0, "throttle": EFFORT[brain.level], "evolve": r.stage < 2 and r.energy >= 100.0}
	_fight(sim, r, brain, order)
	if r.mode == "wire":
		return order
	if brain.route == "leaf":
		_climb(r, brain)
	var line: Array = brain.line
	var aim: Vector2 = line[brain.next]
	# El punto cuenta al acercarse o al dejarlo atrás.
	var passed: bool = brain.next > 0 and (r.pos - aim).dot(aim - line[brain.next - 1]) > 0.0 and r.pos.distance_to(aim) < 45.0
	if (r.pos.distance_to(aim) < 11.0 or passed) and (brain.route != "leaf" or aim == line[-1]):
		if brain.next < line.size() - 1:
			brain.next += 1
		elif aim != Map.GOAL:
			brain.node = aim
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
	if order.has("evade"):
		order.steer = order.evade
		order.erase("evade")
	return order


# Por las copas se apunta a la que sigue a la última pisada. Quien falla vuelve al camino.
static func _climb(r: Dictionary, brain: Dictionary) -> void:
	if r.perch >= 0:
		brain.next = r.perch + 3
	elif not r.airborne and brain.next > 1 and brain.next < brain.line.size() - 1:
		_rejoin(r, brain)
	elif not r.airborne and brain.next == 1:
		var spring: Vector2 = brain.line[1]
		if (r.pos - spring).dot(spring - brain.line[0]) > 0.0 and r.pos.distance_to(spring) > 4.0:
			_rejoin(r, brain)
	elif r.airborne and brain.next == 1 and r.vertical > 0.0 and r.pos.distance_to(brain.line[1]) < 4.0:
		brain.next = 2


# Vuelve a la carretera por el punto más próximo y la sigue hasta el final.
static func _rejoin(r: Dictionary, brain: Dictionary) -> void:
	var near := 0
	for i in Map.HIGHWAY.size() - 1:
		if r.pos.distance_to(Map.HIGHWAY[i]) < r.pos.distance_to(Map.HIGHWAY[near]):
			near = i
	if (r.pos - Map.HIGHWAY[near]).dot(Map.HIGHWAY[near + 1] - Map.HIGHWAY[near]) > 0.0:
		near += 1
	brain.route = "land"
	brain.line = Map.HIGHWAY.slice(near)
	brain.next = 0


# Misma tirada durante todo el intervalo, para que no dependa de los pasos.
static func _luck(brain: Dictionary, window: int, salt: int) -> float:
	return float(hash([brain.seed, window, salt]) % 1000) / 1000.0


static func _fight(sim, r: Dictionary, brain: Dictionary, order: Dictionary) -> void:
	if r.stun > 0.0:
		return
	if not r.incoming.is_empty():
		var shot: int = roundi((sim.elapsed + r.incoming.remaining) * 60.0)
		if r.incoming.remaining > Combat.DELAY - REACT[brain.level] or _luck(brain, shot, 1) >= DEFEND[brain.level]:
			return
		if r.block_cd == 0.0:
			order.block = true
		elif r.mode == "" and not r.airborne:
			# Sin bloqueo, apartarse un momento de la trayectoria.
			order.evade = 1.0 if _luck(brain, shot, 2) < 0.5 else -1.0
		return
	if r.attack_cd == 0.0 and _luck(brain, int(sim.elapsed), 3) < ATTACK[brain.level]:
		order.attack = Combat.target(sim.racers, sim.racers.find(r)) >= 0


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
		if depth > 2.0 and depth < 7.5 and absf(to.cross(ahead)) < 2.4 and not r.airborne:
			order.jump = true
	# En difícil aprovechan algunos saltos para hacer una pirueta.
	if r.brain.level == 2 and r.airborne and r.hop == 0 and r.vertical > 4.0 and r.trick_cd == 0.0:
		order.jump = _luck(r.brain, int(sim.elapsed), 5) < 0.5


# Si no avanza, retrocede un punto de la ruta. Si insiste, toma el camino de todos.
static func _unstick(r: Dictionary, brain: Dictionary, order: Dictionary) -> void:
	brain.still = brain.still + 1.0 / 60.0 if r.speed < 4.0 and r.stun == 0.0 else 0.0
	if brain.still > 2.5:
		brain.still = 0.0
		brain.away += 1.0
		brain.next = maxi(0, brain.next - 1)
		if brain.away >= 3.0:
			brain.away = 0.0
			_rejoin(r, brain)
		order.steer = 1.0
