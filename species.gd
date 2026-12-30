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
