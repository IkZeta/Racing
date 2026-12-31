extends RefCounted
# Datos fijos de las doce especies y validación de las órdenes de un corredor.

const Affinity = preload("res://affinities.gd")
const ELEMENTS := [0, 1, 2, 0, 1, 2, 0, 1, 2, 0, 1, 2]
const ACTIONS := ["jump", "dash", "attack", "evolve", "block", "rise", "dive"]
const TRAVEL_KINDS := [
	"air", "air", "water", "water", "dig", "dig",
	"water", "air", "dig", "air", "water", "dig"
]


static func travel_kind(character: int) -> String:
	return TRAVEL_KINDS[character]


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


# Una orden cabe en 3 bytes: giro, acelerador y acciones. La usan la contrarreloj y la red.
const ORDER_BYTES := 3


static func encode_order(raw: Variant) -> PackedByteArray:
	var order := clean_order(raw)
	var bytes := PackedByteArray([0, roundi(order.throttle * 255.0), 0])
	bytes.encode_s8(0, roundi(order.steer * 127.0))
	for i in ACTIONS.size():
		if order.get(ACTIONS[i], false):
			bytes[2] |= 1 << i
	return bytes


static func decode_order(bytes: PackedByteArray, at := 0) -> Dictionary:
	if at + ORDER_BYTES > bytes.size():
		return {}
	var order := {"steer": maxf(bytes.decode_s8(at) / 127.0, -1.0), "throttle": bytes[at + 1] / 255.0}
	for i in ACTIONS.size():
		order[ACTIONS[i]] = bool(bytes[at + 2] & (1 << i))
	return order


static func valid_order(raw: Variant) -> bool:
	if not raw is Dictionary:
		return false
	for key in raw:
		var value: Variant = raw[key]
		if key in ACTIONS:
			if not value is bool:
				return false
		elif key not in ["steer", "throttle"] or not (value is float or value is int) or not is_finite(value) \
				or value > 1.0 or value < (-1.0 if key == "steer" else 0.0):
			return false
	return raw.has("steer") and raw.has("throttle")
