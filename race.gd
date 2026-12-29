extends RefCounted

const Affinity = preload("res://affinities.gd")
const Ai = preload("res://ai.gd")
const LENGTH: = 800.0
const LAPS := 3
const TICK := 1.0 / 60.0
const SNAPSHOT_VERSION := 6
const FREE_VERSION := 7
const Navigation = preload("res://navigation.gd")
const Mobility = preload("res://mobility.gd")
const PILOT_TIME := [0.0, 3.2, 5.0]
const SKY_GATES := [Vector3(90, 11, 8), Vector3(118, 18, 8.5), Vector3(148, 13, 7)]
const FINISH := LENGTH * LAPS
const EDGE: = 5.3
const SHORE := 6.0
const BAY_EDGE := 23.0
# Separación mínima con el acantilado para seguir contando como agua.
const WALL_GAP := 0.01
const BAY_ORBS := [Vector2(98, 10), Vector2(123, 16), Vector2(149, 12)]
# Impulso mínimo al surfear por un orbe de la bahía.
const SURF_GATE_BOOST := 0.8
const ELEMENTS := [0, 1, 2, 0, 1, 2, 0, 1, 2, 0, 1, 2]
const SKILLS := [
	"Turbo largo", "Escudo al correr", "Gran salto", "Ataque lejano",
	"Impulso veloz", "Absorción", "Golpe potente", "Agilidad",
	"Recarga rápida", "Resistencia", "Afinidad orbital", "Superrampa"
]
const DASH_COOLDOWN: = 4.0
const ATTACK_COOLDOWN: = 3.5
const ATTACK_RANGE: = 30.0
const ATTACK_DELAY := 0.7
const DODGE_WIDTH := 1.8
const BLOCK_COOLDOWN := 5.0
const DEFENSE_GUARD := 0.8
const ACTIONS := ["jump", "dash", "attack", "evolve", "block", "rise", "dive"]
const TRAVEL_KINDS := [
	"air", "air", "water", "water", "dig", "dig",
	"water", "air", "dig", "air", "water", "dig"
]
const TRAVEL_DURATION := [0.0, 0.8, 1.25]
const WIRE_SPANS := [Vector2(30, 165), Vector2(610, 760)]
const WIRE_HEIGHT := 3.2
const WIRE_CHARACTERS := [5, 11]
const TIMERS: = ["travel_left", "boost", "stun", "attack_cd", "dash_cd", "guard", "block_cd"]

var racers: Array = []
var items: Array = []
var events: Array = []
var elapsed: = 0.0
var tick := 0
var difficulty := Ai.NORMAL
var rng_seed := 0
# Con navegación libre el avance sale del rumbo. Sin ella, del eje de la pista.
var free := false


func _init(selected: int = 0, level: int = Ai.NORMAL, race_seed: int = 0, free_run := false) -> void :
	free = free_run
	difficulty = clampi(level, Ai.EASY, Ai.HARD)
	rng_seed = race_seed
	for i in range(ELEMENTS.size()):
		racers.append({
			"character": posmod(selected + i, ELEMENTS.size()), "stage": 0,
			"distance": floorf(i / 3.0) * 3.0, "lane": [0.0, -3.4, 3.4][i % 3],
			"speed": 0.0, "height": 0.0, "vertical": 0.0, "steer": 0.0, 
			"energy": 0.0, "evolved": false, "boost": 0.0, "stun": 0.0, 
			"attack_cd": 0.0, "dash_cd": 0.0, "guard": 0.0, "finish": 0.0,
			"block_cd": 0.0, "incoming": {}, "travel_left": 0.0, "wire": {}, "piloting": false, "depth": 0.0
		})
		if free:
			racers[i].merge(Navigation.fields(racers[i].distance))


	for sector in range(8):
		var base: = 100.0 * sector
		var side: = 1.0 if sector % 2 == 0 else -1.0
		_place(base + 22.0, 0.0 if sector % 3 == 0 else side * 3.4, "orb")
		_place(base + 48.0, - side * 3.4, "pad")
		_place(base + 71.0, 0.0, "rock")
		if sector % 2 == 1:
			_place(base + 71.0, - side * 3.4, "rock")
		_place(base + 87.0, side * 3.4, "orb")


	for at in BAY_ORBS:
		_place(at.x, at.y, "orb")
	for s in [258, 285, 317]:
		_place(s, -17.0, "pad" if s == 285 else "orb")


