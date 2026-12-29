extends RefCounted
# Mensajes del prototipo. Las órdenes usan un formato fijo de 3 bytes por tick para que
# el servidor no tenga que interpretar datos arbitrarios de un cliente.
const VERSION := 4
const ACTIONS := ["jump", "dash", "attack", "evolve", "block", "rise", "dive"]
const MAX_ORDERS := 10
const MAX_STATE := 65536

enum { START = 1, STATE, RESULT, ORDERS, CHOICE, ROOM, EVENTS, REFUSED }


static func encode_order(order: Dictionary) -> PackedByteArray:
	var bytes := PackedByteArray([0, 0, 0])
	bytes.encode_s8(0, roundi(clampf(order.get("steer", 0.0), -1.0, 1.0) * 127.0))
	bytes[1] = roundi(clampf(order.get("throttle", 0.0), 0.0, 1.0) * 255.0)
	for i in ACTIONS.size():
		if order.get(ACTIONS[i], false):
			bytes[2] |= 1 << i
	return bytes


static func decode_order(bytes: PackedByteArray, at := 0) -> Dictionary:
	var order := {"steer": maxf(bytes.decode_s8(at) / 127.0, -1.0), "throttle": bytes[at + 1] / 255.0}
	for i in ACTIONS.size():
		order[ACTIONS[i]] = bool(bytes[at + 2] & (1 << i))
	return order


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
		if bytes[6 + i * 3 + 2] >= 1 << ACTIONS.size():
			return {}
		orders[first + i] = decode_order(bytes, 6 + i * 3)
	return orders


# Quita los nombres de los campos de cada corredor para que el estado quepa en un paquete.
# expand los repone con los de otra carrera. race.restore() valida después el resultado.
static func compact(state: Dictionary) -> Dictionary:
	var rows := []
	for i in state.racers[0].size():
		rows.append(state.racers.map(func(r): return r.values()[i]))
	state.racers = rows
	return state


static func expand(state: Dictionary, race) -> void:
	var keys: Array = race.racers[0].keys()
	var racers := []
	for i in race.racers.size():
		var racer := {}
		for k in mini(keys.size(), state.racers.size()):
			racer[keys[k]] = state.racers[k][i]
		racers.append(racer)
	state.racers = racers


# Mensajes del servidor, comprimidos porque las claves del estado se repiten.
static func encode_data(kind: int, data: Dictionary) -> PackedByteArray:
	var bytes := PackedByteArray([kind])
	bytes.append_array(var_to_bytes(data).compress(FileAccess.COMPRESSION_DEFLATE))
	return bytes


static func decode_data(bytes: PackedByteArray) -> Dictionary:
	var raw := bytes.slice(1).decompress_dynamic(MAX_STATE, FileAccess.COMPRESSION_DEFLATE)
	var data: Variant = bytes_to_var(raw) if not raw.is_empty() else null
	return data if data is Dictionary else {}
