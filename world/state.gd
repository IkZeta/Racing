extends RefCounted
# Instantáneas de una carrera de la isla para repeticiones, contrarreloj y red.
# Los objetos recogidos y las rutas usadas van en bits y el tramo de cada rival, como
# índice, para que ocupen poco y se puedan validar al leerlos.
const Map = preload("res://world/map.gd")
const Species = preload("res://species.gd")
const VERSION := 4
const Cup = preload("res://world/cup.gd")
const MODES := ["", "air", "dig", "wire"]
const TIMERS := ["boost", "stun", "guard", "dash_cd", "attack_cd", "block_cd", "trick_cd", "draft", "slide", "finish", "speed"]


static func pack(sim) -> Dictionary:
	return {"version": VERSION, "tick": sim.tick, "elapsed": sim.elapsed, "difficulty": sim.difficulty,
		"seed": sim.rng_seed, "racers": sim.racers.map(func(r): return _pack_racer(r, sim.items.size()))}


# Devuelve false y no cambia nada si los datos no son válidos.
static func unpack(sim, data: Variant) -> bool:
	var model := pack(sim)
	if not same_shape(data, model) or data.version != VERSION or data.tick < 0 or data.elapsed < 0.0 \
			or data.difficulty < 0 or data.difficulty > 2 or data.racers.size() != sim.racers.size():
		return false
	for r in data.racers:
		if not _valid(r, model.racers[0], sim):
			return false
	# Cada corredor tiene un solo modelo: no puede haber dos iguales.
	var cast := {}
	for r in data.racers:
		cast[r.character] = true
	if cast.size() != data.racers.size():
		return false
	sim.tick = data.tick
	sim.elapsed = data.elapsed
	sim.difficulty = data.difficulty
	sim.rng_seed = data.seed
	sim.racers = data.racers.map(_unpack_racer)
	sim.events.clear()
	return true


static func _pack_racer(r: Dictionary, count: int) -> Dictionary:
	var out := {}
	for key in r:
		out[String(key)] = r[key].duplicate(true) if r[key] is Dictionary else r[key]
	var bits := PackedByteArray()
	bits.resize(ceili(count / 8.0))
	for n in r.taken:
		bits[n >> 3] |= 1 << (n & 7)
	out.taken = bits
	var used := 0
	for key in r.used:
		used |= 1 << Map.ROUTES.keys().find(key)
	out.used = used
	out.brain.line = _leg(r.brain.line)
	return out


static func _unpack_racer(raw: Dictionary) -> Dictionary:
	var r: Dictionary = raw.duplicate(true)
	var taken := {}
	for n in raw.taken.size() * 8:
		if raw.taken[n >> 3] & (1 << (n & 7)):
			taken[n] = true
	r.taken = taken
	var used := {}
	for i in Map.ROUTES.size():
		if raw.used & (1 << i):
			used[Map.ROUTES.keys()[i]] = true
	r.used = used
	r.brain.line = _line(raw.brain.line)
	return r


# Un tramo de LEGS, o -1 - n si es la carretera desde su punto n.
static func _leg(line: Array) -> int:
	for n in Map.LEGS.size():
		if Map.LEGS[n][1] == line:
			return n
	return -1 - (Map.HIGHWAY.size() - line.size())


static func _line(code: int) -> Array:
	return Map.LEGS[code][1] if code >= 0 else Map.HIGHWAY.slice(-1 - code)


static func _valid(r: Variant, model: Dictionary, sim) -> bool:
	if not same_shape(r, model) or not same_shape(r.brain, model.brain):
		return false
	if r.chain < 0 or r.chain > 3 or r.chain_left < 0.0 or r.chain_left > sim.CHAIN_TIME:
		return false
	for key in TIMERS:
		if r[key] < 0.0:
			return false
	if r.gate < 0 or r.gate >= Cup.legs.size() or r.lap < 0 or r.lap >= Cup.LAPS or r.merit < 0.0 or r.style_xp < 0.0 or r.style_xp > 6.0:
		return false
	if r.character < 0 or r.character > 11 or r.stage < 0 or r.stage > 2 or r.mode not in MODES \
			or absf(r.steer) > 1.0 or r.energy < 0.0 or r.energy > 100.0 or r.breath < 0.0 or r.breath > 1.0 \
			or not Map.BOUNDS.grow(1.0).has_point(r.pos) or not Map.BOUNDS.grow(1.0).has_point(r.safe) \
			or absf(r.y) > 200.0 or r.speed > 100.0 or r.hop < 0 or r.taken.size() != model.taken.size() \
			or r.used < 0 or r.used >= 1 << Map.ROUTES.size():
		return false
	if (r.mode == "wire") != (r.wire >= 0) or r.wire >= Map.wires().size() or r.perch < -1 or r.perch > 64:
		return false
	var brain: Dictionary = r.brain
	if brain.level < 0 or brain.level > 2 or brain.line >= Map.LEGS.size() or -1 - brain.line >= Map.HIGHWAY.size() \
			or brain.next < 0 or brain.next >= sim.Pilot.itinerary(r).size() or not Map.ROUTES.has(brain.route):
		return false
	var shot: Dictionary = r.incoming
	if not shot.is_empty() and not (shot.get("source") is int and shot.source >= 0 and shot.source < sim.racers.size() \
			and shot.get("style") is int and shot.style >= 0 and shot.style < 3 \
			and shot.get("element") is int and shot.element >= 0 and shot.element < 4 and shot.get("remaining") is float and shot.get("y") is float and shot.get("at") is Vector2 \
			and is_finite(shot.remaining) and is_finite(shot.y) and shot.at.is_finite()):
		return false
	if not r.blow.is_empty() and not r.blow.has_all(["element", "age", "ticks"]):
		return false
	# Los demás datos anidados solo llevan números.
	for key in r:
		if r[key] is Dictionary and key not in ["brain", "incoming"]:
			for value in r[key].values():
				if not (value is int or value is float and is_finite(value)):
					return false
	return true


# Mismas claves y tipos que el modelo, con decimales finitos.
static func same_shape(data: Variant, model: Dictionary) -> bool:
	if not data is Dictionary or data.size() != model.size():
		return false
	for key in model:
		if not data.has(key) or typeof(data[key]) != typeof(model[key]):
			return false
		if (data[key] is float and not is_finite(data[key])) or (data[key] is Vector2 and not data[key].is_finite()):
			return false
	return true
