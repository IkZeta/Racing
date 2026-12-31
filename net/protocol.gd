extends RefCounted
# Mensajes de la sala LAN. Las órdenes usan un formato fijo de 3 bytes por tick para que
# el servidor no tenga que interpretar datos arbitrarios de un cliente.
const Species = preload("res://species.gd")
# 7: copa de la isla con seis puestos, vueltas, méritos e impactos sobre cables.
# 8: travesía de Pre13, nuevos controles, experiencia y golpes.
# 9: bifurcaciones, arcos y rachas de impulso.
const VERSION := 9
const MAX_ORDERS := 10
const MAX_STATE := 65536

enum { START = 1, STATE, RESULT, ORDERS, CHOICE, ROOM, EVENTS, REFUSED }


# Personaje y si está listo, en 3 bytes.
static func encode_choice(character: int, ready: bool) -> PackedByteArray:
	return PackedByteArray([CHOICE, character, int(ready)])


# Vacío si el mensaje no es válido.
static func decode_choice(bytes: PackedByteArray) -> Dictionary:
	if bytes.size() != 3 or bytes[0] != CHOICE or bytes[1] >= 12 or bytes[2] > 1:
		return {}
	return {"character": bytes[1], "ready": bytes[2] == 1}


# orders: órdenes ya codificadas de ticks consecutivos a partir de first. heat: número de
# la carrera en la sala, para no mezclar mensajes atrasados con la revancha.
static func encode_orders(heat: int, first: int, orders: Array) -> PackedByteArray:
	var bytes := PackedByteArray([ORDERS, 0, 0, 0, 0, orders.size(), heat & 255])
	bytes.encode_u32(1, first)
	for order in orders:
		bytes.append_array(order)
	return bytes


# Diccionario tick -> orden. Vacío si el mensaje no es válido.
static func decode_orders(bytes: PackedByteArray) -> Dictionary:
	var orders := {}
	if bytes.size() < 10 or bytes[0] != ORDERS or bytes[5] > MAX_ORDERS or bytes.size() != 7 + bytes[5] * 3:
		return orders
	var first := bytes.decode_u32(1)
	for i in bytes[5]:
		if bytes[7 + i * 3 + 2] >= 1 << Species.ACTIONS.size():
			return {}
		orders[first + i] = Species.decode_order(bytes, 7 + i * 3)
	return orders


# Sala válida: el puesto propio está ocupado y cada jugador tiene corredor y estado.
static func valid_room(data: Dictionary) -> bool:
	if not data.get("seats") is Array or data.seats.size() != 2 or not data.get("seat") is int \
			or data.seat < 0 or data.seat > 1 or data.seats[data.seat] == null \
			or not data.get("difficulty") is int or data.difficulty < 0 or data.difficulty > 2 or not data.get("racing") is bool:
		return false
	return data.seats.all(func(s): return s == null or _valid_seat(s))


static func _valid_seat(seat: Variant) -> bool:
	return seat is Dictionary and seat.get("ready") is bool and _in_dozen(seat.get("character"))


static func _slot(value: Variant) -> bool:
	return value is int and value >= 0 and value < 6


static func _in_dozen(value: Variant) -> bool:
	return value is int and value >= 0 and value < 12


# Los avisos que se pueden mostrar. Los demás se descartan.
static func valid_events(raw: Variant) -> Array:
	return raw.filter(_valid_event) if raw is Array else []


static func _valid_event(event: Variant) -> bool:
	return event is Dictionary and event.get("kind") is String and event.get("note") is String \
		and _slot(event.get("source")) and _slot(event.get("target"))


# Puestos y órdenes que mantiene cada jugador. Vacía hasta que llega la primera.
static func valid_held(raw: Variant) -> bool:
	return raw is Dictionary and raw.keys().all(func(slot): return _slot(slot) and (raw[slot] == {} or Species.valid_order(raw[slot])))


static func valid_result(raw: Variant) -> bool:
	return raw is Array and raw.size() == 6 and raw.all(_valid_row)


static func _valid_row(row: Variant) -> bool:
	return row is Dictionary and _slot(row.get("slot")) and _in_dozen(row.get("character")) \
		and row.get("rank") is int and row.get("time") is float


# Quita los nombres de los campos y guarda cada uno como una columna, con decimales de
# 32 bits, para que el estado quepa en un paquete. expand los repone con los de otra
# carrera y race.restore() valida después el resultado. El resultado final va entero.
static func compact(state: Dictionary) -> Dictionary:
	state.minds = _columns(state.racers.map(func(r): return r.brain))
	for r in state.racers:
		r.erase("brain")
	state.racers = _columns(state.racers)
	return state


static func _columns(rows: Array) -> Array:
	var columns := []
	for key in rows[0]:
		var column: Array = rows.map(func(r): return r[key])
		if column[0] is float:
			columns.append(PackedFloat32Array(column))
		elif column[0] is Vector2:
			columns.append(PackedVector2Array(column))
		else:
			columns.append(column)
	return columns


# Devuelve null si faltan columnas.
static func expand(state: Variant, race) -> Variant:
	if not state is Dictionary or not state.get("racers") is Array or not state.get("minds") is Array:
		return null
	var model: Dictionary = race.snapshot().racers[0]
	var minds: Variant = _rows(state.minds, model.brain.keys(), race.racers.size())
	model.erase("brain")
	var racers: Variant = _rows(state.racers, model.keys(), race.racers.size())
	if minds == null or racers == null:
		return null
	for i in racers.size():
		racers[i].brain = minds[i]
	var full: Dictionary = state.duplicate()
	full.erase("minds")
	full.racers = racers
	return full


static func _rows(columns: Array, keys: Array, count: int) -> Variant:
	if columns.size() != keys.size():
		return null
	var rows := range(count).map(func(_i): return {})
	for k in keys.size():
		var column: Variant = columns[k]
		if not (column is Array or column is PackedFloat32Array or column is PackedVector2Array) or column.size() != count:
			return null
		for i in count:
			rows[i][keys[k]] = column[i]
	return rows


# Mensajes del servidor, comprimidos porque las claves del estado se repiten.
static func encode_data(kind: int, data: Dictionary) -> PackedByteArray:
	var bytes := PackedByteArray([kind])
	bytes.append_array(var_to_bytes(data).compress(FileAccess.COMPRESSION_DEFLATE))
	return bytes


static func decode_data(bytes: PackedByteArray) -> Dictionary:
	var raw := bytes.slice(1).decompress_dynamic(MAX_STATE, FileAccess.COMPRESSION_DEFLATE)
	var data: Variant = bytes_to_var(raw) if not raw.is_empty() else null
	return data if data is Dictionary else {}