func _place(s: float, lane: float, kind: String) -> void :
	items.append({"s": s, "lane": lane, "kind": kind, "taken": 0})


func _event(kind: String, source: int, target: int) -> void :
	events.append({"kind": kind, "source": source, "target": target})


func rank_of(index: int) -> int:
	var rank: = 1
	var me: Dictionary = racers[index]
	for i in range(racers.size()):
		var rival: Dictionary = racers[i]
		if rival.distance > me.distance:
			rank += 1
		elif rival.distance == me.distance:
			if rival.finish < me.finish or (rival.finish == me.finish and i < index):
				rank += 1
	return rank


# command es la orden del jugador local, que ocupa el puesto slot.
func step(dt: float, command: Dictionary, peer_commands: Dictionary = {}, slot: int = 0) -> void :
	events.clear()
	var orders := peer_commands.duplicate()
	orders[slot] = command
	while dt > 1e-07:
		var length: = minf(dt, TICK)
		dt -= length
		_tick(length, orders)


# Un tick exacto. orders: puesto -> orden. La IA conduce los puestos sin orden.
func advance_tick(orders: Dictionary) -> void:
	events.clear()
	_tick(TICK, orders)


func _tick(dt: float, orders: Dictionary) -> void:
	var inputs := []
	var lead := 0.0
	for racer in racers:
		lead = maxf(lead, racer.distance)
	for i in range(racers.size()):
		if racers[i].finish > 0.0:
			inputs.append({})
		elif orders.has(i):
			inputs.append(clean_order(orders[i]))
		else:
			inputs.append(_ai(i, lead))
	for i in range(racers.size()):
		if racers[i].finish == 0.0:
			_act(i, dt, inputs[i])
	for i in range(racers.size()):
		if racers[i].finish == 0.0:
			_move(i, dt, inputs[i])
			if not racers[i].incoming.is_empty():
				_resolve_attack(i, dt, inputs[i].get("block", false))
	elapsed += dt
	tick += 1


# Comprueba la forma de una orden recibida. Los ejes fuera de rango se admiten y se limitan.
static func valid_order(raw: Variant) -> bool:
	if not raw is Dictionary:
		return false
	for key in raw:
		var value: Variant = raw[key]
		if key is String and key in ACTIONS:
			if not value is bool:
				return false
		elif not key is String or key not in ["steer", "throttle"] \
				or not (value is float or value is int) or not is_finite(value):
			return false
	return true


# Última defensa de la simulación: solo pasan ejes finitos y acciones booleanas.
static func clean_order(raw: Variant) -> Dictionary:
	var order := {"steer": 0.0, "throttle": 0.0}
	if not raw is Dictionary:
		return order
	for axis in order:
		var value: Variant = raw.get(axis)
		if (value is float or value is int) and is_finite(value):
			order[axis] = clampf(value, -1.0 if axis == "steer" else 0.0, 1.0)
	for action in ACTIONS:
		if raw.get(action) is bool:
			order[action] = raw[action]
	return order


# Todo lo que necesita la simulación para continuar. Los objetos fijos salen de _init
# y los eventos ya emitidos no se incluyen.
func snapshot() -> Dictionary:
	return {"version": FREE_VERSION if free else SNAPSHOT_VERSION, "tick": tick, "elapsed": elapsed,
		"difficulty": difficulty, "seed": rng_seed, "racers": racers.duplicate(true),
		"taken": items.map(func(item): return item.taken)}


# Devuelve false y no cambia nada si la instantánea no es válida.
func restore(data: Variant) -> bool:
	if not _valid_snapshot(data):
		return false
	tick = data.tick
	elapsed = data.elapsed
	difficulty = data.difficulty
	rng_seed = data.seed
	free = data.version == FREE_VERSION
	racers = data.racers.duplicate(true)
	for i in items.size():
		items[i].taken = data.taken[i]
	events.clear()
	return true


func _valid_snapshot(data: Variant) -> bool:
	if not _same_shape(data, snapshot()) or data.version not in [SNAPSHOT_VERSION, FREE_VERSION] \
			or data.tick < 0 or data.elapsed < 0.0 \
			or data.difficulty < Ai.EASY or data.difficulty > Ai.HARD \
			or data.racers.size() != racers.size() or data.taken.size() != items.size():
		return false
	for taken in data.taken:
		if not taken is int or taken < 0 or taken >= 1 << racers.size():
			return false
	var with_heading: bool = data.version == FREE_VERSION
	var model: Dictionary = racers[0].duplicate()
	for key in Navigation.fields(0.0):
		model.erase(key)
	if with_heading:
		model.merge(Navigation.fields(0.0))
	return data.racers.all(func(r): return _valid_racer(r, model) and (not with_heading or Navigation.valid(r, FINISH)))


