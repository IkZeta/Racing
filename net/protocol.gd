extends RefCounted
# Mensajes de la sala LAN. Las órdenes usan un formato fijo de 3 bytes por tick para que
# el servidor no tenga que interpretar datos arbitrarios de un cliente.
const Species = preload("res://species.gd")
# 6: carreras de la isla. No se mezcla con las versiones del circuito.
const VERSION := 6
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


# orders: órdenes ya codificadas de ticks consecutivos a partir de first.
static func encode_orders(first: int, orders: Array) -> PackedByteArray:
	var bytes := PackedByteArray([ORDERS, 0, 0, 0, 0, orders.size()])
	bytes.encode_u32(1, first)
	for order in orders:
		bytes.append_array(order)
	return bytes


# Diccionario tick -> orden. Vacío si el mensaje no es válido.
static func decode_orders(bytes: PackedByteArray) -> Dictionary:
	var orders := {}
	if bytes.size() < 9 or bytes[0] != ORDERS or bytes[5] > MAX_ORDERS or bytes.size() != 6 + bytes[5] * 3:
		return orders
	var first := bytes.decode_u32(1)
	for i in bytes[5]:
		if bytes[6 + i * 3 + 2] >= 1 << Species.ACTIONS.size():
			return {}
		orders[first + i] = Species.decode_order(bytes, 6 + i * 3)
	return orders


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
