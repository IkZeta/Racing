extends RefCounted
# Graba y repite carreras a partir de la parrilla, el nivel, la semilla y las órdenes
# externas de cada paso. La IA no se graba: se recalcula con el estado y la semilla.
const Race = preload("res://race.gd")
const TICK := 1.0 / 60.0
const MAX_TICKS := 12000
const SNAPSHOT_EVERY := 300


# pilots: puesto -> Callable(race, puesto) que devuelve la orden de ese paso.
static func record(grid: Array, level: int, race_seed: int, pilots: Dictionary) -> Dictionary:
	var recording := {"grid": grid.duplicate(), "level": level, "seed": race_seed,
		"orders": [], "order_hashes": [], "state_hashes": [], "snapshots": {}, "events": []}
	var race = start(recording)
	while recording.orders.size() < MAX_TICKS and not finished(race):
		var orders := {}
		for slot in pilots:
			if race.racers[slot].finish == 0.0:
				orders[slot] = pilots[slot].call(race, slot)
		var tick: int = recording.orders.size()
		recording.orders.append(orders)
		recording.order_hashes.append(digest(orders))
		advance(race, orders)
		for event in race.events:
			recording.events.append(event.merged({"tick": tick}))
		recording.state_hashes.append(digest(state(race)))
		if tick % SNAPSHOT_EVERY == 0:
			recording.snapshots[tick] = state(race)
	recording.ticks = recording.orders.size()
	recording.result = result(race)
	return recording


static func start(recording: Dictionary) -> RefCounted:
	var race = Race.new(0, recording.level, recording.seed)
	for i in race.racers.size():
		race.racers[i].character = recording.grid[i]
	return race


static func advance(race, orders: Dictionary) -> void:
	race.step(TICK, orders.get(0, {}), orders)


# order_tick: primer paso cuya orden no es la grabada, aunque no tenga efecto.
# state_tick: primer paso cuyo estado difiere. -1 si no hay diferencias.
# truncated: faltan pasos o huellas respecto a los grabados. Se repite lo que quede.
# snapshot: campos distintos en la primera instantánea que no coincide.
static func replay(recording: Dictionary, stop_on_change := false) -> Dictionary:
	var race = start(recording)
	var available: int = [recording.orders.size(), recording.order_hashes.size(),
		recording.state_hashes.size()].min()
	var report := {"truncated": available != recording.ticks, "order_tick": -1, "state_tick": -1, "snapshot": [], "snapshots": 0, "result": []}
	for tick in available:
		var orders: Dictionary = recording.orders[tick]
		if report.order_tick == -1 and digest(orders) != recording.order_hashes[tick]:
			report.order_tick = tick
		advance(race, orders)
		var current := state(race)
		if report.state_tick == -1 and digest(current) != recording.state_hashes[tick]:
			report.state_tick = tick
		if recording.snapshots.has(tick):
			report.snapshots += 1
			if report.snapshot.is_empty():
				report.snapshot = changes(recording.snapshots[tick], current)
		if stop_on_change and report.state_tick != -1:
			break
	report.result = result(race)
	return report


# Estado al terminar el paso indicado.
static func state_at(recording: Dictionary, tick: int) -> Dictionary:
	var race = start(recording)
	for i in tick + 1:
		advance(race, recording.orders[i])
	return state(race)


# Copia los corredores enteros: block_cd, incoming y cualquier campo futuro entran solos.
static func state(race) -> Dictionary:
	return {"elapsed": race.elapsed, "racers": race.racers.duplicate(true),
		"taken": race.items.map(func(item): return item.taken), "events": race.events.duplicate(true)}


static func result(race) -> Array:
	var rows := []
	for i in race.racers.size():
		rows.append({"slot": i, "character": race.racers[i].character,
			"rank": race.rank_of(i), "time": race.racers[i].finish})
	rows.sort_custom(func(a, b): return a.rank < b.rank)
	return rows


static func finished(race) -> bool:
	return race.racers.all(func(r): return r.finish > 0.0)


# Exacto: compara todos los bits de los decimales.
static func digest(value: Variant) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(var_to_bytes(value))
	return context.finish().hex_encode()


# Rutas de los campos distintos, por ejemplo "racers/0/block_cd".
static func changes(a: Variant, b: Variant, path := "") -> Array:
	var keys := []
	if a is Dictionary and b is Dictionary:
		keys = a.keys()
		for key in b:
			if not a.has(key):
				keys.append(key)
	elif a is Array and b is Array and a.size() == b.size():
		keys = range(a.size())
	else:
		return [] if digest(a) == digest(b) else [path]
	var found := []
	for key in keys:
		var child := str(key) if path.is_empty() else "%s/%s" % [path, key]
		if a is Dictionary and not (a.has(key) and b.has(key)):
			found.append(child)
		else:
			found.append_array(changes(a[key], b[key], child))
	return found