func _valid_racer(r: Variant, model: Dictionary) -> bool:
	if not _same_shape(r, model) or r.character < 0 or r.character >= ELEMENTS.size() \
			or r.stage < 0 or r.stage > 2 or r.distance < 0.0 or r.distance > FINISH \
			or r.lane < left_edge(r.distance) or r.lane > right_edge(r.distance) or absf(r.steer) > 1.0 or r.energy < 0.0 or r.energy > 100.0 \
			or r.travel_left > (PILOT_TIME[r.stage] if r.piloting else TRAVEL_DURATION[r.stage]) or r.speed < 0.0 or r.height < 0.0 or r.finish < 0.0:
		return false
	for key in TIMERS:
		if r[key] < 0.0:
			return false
	if r.depth < 0.0 or r.depth > Mobility.DIG_LIMIT[r.stage] or (r.depth > 0.0 and (r.height > 0.0 or travel_kind(r.character) != "dig")):
		return false
	if r.lane < -EDGE and under_roots(r) and r.depth < 1.1:
		return false
	if r.piloting and (not r.wire.is_empty() or r.stage == 0 or travel_kind(r.character) == "water"):
		return false
	var wire: Dictionary = r.wire
	if not wire.is_empty():
		if not _same_shape(wire, {"lane": 0.0, "height": 0.0, "duration": 0.0}) \
				or r.character not in WIRE_CHARACTERS or r.travel_left <= 0.0 \
				or wire.duration not in [TRAVEL_DURATION[1], TRAVEL_DURATION[2]] \
				or wire.duration > TRAVEL_DURATION[r.stage] or r.travel_left > wire.duration \
				or absf(wire.lane) > EDGE or wire.height < 0.0:
			return false
	var shot: Dictionary = r.incoming
	return shot.is_empty() or (_same_shape(shot, {"source": 0, "lane": 0.0, "remaining": 0.0}) \
		and shot.source >= 0 and shot.source < racers.size() and shot.lane >= -21.3 and shot.lane <= BAY_EDGE \
		and shot.remaining > 0.0 and shot.remaining <= ATTACK_DELAY)


# Mismas claves y tipos que el modelo, con decimales finitos.
static func _same_shape(data: Variant, model: Dictionary) -> bool:
	if not data is Dictionary or data.size() != model.size():
		return false
	for key in model:
		if not data.has(key) or typeof(data[key]) != typeof(model[key]):
			return false
		if data[key] is float and not is_finite(data[key]):
			return false
	return true


# La orilla se abre gradualmente. Se puede cruzar en ambos sentidos durante la vuelta.
# Ramal del arroyo. Los límites también gobiernan la malla, los rivales y las repeticiones.
static func branch_width(distance: float) -> float:
	var s := fposmod(distance, LENGTH)
	return smoothstep(216.0, 254.0, s) * (1.0 - smoothstep(322.0, 360.0, s))


static func branch_island(distance: float) -> float:
	var s := fposmod(distance, LENGTH)
	return smoothstep(238.0, 262.0, s) * (1.0 - smoothstep(314.0, 338.0, s))


static func left_edge(distance: float) -> float:
	return -EDGE - 16.0 * branch_width(distance)


static func branch_lane(distance: float, lane: float, previous: float) -> float:
	var island := branch_island(distance)
	var x := maxf(left_edge(distance), lane)
	if island <= 0.0:
		return x
	# Al bifurcarse se conserva el lado elegido, incluso a velocidad de impulso.
	return minf(-9.0 - 3.65 * island, x) if previous < -9.0 else maxf(-9.0 + 3.65 * island, x)


static func floor_offset(distance: float, lane: float) -> float:
	if lane > SHORE:
		return -sea_drop(distance)
	if lane >= -6.0:
		return 0.0
	var s := fposmod(distance, LENGTH)
	return 2.0 * smoothstep(238.0, 266.0, s) * (1.0 - smoothstep(310.0, 338.0, s)) * smoothstep(6.0, 12.0, -lane)


