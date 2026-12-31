extends RefCounted
# Carrera en el mundo abierto: de la salida a la meta por donde permita el tipo.
# Paso fijo y sin nodos. Un estado y las mismas órdenes dan siempre la misma carrera.
const Cup = preload("res://world/cup.gd")
const Map = preload("res://world/map.gd")
const Species = preload("res://species.gd")
const Pilot = preload("res://world/pilot.gd")
const Combat = preload("res://world/combat.gd")
const State = preload("res://world/state.gd")

const TICK := 1.0 / 60.0
const CHAIN_TIME := 4.5
const REWARDS := {"arch": 3.0, "gate": 10.0, "pickup": 2.0, "pad": 2.0, "route": 4.0,
	"strike": 5.0, "stick": 3.0, "block": 3.0, "dodge": 2.0, "turbo": 3.0, "canopy": 2.0, "draft": 1.0}
const BEACH := [5, 6, 15, 17, 18, 19]
const TURN := 1.9
const GRAVITY := 23.0
const DASH_COOLDOWN := 4.0
const WIRE_REACH := 8.0
const WIRE_SPEED := 27.0
const FLIGHT := [8.0, 11.0, 14.0]
const DIG := [8.0, 11.0, 14.0]
const CEILING := 130.0
const RESCUE := 1.2
# Derrape: carga por segundo mínima y extra al cerrar la curva, y umbrales de miniturbo.
const DRIFT_SPEED := 13.0
const DRIFT_CHARGE := [0.3, 0.8]
const DRIFT_LEVELS := [0.55, 1.15]
const DRIFT_BOOST := [0.55, 1.15]
# Rebufo: distancia, carril y segundos a la espalda de un rival para coger su estela.
const DRAFT := Vector2(3.0, 15.0)
const DRAFT_LANE := 2.3
const DRAFT_TIME := 0.8
const DRAFT_SPEED := 2.6
const TRICK_COOLDOWN := 5.0
# Velocidad en el terreno propio. En tierra no hay ventaja.
const PACE := {"land": 1.0, "water": 1.20, "lava": 1.23, "wind": 1.20, "air": 0.90, "dig": 0.86, "leaf": 1.1}

var racers := []
var items := Map.items()
var nearby := {}
var obstacles := []
var training := false
var events := []
var elapsed := 0.0
var tick := 0
var rng_seed := 0
var difficulty := 1


func _init(selected := 0, level := 1, race_seed := 0) -> void:
	difficulty = clampi(level, 0, 2)
	rng_seed = race_seed
	Cup.prepare()
	# Índice espacial. Mantener el índice original para la red y las repeticiones.
	for n in items.size():
		var item: Dictionary = items[n]
		if item.kind == "rock":
			obstacles.append(item)
		var cell := Vector2i((item.at / 32.0).floor())
		for x in range(-1, 2):
			for y in range(-1, 2):
				var tile := cell + Vector2i(x, y)
				if not nearby.has(tile):
					nearby[tile] = []
				nearby[tile].append(n)
	selected = posmod(selected, 12)
	var pool := range(12)
	pool.erase(selected)
	var rng := RandomNumberGenerator.new()
	rng.seed = race_seed
	for i in Cup.SIZE:
		var at := Map.START + Vector2(((i + 1) % 3 - 1) * 3.65, -4.5 * floorf(i / 3.0))
		var r := {
			"character": selected if i == 0 else pool.pop_at(rng.randi_range(0, pool.size() - 1)), "stage": 0,
			"chain": 0, "chain_left": 0.0,
			"gate": 0, "lap": 0, "merit": 0.0, "style_xp": 0.0, "award_cd": 0.0, "cast": 0.0, "parry": 0.0, "earned": 0.0, "spark": 0.0, "pos": at, "y": Map.probe(at).y,
			"heading": 0.0, "speed": 0.0, "vertical": 0.0, "steer": 0.0, "boost": 0.0,
			"stun": 0.0, "guard": 0.0, "energy": 0.0, "dash_cd": 0.0, "breath": 1.0,
			"attack_cd": 0.0, "block_cd": 0.0, "incoming": {}, "blow": {},
			# mode: "" en la superficie, "air", "dig" o "wire".
			"mode": "", "airborne": false, "wire": -1, "along": 0.0, "way": 1.0,
			# Copas pisadas sin tocar el suelo y la última de ellas.
			"hop": 0, "perch": -1,
			# Sentido y carga del derrape, segundos de rebufo, truco en el aire y último golpe con el suelo.
			"drift": 0.0, "slide": 0.0, "draft": 0.0, "trick": false, "trick_cd": 0.0, "impact": 0.0,
			"safe": at, "safe_heading": 0.0, "finish": 0.0, "taken": {}, "used": {},
		}
		r.brain = Pilot.begin(r, difficulty, race_seed * 31 + i)
		racers.append(r)


