extends RefCounted
# Ataque y defensa en el mundo abierto. El tiro sale hacia donde irá el rival si
# sigue su curva. El aviso dura DELAY: se bloquea, o se sale de esa trayectoria.
const Species = preload("res://species.gd")
const Map = preload("res://world/map.gd")
const Affinity = preload("res://affinities.gd")

const TICK := 1.0 / 60.0
const COOLDOWN := 3.5
const RANGE := 30.0
const DELAY := 0.7
const DODGE := 3.0
const BLOCK_COOLDOWN := 5.0
const DEFENSE_GUARD := 0.8
# Medio ángulo del cono de puntería y desnivel máximo.
const CONE := 0.75
const HEIGHT := 9.0
const MOVES := ["CIZALLA", "CALDERA", "RESACA", "RÉPLICA"]
const ECHO_TICK := 18
const SHOCK_PACE := 0.56


static func element(r: Dictionary) -> int:
	return Affinity.types(Species.ELEMENTS[r.character], r.character, r.stage)[0]


static func reach(r: Dictionary) -> float:
	return 42.0 if r.character == 3 else RANGE


static func cooldown(r: Dictionary) -> float:
	return 2.8 if r.character == 8 else COOLDOWN


static func _has(r: Dictionary, element: int) -> bool:
	return r.stage > 0 and element in Affinity.types(Species.ELEMENTS[r.character], r.character, r.stage)


# El rival más próximo que se tiene delante, a la vista y sin protección.
static func target(racers: Array, i: int) -> int:
	var r: Dictionary = racers[i]
	var nearest := reach(r)
	var found := -1
	if r.mode == "dig":
		return found
	for j in racers.size():
		var rival: Dictionary = racers[j]
		if j == i or rival.finish > 0.0 or rival.guard > 0.0 or rival.mode == "dig" or not rival.incoming.is_empty():
			continue
		var gap: float = r.pos.distance_to(rival.pos)
		if gap > nearest or gap < 0.5 or absf(rival.y - r.y) > HEIGHT:
			continue
		if absf(wrapf(Map.bearing(r.pos, rival.pos) - r.heading, -PI, PI)) < CONE:
			nearest = gap
			found = j
	return found


static func attack(sim, i: int) -> void:
	var r: Dictionary = sim.racers[i]
	var j := target(sim.racers, i)
	if j < 0 or r.attack_cd > 0.0:
		return
	var rival: Dictionary = sim.racers[j]
	r.attack_cd = cooldown(r)
	var course: float = rival.heading + rival.steer * sim.TURN * DELAY * 0.5
	rival.incoming = {"source": i, "remaining": DELAY, "y": rival.y,
		"element": element(r), "from": r.pos, "height": r.y,
		"at": rival.pos + Map.direction(course) * rival.speed * DELAY}
	sim._event("attack", i, "", j)


# Metros entre el corredor y el punto al que va el tiro, contando lo que falta.
static func miss(r: Dictionary) -> float:
	var ahead: Vector2 = r.pos + Map.direction(r.heading) * r.speed * r.incoming.remaining
	return Vector2(ahead.distance_to(r.incoming.at), maxf(0.0, absf(r.y - r.incoming.y) - 0.4) * 2.0).length()


static func resolve(sim, j: int, block: bool) -> void:
	var r: Dictionary = sim.racers[j]
	var shot: Dictionary = r.incoming
	if shot.is_empty():
		return
	if r.finish > 0.0:
		r.incoming = {}
		return
	# El bloqueo solo cuenta con el aviso ya visible.
	if r.guard > 0.0 or (block and r.block_cd == 0.0 and r.stun == 0.0 and shot.remaining < DELAY):
		if r.guard == 0.0:
			r.block_cd = BLOCK_COOLDOWN
			if _has(r, Affinity.WATER):
				r.dash_cd = maxf(0.0, r.dash_cd - 1.0)
			r.guard = DEFENSE_GUARD
		r.incoming = {}
		sim._event("block", shot.source, "", j)
		return
	shot.remaining -= TICK
	if shot.remaining > 1e-7:
		return
	shot.remaining = 0.0
	var away := miss(r)
	r.incoming = {}
	if away >= DODGE or r.mode == "dig":
		r.guard = DEFENSE_GUARD
		if _has(r, Affinity.WIND):
			r.boost = maxf(r.boost, 0.75)
		sim._event("dodge", shot.source, "", j)
		return
	var attacker: Dictionary = sim.racers[shot.source]
	var power := 0.65 if Affinity.advantage(Species.ELEMENTS, attacker, r) else 0.4
	power += 0.12 if attacker.character == 6 else 0.0
	_blow(r, shot.element, power * (0.65 if r.character == 9 else 1.0))
	r.guard = 2.2
	r.boost = 0.0
	# No derriba a quien vuela o va por el cable: solo le quita aire.
	r.breath = maxf(0.0, r.breath - 0.15)
	if attacker.finish == 0.0:
		if _has(attacker, Affinity.FIRE):
			attacker.dash_cd = maxf(0.0, attacker.dash_cd - 0.8)
		if attacker.character == 5:
			attacker.boost = maxf(attacker.boost, 0.45)
	sim._event("strike", shot.source, "", j)


# El mismo coste aproximado en metros, repartido de forma distinta. La ventaja
# de tipos, Coral y Sombra siguen alargando o acortando el castigo.
static func _blow(r: Dictionary, kind: int, power: float) -> void:
	var seconds := power
	match kind:
		Affinity.WIND:
			r.speed *= 0.51
		Affinity.FIRE:
			# Sin frenazo inicial. El calor reduce la velocidad progresivamente.
			seconds = 0.3 + power * 1.25
		Affinity.WATER:
			r.speed *= 0.38
			seconds = 0.4 + (power - 0.4) * 1.6
		Affinity.ELECTRIC:
			r.speed *= SHOCK_PACE
			seconds = power + 0.18
	r.blow = {"element": kind, "age": 0, "ticks": roundi(seconds / TICK)}


static func advance_blow(r: Dictionary) -> void:
	var hit: Dictionary = r.blow
	hit.age += 1
	if hit.age >= hit.ticks:
		r.blow = {}
	elif hit.element == Affinity.ELECTRIC and hit.age == ECHO_TICK:
		# Es un solo golpe. No vuelve a consumir aire ni da otra bonificación.
		r.speed *= SHOCK_PACE


# También en el cable. Ningún impacto cambia de ruta o toca el control de altura.
static func speed(r: Dictionary, goal: float, rate: float) -> float:
	var hit: Dictionary = r.blow
	if not hit.is_empty():
		match hit.element:
			Affinity.WIND:
				goal *= 0.51
			Affinity.FIRE:
				goal *= 0.60
				if goal < r.speed:
					rate = 33.0
			Affinity.WATER:
				if goal > r.speed:
					rate *= 0.5
			Affinity.ELECTRIC:
				if hit.age >= ECHO_TICK:
					goal *= SHOCK_PACE
	return move_toward(r.speed, goal, rate * TICK)