static func right_edge(distance: float) -> float:
	var s := fmod(distance, LENGTH)
	return EDGE + (BAY_EDGE - EDGE) * smoothstep(60.0, 100.0, s) * (1.0 - smoothstep(145.0, 196.0, s))


# Metros que baja el agua respecto a la carretera. Vuelve a su nivel antes de que
# la orilla devuelva a los corredores al asfalto.
static func sea_drop(distance: float) -> float:
	var s := fmod(distance, LENGTH)
	return 4.0 * smoothstep(60.0, 80.0, s) * (1.0 - smoothstep(150.0, 185.0, s))


static func lagoon(r: Dictionary) -> bool:
	return r.lane > SHORE and r.height == 0.0


# Cruzar bajo las raíces entre la calzada y el puente. Si termina el impulso
# dentro de la isleta, guiar hacia la boca más cercana antes de salir.
static func under_roots(r: Dictionary) -> bool:
	var gap := 3.65 * branch_island(r.distance)
	return gap > 0.0 and absf(r.lane + 9.0) < gap - 0.0001


static func _tunnel(r: Dictionary, offset: float, dt: float) -> void:
	var gap := 3.65 * branch_island(r.distance)
	var under := under_roots(r)
	if not under and (r.depth < 1.35 or gap == 0.0):
		_shift_lane(r, offset)
		return
	if under and (r.depth < 1.18 or r.travel_left <= 0.4):
		var side := -1.0 if r.lane < -9.0 else 1.0
		offset = side * 13.0 * dt
	r.lane = clampf(r.lane + offset, left_edge(r.distance), EDGE)
	if under_roots(r):
		r.depth = maxf(r.depth, 1.1)
		r.vertical = minf(0.0, r.vertical) if r.depth <= 1.1 else r.vertical


# Al cruzar el borde se conserva la altura absoluta y cambia la superficie de referencia.
static func _shift_lane(r: Dictionary, offset: float) -> void:
	var edge := right_edge(r.distance)
	var drop := sea_drop(r.distance)
	var at_sea: bool = r.lane > SHORE
	var lane := minf(edge, r.lane + offset)
	if lane < -EDGE or r.lane < -EDGE:
		lane = branch_lane(r.distance, lane, r.lane)
	if at_sea != (lane > SHORE):
		if at_sea:
			if r.height >= drop:
				r.height -= drop
			else:
				lane = minf(SHORE + WALL_GAP, edge)
		elif r.height > 0.0:
			r.height += drop
		else:
			lane = SHORE
	r.lane = lane


static func travel_kind(character: int) -> String:
	return TRAVEL_KINDS[character]


# El enganche se decide una vez al pulsar impulso. Se reserva espacio para
# recorrer todo el trayecto a velocidad máxima, más un paso de margen.
static func can_wire(r: Dictionary) -> bool:
	if r.character not in WIRE_CHARACTERS or r.stage == 0 or absf(r.lane) > EDGE:
		return false
	var offset := fmod(r.distance, LENGTH)
	var reach: float = maxf(32.0, r.speed) * (TRAVEL_DURATION[r.stage] + TICK)
	for span in WIRE_SPANS:
		if offset >= span.x and offset + reach <= span.y:
			return true
	return false


static func wire_progress(r: Dictionary) -> float:
	if r.wire.is_empty():
		return 0.0
	return clampf(1.0 - r.travel_left / r.wire.duration, 0.0, 1.0)


# Solo el impulso manual (o su equivalente de IA) activa el desplazamiento.
# Un salto suspende el túnel o la corriente hasta volver a tocar el suelo.
static func travel_mode(r: Dictionary) -> String:
	if r.finish == 0.0 and r.stun == 0.0 and r.stage > 0 and lagoon(r) and travel_kind(r.character) == "water":
		return "water"
	if r.travel_left <= 0.000001 or r.finish > 0.0:
		return ""
	if not r.wire.is_empty():
		return "wire"
	var mode := travel_kind(r.character)
	return mode if mode == "air" or r.height == 0.0 else ""