# Los puestos sin orden los conduce la IA. orders: puesto -> orden.
func step(orders: Dictionary = {}) -> void:
	events.clear()
	for i in racers.size():
		var r: Dictionary = racers[i]
		if r.finish > 0.0:
			continue
		var order: Dictionary = Species.clean_order(orders[i]) if orders.has(i) else Pilot.decide(self, r)
		_advance(i, r, order)
		Combat.resolve(self, i, order.get("block", false))
	elapsed += TICK
	tick += 1


# Avance aproximado y barato para predecir en red: solo se simulan los puestos de keep
# y los demás siguen su rumbo hasta que llegue el siguiente estado.
func coast(orders: Dictionary, keep: Array) -> void:
	events.clear()
	for i in racers.size():
		var r: Dictionary = racers[i]
		if r.finish > 0.0:
			continue
		if i in keep:
			_advance(i, r, Species.clean_order(orders.get(i, {})))
			Combat.resolve(self, i, orders.get(i, {}).get("block", false))
		elif r.mode == "wire":
			_ride(i, r)
		else:
			r.pos += Map.direction(r.heading) * r.speed * TICK
	elapsed += TICK
	tick += 1


func snapshot() -> Dictionary:
	return State.pack(self)


func restore(data: Variant) -> bool:
	return State.unpack(self, data)


# Deja solo al puesto 0. Quien ha terminado no se mueve ni puede ser objetivo.
static func solo(character: int) -> RefCounted:
	var sim = new(character)
	for i in range(1, sim.racers.size()):
		sim.racers[i].finish = TICK
	return sim


func _event(kind: String, i: int, note := "", target := -1) -> void:
	# Los méritos se acreditan al acertar o aterrizar, nunca al pulsar el botón.
	var who := target if kind in ["block", "dodge"] else i
	var r: Dictionary = racers[who]
	if kind == "attack":
		r.cast = Combat.WINDUP[Combat.STYLE[r.character]] + Combat.RECOVERY
	elif kind == "block":
		r.parry = 0.6
	if kind in ["hit", "rescue", "strike", "short"]:
		var victim: Dictionary = racers[target] if target >= 0 else r
		victim.chain = 0
		victim.chain_left = 0.0
	if r.finish == 0.0 and kind in ["pickup", "pad", "arch", "stick", "turbo", "block", "dodge", "strike"]:
		r.chain = (r.chain % 3) + 1 if r.chain_left > 0.0 else 1
		r.chain_left = CHAIN_TIME
		if r.chain == 3:
			r.boost = maxf(r.boost, 2.0)
			r.breath = minf(1.0, r.breath + 0.35)
			events.append({"kind": "chain", "source": who, "target": who, "note": ""})
	if r.stage < 2 and r.finish == 0.0:
		var reward: float = REWARDS.get(kind, 0.0)
		# Solo las maniobras repetibles comparten un máximo por tramo.
		if kind == "gate":
			r.style_xp = 0.0
		elif kind in ["stick", "draft", "turbo", "canopy"]:
			reward = minf(reward, 6.0 - r.style_xp) if r.award_cd == 0.0 else 0.0
			r.style_xp += reward
			if reward > 0.0:
				r.award_cd = 1.0
		if reward > 0.0:
			r.merit = minf(200.0, r.merit + reward)
			var before: float = r.energy
			r.energy = clampf(r.merit - r.stage * 100.0, 0.0, 100.0)
			if r.energy > before:
				r.earned = r.energy - before
				r.spark = 1.15
	events.append({"kind": kind, "source": i, "target": i if target < 0 else target, "note": note})


