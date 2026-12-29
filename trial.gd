extends RefCounted
# Contrarreloj: un corredor sin rivales y el fantasma de su mejor carrera.
# Se guardan las órdenes de cada tick. Al cargarlas se simulan enteras y solo valen si
# repiten el tiempo guardado, así que un archivo dañado o de otras reglas se descarta.
const Race = preload("res://race.gd")
const VERSION := 2
const MAX_TICKS := 36000
const BYTES := 3

# Las pruebas usan otra carpeta para no tocar los récords del jugador.
var folder := "user://contrarreloj-pre7"
var ghost = null
var record := {}
var laps := []
var new_record := false
var previous := 0.0
var _cache := {}
var _orders := PackedByteArray()
var _character := 0


static func solo_race(character: int) -> RefCounted:
	var race = Race.new(character)
	# Un corredor que ya ha terminado no se mueve ni puede ser objetivo.
	for i in range(1, race.racers.size()):
		race.racers[i].finish = Race.TICK
	return race


static func encode(order: Dictionary) -> PackedByteArray:
	var clean := Race.clean_order(order)
	var bytes := PackedByteArray([0, roundi(clean.throttle * 255.0), 0])
	bytes.encode_s8(0, roundi(clean.steer * 127.0))
	for i in Race.ACTIONS.size():
		if clean.get(Race.ACTIONS[i], false):
			bytes[2] |= 1 << i
	return bytes


static func decode(bytes: PackedByteArray, tick: int) -> Dictionary:
	var at := tick * BYTES
	if at + BYTES > bytes.size():
		return {}
	var order := {"steer": maxf(bytes.decode_s8(at) / 127.0, -1.0), "throttle": bytes[at + 1] / 255.0}
	for i in Race.ACTIONS.size():
		order[Race.ACTIONS[i]] = bool(bytes[at + 2] & (1 << i))
	return order


func path(character: int) -> String:
	return folder.path_join("%d.bin" % character)


# Mejor carrera de un personaje: time, laps, orders y distances. Vacío si no hay.
func best(character: int) -> Dictionary:
	if not _cache.has(character):
		_cache[character] = _load(character)
	return _cache[character]


func start(character: int) -> RefCounted:
	_character = character
	_orders.clear()
	laps.clear()
	new_record = false
	record = best(character)
	previous = record.get("time", 0.0)
	ghost = solo_race(character) if not record.is_empty() else null
	return solo_race(character)


func stop() -> void:
	ghost = null
	record = {}


# Avanza un tick con la orden tal como quedará grabada.
func advance(race, order: Dictionary) -> void:
	var bytes := encode(order)
	var tick: int = race.tick
	_orders.append_array(bytes)
	race.advance_tick({0: decode(bytes, 0)})
	if ghost:
		ghost.advance_tick({0: decode(record.orders, tick)})
	var me: Dictionary = race.racers[0]
	if floori(me.distance / Race.LENGTH) > laps.size():
		laps.append(me.finish if me.finish > 0.0 else race.elapsed)
	if me.finish > 0.0:
		_finish(me.finish)


# Segundos respecto al fantasma en el mismo punto de la pista. Negativo si se va por delante.
func gap(race) -> float:
	if record.is_empty():
		return 0.0
	var distances: PackedFloat32Array = record.distances
	var at := distances.bsearch(race.racers[0].distance)
	return race.elapsed - (at + 1) * Race.TICK


func _finish(time: float) -> void:
	new_record = previous == 0.0 or time < previous
	if not new_record or _orders.size() > MAX_TICKS * BYTES:
		return
	var data := {"version": VERSION, "character": _character, "time": time, "orders": _orders.duplicate()}
	var checked := _simulate(data)
	if checked.is_empty():
		push_warning("La contrarreloj no se puede repetir y no se guarda")
		return
	_cache[_character] = checked
	_save(data)


# Escribe aparte y renombra para no perder el récord anterior si algo falla.
func _save(data: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	var target := path(data.character)
	var file := FileAccess.open(target + ".tmp", FileAccess.WRITE)
	if file == null:
		push_warning("No se puede guardar el récord en %s" % folder)
		return
	file.store_buffer(var_to_bytes(data))
	file.close()
	if DirAccess.rename_absolute(target + ".tmp", target) != OK:
		push_warning("No se puede sustituir el récord en %s" % target)


func _load(character: int) -> Dictionary:
	var bytes := FileAccess.get_file_as_bytes(path(character)) if FileAccess.file_exists(path(character)) else PackedByteArray()
	# Un diccionario serializado empieza por su tipo. Así no se intenta leer cualquier cosa.
	if bytes.size() < 8 or bytes.size() > MAX_TICKS * BYTES + 512 or bytes.decode_u32(0) != TYPE_DICTIONARY:
		return {}
	var data: Variant = bytes_to_var(bytes)
	if not data is Dictionary or data.get("version") != VERSION or data.get("character") != character \
			or not data.get("time") is float or not data.get("orders") is PackedByteArray:
		return {}
	return _simulate(data)


func _simulate(data: Dictionary) -> Dictionary:
	var race = solo_race(data.character)
	var me: Dictionary = race.racers[0]
	var distances := PackedFloat32Array()
	var splits := []
	for tick in int(data.orders.size() / float(BYTES)):
		race.advance_tick({0: decode(data.orders, tick)})
		distances.append(me.distance)
		if floori(me.distance / Race.LENGTH) > splits.size():
			splits.append(me.finish if me.finish > 0.0 else race.elapsed)
	if me.finish == 0.0 or me.finish != data.time:
		return {}
	return {"time": me.finish, "laps": splits, "orders": data.orders, "distances": distances}