func _act(i: int, dt: float, cmd: Dictionary) -> void :
	var r: Dictionary = racers[i]
	for key in TIMERS:
		r[key] = maxf(r[key] - dt, 0.0)
	if r.stun > 0.0:
		return
	if cmd.get("evolve", false) and r.stage < 2 and r.energy >= 100.0:
		r.stage += 1
		r.evolved = true
		r.energy = 0.0
		r.boost = maxf(1.0, r.boost)
		_event("evolve", i, i)
	if r.travel_left <= 0.000001:
		r.piloting = false
	if cmd.get("jump", false) and r.height == 0.0 and r.depth == 0.0 and not r.piloting:
		r.vertical = 10.0 + r.stage * 1.5 + (1.5 if r.character == 2 else 0.0)
	if cmd.get("dash", false) and r.dash_cd == 0.0 and not r.piloting and r.depth == 0.0:
		r.boost = maxf(1.35 if r.character == 0 else 1.0, r.boost)
		if r.character == 1:
			r.guard = maxf(r.guard, 1.0)
		r.travel_left = TRAVEL_DURATION[r.stage]
		if can_wire(r) and not cmd.get("dive", false):
			r.wire = {"lane": r.lane, "height": r.height, "duration": r.travel_left}
		r.dash_cd = 3.2 if r.character == 4 else DASH_COOLDOWN
		_event("dash", i, i)
	if cmd.get("attack", false) and r.attack_cd == 0.0:
		_attack(i)


func attack_range(i: int) -> float:
	return 42.0 if racers[i].character == 3 else ATTACK_RANGE


func attack_target(i: int) -> int:
	var r: Dictionary = racers[i]
	var nearest := attack_range(i)
	var target: = -1
	for j in range(racers.size()):
		var rival: Dictionary = racers[j]
		var gap: float = rival.distance - r.distance
		if (r.lane > SHORE or rival.lane > SHORE) and absf(r.lane - rival.lane) > 10.6:
			continue
		if gap > 0.0 and gap <= nearest and rival.finish == 0.0 and rival.guard == 0.0 \
				and rival.incoming.is_empty():
			nearest = gap
			target = j
	return target


func _attack(i: int) -> void:
	var target := attack_target(i)
	if target == -1:
		return
	var r: Dictionary = racers[i]
	r.attack_cd = 2.8 if r.character == 8 else ATTACK_COOLDOWN
	# El tiro fija el carril al disparar. Un solo aviso por corredor, también en red.
	racers[target].incoming = {"source": i, "lane": racers[target].lane, "remaining": ATTACK_DELAY}
	_event("attack", i, target)


func _resolve_attack(target: int, dt: float, block: bool) -> void:
	var r: Dictionary = racers[target]
	var shot: Dictionary = r.incoming
	var source: int = shot.source
	if r.finish > 0.0:
		r.incoming = {}
		return
	# El escudo propio de Brasa tiene prioridad sobre el bloqueo manual.
	# Solo se consume la pulsación si el aviso ya era visible al empezar el tick.
	if r.guard > 0.0 or (block and r.block_cd == 0.0 and r.stun == 0.0 and shot.remaining < ATTACK_DELAY):
		if r.guard == 0.0:
			r.block_cd = BLOCK_COOLDOWN
			if r.stage > 0 and Affinity.WATER in Affinity.types(ELEMENTS[r.character],r.character,r.stage):
				r.dash_cd = maxf(0, r.dash_cd - 1.0)
				if r.stage == 2 and r.character == 2:
					r.boost = maxf(1.0, r.boost)
				_event("tide", target, target)
			r.guard = DEFENSE_GUARD
		r.incoming = {}
		_event("block", source, target)
		return
	shot.remaining -= dt
	if shot.remaining > 1e-7:
		return
	r.incoming = {}
	if absf(r.lane - shot.lane) >= DODGE_WIDTH or travel_mode(r) == "dig":
		r.guard = DEFENSE_GUARD
		if r.stage > 0 and Affinity.WIND in Affinity.types(ELEMENTS[r.character],r.character,r.stage):
			r.boost = maxf(r.boost, 0.75)
			if r.stage == 2 and r.character in [1,9]:
				r.attack_cd = maxf(0, r.attack_cd - 1.25)
			_event("gust", target, target)
		_event("dodge", source, target)
		return
	var attacker: Dictionary = racers[source]
	var advantage: bool = Affinity.advantage(ELEMENTS, attacker, r)
	var stun := 0.65 if advantage else 0.4
	_hit(source, target, stun + (0.12 if attacker.character == 6 else 0.0))
	if attacker.stage > 0 and attacker.finish == 0.0 and Affinity.FIRE in Affinity.types(ELEMENTS[attacker.character],attacker.character,attacker.stage):
		attacker.dash_cd = maxf(0, attacker.dash_cd - 0.8)
		_event("ember", source, source)
	if attacker.character == 5 and attacker.finish == 0.0:
		attacker.boost = maxf(attacker.boost, 0.45)