func remaining(r: Dictionary) -> float:
	return Cup.remaining(r)


func rank_of(index: int) -> int:
	var me: Dictionary = racers[index]
	var rank := 1
	for i in racers.size():
		var other: Dictionary = racers[i]
		if i == index:
			continue
		if me.finish > 0.0:
			rank += int(other.finish > 0.0 and (other.finish < me.finish or (other.finish == me.finish and i < index)))
		else:
			rank += int(other.finish > 0.0 or remaining(other) < remaining(me) or (remaining(other) == remaining(me) and i < index))
	return rank


static func capacity(r: Dictionary) -> float:
	return (DIG if Species.travel_kind(r.character) == "dig" else FLIGHT)[r.stage]


static func routes(r: Dictionary) -> Array:
	return Map.routes_for(r.character, r.stage)


# Ruta que se está usando, para el HUD, el sonido y las marcas.
static func route(r: Dictionary) -> String:
	if r.hop > 0:
		return "leaf"
	return r.mode if r.mode != "" else Map.ZONE_ROUTE[Map.zone(r.pos, r.y)]


# Si se puede pisar esa zona. Bajo tierra se atraviesan los muros.
static func allowed(r: Dictionary, zone: int) -> bool:
	if r.mode == "dig":
		return true
	match zone:
		Map.LAND: return true
		Map.WALL: return false
		Map.WIND: return "wind" in routes(r)
	return Map.ZONE_ROUTE[zone] in routes(r)


static func can_wire(r: Dictionary) -> bool:
	return r.mode == "" and "wire" in routes(r) and Map.nearest_wire(r.pos).gap < WIRE_REACH


func _advance(i: int, r: Dictionary, order: Dictionary) -> void:
	if not r.blow.is_empty():
		Combat.advance_blow(r)
	for key in ["boost", "stun", "guard", "dash_cd", "attack_cd", "block_cd", "trick_cd", "award_cd", "cast", "parry", "spark", "chain_left"]:
		r[key] = maxf(0.0, r[key] - TICK)
	r.steer = move_toward(r.steer, order.steer, (9.5 if is_zero_approx(order.steer) else 6.5) * TICK)
	if r.stun == 0.0:
		_act(i, r, order)
		if order.get("attack", false):
			Combat.attack(self, i)
	_draft(i, r)
	if r.mode == "wire":
		_ride(i, r)
	else:
		_drive(i, r, order)
	_touch(i, r)
	var current := route(r)
	if not r.used.has(current):
		r.used[current] = true
		if current != "land":
			_event("route", i, current)
	if not training:
		Cup.advance(self, i, r)