func _hit(source: int, target: int, duration: float) -> void :
	var r: Dictionary = racers[target]
	r.incoming = {}
	r.stun = duration * (0.65 if r.character == 9 else 1.0)
	r.guard = 2.2
	r.speed *= 0.65
	r.boost = 0.0
	r.travel_left = 0.0
	r.piloting = false
	r.wire = {}
	_event("hit", source, target)


func _move(i: int, dt: float, cmd: Dictionary) -> void :
	var r: Dictionary = racers[i]
	var on_wire: bool = not r.wire.is_empty()
	var step := Vector2.ZERO
	if on_wire:
		# La altura y el carril también se simulan en el servidor y en las repeticiones.
		var t := wire_progress(r)
		var up := smoothstep(0.0, 0.23, t)
		var down := smoothstep(0.77, 1.0, t)
		r.lane = r.wire.lane * (1.0 - up + down)
		r.height = lerpf(r.wire.height, WIRE_HEIGHT, up) * (1.0 - down)
		r.vertical = 0.0
		r.steer = 0.0
		if free:
			r.heading = 0.0
		if r.travel_left <= 0.000001:
			r.wire = {}
			if r.stage == 2:
				if r.character == 5:
					r.guard = maxf(1.0, r.guard)
				else:
					r.boost = maxf(1.0, r.boost)
				_event("charge", i, i)
	else:
		var steer: = clampf(cmd.get("steer", 0.0), -1.0, 1.0)
		var mode := travel_mode(r)
		var surf: bool = mode == "water" and r.vertical == 0.0
		var lateral := agility(r)
		r.steer = move_toward(r.steer, steer, (15.0 if surf else 10.0) * dt)
		var axis := float(cmd.get("rise", false)) - float(cmd.get("dive", false))
		if mode in ["air", "dig"] and not r.piloting and axis != 0.0:
			r.piloting = true
			r.travel_left += PILOT_TIME[r.stage] - TRAVEL_DURATION[r.stage]
			r.dash_cd = maxf(r.dash_cd, r.travel_left + 1.5)
		if (r.piloting and mode in ["air", "dig"]) or r.depth > 0.0:
			var kind := "dig" if r.depth > 0.0 else mode
			lateral = maxf(lateral, Mobility.lateral(kind, r))
			Mobility.pilot(r, kind, axis, dt)
			if r.travel_left <= 0.000001:
				r.piloting = false
		else:
			r.vertical -= 23.0 * dt
			var prior_height: float = r.height
			r.height = maxf(0.0, prior_height + r.vertical * dt)
			# El vuelo sostiene al corredor sin recortar un salto más alto.
			if mode == "air" and r.vertical <= 0.0:
				var altitude := 1.45 if r.stage == 1 else 2.1
				if r.height <= altitude:
					r.height = minf(altitude, prior_height + 7.0 * dt)
					r.vertical = 0.0
			if r.height == 0.0:
				r.vertical = 0.0
		var offset: float = r.steer * lateral * dt
		if free:
			step = Navigation.advance(r, r.steer, lateral, dt)
			offset = step.y
		var wanted: float = r.lane + offset
		# Después de la altura: el salto cuenta desde el mismo tick en que despega.
		if r.depth > 0 and r.lane < 0 and branch_island(r.distance) > 0:
			_tunnel(r, offset, dt)
		else:
			_shift_lane(r, offset)
		if free and absf(wanted - r.lane) > 0.000001:
			Navigation.scrape(r, signf(wanted - r.lane), dt)
	var top: float = 22.0 + r.stage * 1.5
	if lagoon(r):
		top *= 1.10 if travel_mode(r) == "water" else 0.87
	var goal: = top * clampf(cmd.get("throttle", 0.0), 0.0, 1.0)
	if r.boost > 0.0:
		goal += 7.0
	if r.stun > 0.0:
		goal *= 0.55
	r.speed = move_toward(r.speed, goal, dt * (33.0 if r.boost > 0.0 else 17.0))
	if r.stage < 2 and r.speed > 2.0:
		r.energy = minf(100.0, r.energy + 2.7 * dt)
	var before: float = r.distance
	var travel: float = step.x if free and not on_wire else r.speed * dt
	r.distance = clampf(before + travel, 0.0, FINISH)
	if travel < 0.0 and r.lane > SHORE and right_edge(r.distance) <= SHORE + WALL_GAP:
		# Al volver atrás por el mar, el principio de la bahía es una pared.
		r.distance = before
		r.speed *= 0.5
	if r.lane > SHORE and r.height > 0.0:
		# El nivel del agua cambia al avanzar. En el aire se conserva la altura absoluta.
		r.height = maxf(0.0, r.height + sea_drop(r.distance) - sea_drop(before))
		if r.height == 0.0:
			r.vertical = 0.0
	if r.lane > EDGE:
		r.lane = minf(r.lane, right_edge(r.distance))
	elif r.lane < -EDGE:
		r.lane = maxf(r.lane, left_edge(r.distance)) if r.depth >= 1.1 else branch_lane(r.distance, r.lane, r.lane)
	if r.lane > SHORE and travel_mode(r) == "air":
		var lap := floorf(before / LENGTH) * LENGTH
		for gate in SKY_GATES:
			if before < lap + gate.x and r.distance >= lap + gate.x and Vector2(r.lane - gate.y, r.height - gate.z).length() < 2.45:
				r.boost = maxf(r.boost, 0.8)
				_event("charge", i, i)
	# Cruzar la meta de ida y vuelta no repone los objetos.
	if floori(before / LENGTH) < floori(r.distance / LENGTH) and (not free or r.distance > r.best):
		for item in items:
			item.taken &= ~ (1 << i)
	_cross_items(i, before)
	if r.distance >= FINISH:
		r.finish = elapsed + dt * (FINISH - before) / travel
		r.speed = 0.0
		_event("finish", i, i)
	if free and Navigation.track_progress(r, cmd.get("throttle", 0.0) > 0.3 and r.finish == 0.0, dt) == "rescue":
		for key in ["height", "vertical", "depth", "travel_left"]:
			r[key] = 0.0
		r.piloting = false
		r.wire = {}
		r.guard = maxf(r.guard, 1.5)
		_event("rescue", i, i)