func _act(i: int, r: Dictionary, order: Dictionary) -> void:
	if order.get("evolve", false) and r.stage < 2 and r.energy >= 100.0:
		r.stage += 1
		r.energy = clampf(r.merit - r.stage * 100.0, 0.0, 100.0)
		r.boost = maxf(1.0, r.boost)
		_event("evolve", i)
	if r.mode == "wire":
		if order.get("dash", false) or order.get("jump", false):
			_leave_wire(r)
		return
	var travel: String = Species.travel_kind(r.character)
	if order.get("dash", false):
		if can_wire(r):
			var hook := Map.nearest_wire(r.pos)
			var a := Map.wire_point(hook.index, hook.s - 1.0)
			var b := Map.wire_point(hook.index, hook.s + 1.0)
			r.way = 1.0 if Vector2(b.x - a.x, b.z - a.z).dot(Map.direction(r.heading)) >= 0.0 else -1.0
			r.wire = hook.index
			r.along = hook.s
			r.mode = "wire"
			_event("dash", i)
			return
		if r.mode == "air":
			r.mode = ""
			r.airborne = true
			return
		if r.mode == "dig":
			# Bajo la roca no hay salida: hay que llegar al otro lado.
			if allowed({"mode": "", "character": r.character, "stage": r.stage}, Map.zone(r.pos)) and not Map.built_at(r.pos, Map.probe(r.pos).y):
				_surface(r)
			else:
				_event("denied", i, "Sigue: aquí no hay salida")
			return
		if travel in ["air", "dig"] and r.breath > 0.2 and (travel == "air" or not r.airborne):
			# En agua o lava no se excava.
			if travel == "air" or Map.zone(r.pos) in [Map.LAND, Map.WIND]:
				r.mode = travel
				r.airborne = travel == "air"
				r.vertical = 0.0
				_event("dash", i)
				return
		if r.dash_cd == 0.0:
			r.boost = maxf(1.0, r.boost)
			r.dash_cd = 3.2 if r.character == 4 else DASH_COOLDOWN
			if r.character == 1:
				r.guard = maxf(r.guard, 1.0)
			_event("dash", i)
	if order.get("jump", false) and r.mode == "" and not r.airborne:
		r.vertical = 11.0
		r.airborne = true
		_event("jump", i)
	elif order.get("jump", false) and r.mode == "" and not r.trick and r.trick_cd == 0.0 and r.y > Map.probe(r.pos, false, r.y).y + 0.8:
		# Segundo toque en el aire: pirueta. El premio llega al caer bien.
		r.trick = true
		r.trick_cd = TRICK_COOLDOWN
		_event("trick", i)


# A la espalda de un rival se gana velocidad tras aguantar un momento.
func _draft(i: int, r: Dictionary) -> void:
	var sheltered := false
	if r.mode != "dig" and r.speed > 15.0 and r.stun == 0.0:
		var ahead := Map.direction(r.heading)
		for other in racers:
			var to: Vector2 = other.pos - r.pos
			var depth := to.dot(ahead)
			if depth > DRAFT.x and depth < DRAFT.y and absf(to.cross(ahead)) < DRAFT_LANE and absf(other.y - r.y) < 3.0 \
					and other.finish == 0.0 and other.speed > 15.0 and other.mode != "dig":
				sheltered = true
				break
	var before: float = r.draft
	r.draft = minf(DRAFT_TIME + 0.4, r.draft + TICK) if sheltered else maxf(0.0, r.draft - 2.0 * TICK)
	if before < DRAFT_TIME and r.draft >= DRAFT_TIME:
		_event("draft", i)


# Frenar girando con el acelerador puesto cruza al corredor. Al soltar, la carga
# acumulada se convierte en un miniturbo. Devuelve si sigue derrapando.
func _slide(i: int, r: Dictionary, order: Dictionary) -> bool:
	var held: bool = order.get("dive", false) and order.throttle > 0.2 and r.mode == "" and not r.airborne and r.stun == 0.0 and r.speed > DRIFT_SPEED * 0.7
	if held and r.drift == 0.0 and absf(order.steer) > 0.3 and r.speed > DRIFT_SPEED:
		r.drift = signf(order.steer)
		r.slide = 0.0
		_event("drift", i)
	if r.drift == 0.0:
		return false
	if held:
		r.slide = minf(1.6, r.slide + TICK * (DRIFT_CHARGE[0] + DRIFT_CHARGE[1] * maxf(0.0, r.steer * r.drift)))
		return true
	var level := int(r.slide >= DRIFT_LEVELS[0]) + int(r.slide >= DRIFT_LEVELS[1])
	if level > 0 and not r.airborne and r.stun == 0.0 and r.mode == "":
		r.boost = maxf(r.boost, DRIFT_BOOST[level - 1])
		_event("turbo", i, str(level))
	r.drift = 0.0
	r.slide = 0.0
	return false


func _surface(r: Dictionary) -> void:
	r.mode = ""
	r.airborne = false
	r.y = Map.probe(r.pos).y


func _leave_wire(r: Dictionary) -> void:
	r.mode = ""
	r.wire = -1
	r.airborne = true
	r.vertical = 3.0


func _ride(_i: int, r: Dictionary) -> void:
	r.speed = Combat.speed(r, WIRE_SPEED + r.stage + (4.0 if r.boost > 0.0 else 0.0), 30.0)
	r.along += r.speed * r.way * TICK
	var total := Map.wire_length(r.wire)
	var at := Map.wire_point(r.wire, clampf(r.along, 0.0, total))
	var next := Vector2(at.x, at.z)
	if next.distance_to(r.pos) > 0.001:
		r.heading = lerp_angle(r.heading, Map.bearing(r.pos, next), 0.25)
	r.pos = next
	r.y = move_toward(r.y, at.y, 46.0 * TICK)
	r.breath = minf(1.0, r.breath + TICK / 7.0)
	r.drift = 0.0
	r.slide = 0.0
	if r.along <= 0.0 or r.along >= total:
		_leave_wire(r)


func _drive(i: int, r: Dictionary, order: Dictionary) -> void:
	var here := Map.probe(r.pos, false, r.y)
	var medium: String = "leaf" if r.hop > 0 else (r.mode if r.mode != "" else Map.ZONE_ROUTE[int(here.x)])
	var axis := float(order.get("rise", false)) - float(order.get("dive", false))
	# Entre copas se corrige más el rumbo.
	var turn := TURN * (1.3 if order.throttle < 0.3 or r.hop > 0 else 1.0) * (0.0 if r.stun > 0.0 else 1.0)
	if not r.blow.is_empty() and r.blow.element == Combat.Affinity.WIND:
		turn *= 0.25
	# A poca velocidad también se puede girar para salir de un rincón.
	var sliding := _slide(i, r, order)
	r.heading = wrapf(r.heading + (r.drift * 0.6 + r.steer * 0.8 if sliding else r.steer) * turn * TICK, -PI, PI)
	var goal: float = (22.0 + r.stage * 1.5) * PACE.get(medium, 1.0) * order.throttle
	if sliding:
		goal *= 0.95
	if r.draft >= DRAFT_TIME:
		goal += DRAFT_SPEED
	if r.boost > 0.0:
		goal += 7.0
	if r.stun > 0.0:
		# Un golpe frena, pero no planta al corredor en seco. El rescate sí.
		goal *= 0.4 if r.stun <= 0.8 else 0.0
	if r.gate in BEACH and r.mode == "" and Map.shore(r.pos) < 33.0:
		goal *= 1.27
	if r.mode == "dig" and r.breath <= 0.0:
		goal = minf(goal, 11.0)
	r.speed = Combat.speed(r, goal, 33.0 if r.boost > 0.0 or r.stun > 0.0 else 17.0)
	_walk(i, r)
	var spot := Map.probe(r.pos, false, r.y)
	var ground := spot.y
	match r.mode:
		"dig":
			r.y = move_toward(r.y, Map.tunnel(r.pos), 16.0 * TICK)
			r.breath = maxf(0.0, r.breath - TICK / capacity(r))
			if r.breath <= 0.0 and int(spot.x) == Map.LAND and not Map.built_at(r.pos, ground):
				_surface(r)
		"air":
			r.breath = maxf(0.0, r.breath - TICK / capacity(r))
			# Sin tocar nada se mantiene la altura. El relieve cercano empuja hacia arriba.
			var climb := axis * (13.0 if axis > 0.0 else 18.0)
			if axis == 0.0 and r.y < ground + 5.0:
				climb = 9.0
			r.vertical = move_toward(r.vertical, climb, 60.0 * TICK)
			r.y = minf(CEILING, r.y + r.vertical * TICK)
			if r.y < ground + 1.0:
				if int(spot.x) == Map.WALL:
					# Rozar la montaña frena, pero nunca encierra.
					r.speed = minf(r.speed, 12.0)
					r.y = move_toward(r.y, ground + 1.0, 26.0 * TICK)
				elif axis < 0.0:
					r.y = maxf(r.y, ground)
				else:
					r.y = maxf(r.y, ground + 0.3)
			if r.breath <= 0.0 or (axis < 0.0 and r.y <= ground + 0.05):
				r.mode = ""
				r.airborne = true
		"":
			if r.airborne:
				r.vertical = maxf(-30.0, r.vertical - GRAVITY * TICK)
				var before: float = r.y
				r.y += r.vertical * TICK
				# También cuenta llegar arriba con el impulso casi agotado.
				if r.vertical < 4.0:
					_perch(i, r, before)
				if r.y <= ground:
					r.y = ground
					r.impact = -r.vertical
					r.vertical = 0.0
					r.airborne = false
					if r.impact > 7.0:
						_event("land", i)
					if r.trick:
						r.trick = false
						if allowed(r, int(spot.x)):
							r.boost = maxf(r.boost, 0.7)
							_event("stick", i)
					if not allowed(r, int(spot.x)):
						_rescue(i, r, int(spot.x))
						return
			elif r.y - ground > 0.55:
				# Un borde lanza al corredor en vez de pegarlo al suelo de abajo.
				r.airborne = true
				r.vertical = 0.0
			elif ground - r.y > 1.2:
				# Un escalón alto, como el estribo de un viaducto, se trepa en unos fotogramas.
				r.y += minf(ground - r.y, 26.0 * TICK)
			else:
				r.y = ground
	if r.mode != "" or not r.airborne:
		r.hop = 0
		r.perch = -1
	if r.mode == "" and not r.airborne:
		r.breath = minf(1.0, r.breath + TICK / 5.0)
		if int(spot.x) == Map.LAND:
			r.safe = r.pos
			r.safe_heading = r.heading