func _cross_items(i: int, before: float) -> void :
	var r: Dictionary = racers[i]
	var lap_start: = floorf(before / LENGTH) * LENGTH
	for item in items:
		var mark: float = lap_start + item.s
		if mark <= before or mark > r.distance or item.taken & (1 << i):
			continue
		var width: = 1.6 if item.kind == "pad" else 1.25
		if item.kind == "orb" and travel_mode(r) == "water":
			width = 3.6
		if absf(item.lane - r.lane) > width:
			continue
		if item.kind == "rock":
			if travel_mode(r) in ["wire", "dig"]:
				continue
			if r.height < 0.8:
				_hit(i, i, 0.55)
			elif r.evolved:
				r.boost = maxf(r.boost, 1.0)
				_event("dash", i, i)
			continue
		if item.kind == "pad":
			if r.height > 0.25:
				continue
			r.boost = maxf(r.boost, 2.2 if r.character == 11 else 1.6)
		elif item.kind != "orb":
			continue
		elif r.stage < 2:
			r.energy = minf(100.0, r.energy + (22.0 if r.character == 10 else 15.0))
		if travel_mode(r) == "water" and Vector2(item.s, item.lane) in BAY_ORBS:
			r.boost = maxf(r.boost, SURF_GATE_BOOST)
		item.taken |= 1 << i
		_event("pickup", i, i)


# Agilidad lateral en m/s según la superficie y la modalidad. Con navegación libre
# decide cuánto se gira.
static func agility(r: Dictionary) -> float:
	var mode := travel_mode(r)
	var surf: bool = mode == "water" and r.vertical == 0.0
	if right_edge(r.distance) > EDGE:
		return 17.0 if surf or mode == "air" else 14.0
	if surf:
		return 12.0
	return 11.0 if r.character == 7 else 9.0


# Giro para ir hacia un carril con las reglas de esta carrera.
func aim(r: Dictionary, lane: float) -> float:
	if free:
		return Navigation.steer_to(r, lane, agility(r))
	return clampf((lane - r.lane) * 1.4, -1.0, 1.0)


func _ai(i: int, lead: float) -> Dictionary:
	return Ai.decide(self, i, lead)