# Salto que llega a un punto a la velocidad que se lleva. El rumbo lo pone cada cual.
static func _spring(r: Dictionary, to: Vector2, height: float) -> void:
	# Entre copas se acelera nada más rebotar.
	var pace: float = maxf(r.speed, (22.0 + r.stage * 1.5) * PACE.leaf + (5.0 if r.boost > 0.5 else 0.0)) if r.hop > 0 else maxf(r.speed, 14.0)
	var time := clampf(r.pos.distance_to(to) / pace, 0.5, 1.6)
	# Un poco de margen para caer sobre la copa y no rozarla.
	r.vertical = clampf((height + 0.3 - r.y + 0.5 * GRAVITY * time * time) / time, 5.0, 26.0)
	r.airborne = true


# Al caer sobre una copa se rebota hacia la siguiente. La última deja en el camino.
func _perch(i: int, r: Dictionary, before: float) -> void:
	for grove in Map.canopies():
		for k in grove.spots.size():
			var top: Vector3 = grove.spots[k]
			var skims: bool = r.y >= top.y and r.y < top.y + 0.9
			if k == r.perch or not skims and (before < top.y or r.y > top.y) or Vector2(top.x, top.z).distance_to(r.pos) > Map.CANOPY_REACH:
				continue
			r.y = top.y
			r.hop += 1
			r.perch = k
			if k + 1 < grove.spots.size():
				var next: Vector3 = grove.spots[k + 1]
				_spring(r, Vector2(next.x, next.z), next.y)
			else:
				r.boost = maxf(r.boost, 1.5)
				_spring(r, grove.exit, Map.probe(grove.exit).y)
			_event("canopy", i, "%d / %d" % [k + 1, grove.spots.size()])
			return


# Avanza y resbala por el borde de lo que no puede pisar.
func _walk(i: int, r: Dictionary) -> void:
	var step: float = r.speed * TICK
	if step <= 0.0:
		return
	var flying: bool = r.mode == "air" or r.airborne
	var blocked := -1
	for angle in [0.0, 0.3, -0.3, 0.65, -0.65, 1.05, -1.05, 1.5, -1.5]:
		var next: Vector2 = r.pos + Map.direction(r.heading + angle) * step * cos(angle)
		next = next.clamp(Map.BOUNDS.position, Map.BOUNDS.end)
		var spot := Map.probe(next, false, r.y)
		var open: bool = allowed(r, int(spot.x))
		if flying:
			# En el aire solo estorba la roca que queda más alta que el corredor.
			open = r.mode == "air" or int(spot.x) != Map.WALL or r.y > spot.y
		# Quien ya está dentro, por haber caído desde el aire, puede salir.
		if open and r.mode != "dig" and Map.built_at(next, r.y) and not Map.built_at(r.pos, r.y):
			open = false
			spot.x = Map.LAND
		if open:
			r.pos = next
			if angle != 0.0:
				r.heading = wrapf(r.heading + angle * minf(1.0, 5.0 * TICK), -PI, PI)
				r.speed = maxf(minf(r.speed, 9.0), r.speed * (1.0 - 1.6 * absf(angle) * TICK))
				if blocked >= 0:
					_event("denied", i, reason(blocked))
			return
		if angle == 0.0:
			blocked = int(spot.x)
	r.speed = 0.0
	_event("denied", i, reason(blocked))


static func reason(zone: int) -> String:
	match zone:
		Map.WATER: return "Al agua solo entran los de agua"
		Map.LAVA: return "En la lava solo aguantan los de fuego"
		Map.WIND: return "El vendaval solo deja pasar a los de viento"
		Map.LAND: return "Hay una construcción delante"
		Map.WALL: return "La roca se cruza volando o bajo tierra"
	return ""


# Cae donde no puede estar: vuelve al último suelo firme y pierde tiempo.
func _rescue(i: int, r: Dictionary, zone: int) -> void:
	r.pos = r.safe
	r.heading = r.safe_heading
	r.y = Map.probe(r.pos).y
	r.speed = 0.0
	r.vertical = 0.0
	r.airborne = false
	r.mode = ""
	r.hop = 0
	r.perch = -1
	r.boost = 0.0
	r.trick = false
	r.drift = 0.0
	r.slide = 0.0
	r.breath = 1.0
	r.blow = {}
	r.stun = RESCUE
	r.guard = RESCUE + 1.0
	_event("rescue", i, reason(zone))


func _touch(i: int, r: Dictionary) -> void:
	for n in nearby.get(Vector2i((r.pos / 32.0).floor()), []):
		var item: Dictionary = items[n]
		if absf(item.at.x - r.pos.x) > 6.0 or absf(item.at.y - r.pos.y) > 6.0:
			continue
		var gap: float = item.at.distance_to(r.pos)
		match item.kind:
			"arch":
				if r.taken.has(n) or route(r) != item.route or r.stun > 0.0:
					continue
				var side := Map.direction(item.heading + PI * 0.5)
				var delta: Vector2 = r.pos - item.at
				if absf(delta.dot(side)) < 4.5 and absf(delta.dot(Map.direction(item.heading))) < 1.65 and absf(r.y - item.y) < (5.0 if r.mode == "air" else 3.5):
					r.taken[n] = true
					r.breath = minf(1.0, r.breath + 0.15)
					_event("arch", i)
			"ring":
				if r.mode == "air" and gap < 6.0 and absf(item.y - r.y) < 9.0 and not r.taken.has(n):
					r.taken[n] = true
					r.breath = minf(1.0, r.breath + 0.6)
					r.boost = maxf(r.boost, 1.0)
					_event("pickup", i)
			"orb":
				if gap < 2.6 and r.mode != "dig" and absf(item.y - r.y) < 3.0 and not r.taken.has(n):
					r.taken[n] = true
					r.breath = minf(1.0, r.breath + 0.25)
					_event("pickup", i)
			"pad":
				if gap < 2.6 and r.mode == "" and not r.airborne:
					r.boost = maxf(r.boost, 1.5)
					if not r.taken.has(n):
						r.taken[n] = true
						_event("pad", i)
			"spring":
				if gap < 3.4 and r.mode == "" and not r.airborne and r.stun == 0.0:
					var first: Vector3 = Map.canopies()[item.grove].spots[0]
					_spring(r, Vector2(first.x, first.z), first.y)
					_event("spring", i)
			"rock":
				if gap < 1.8 and r.mode == "" and r.y < item.y + 0.8 and r.guard == 0.0:
					r.stun = 0.45
					r.guard = 2.0
					r.speed *= 0.4
					_event("hit", i)
