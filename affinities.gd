extends RefCounted

enum { WIND, FIRE, WATER, ELECTRIC }
const NAMES := ["VIENTO", "FUEGO", "AGUA", "RAYO"]
const SECOND := {1: WIND, 2: WIND, 5: WATER, 9: FIRE, 11: FIRE}

static func types(base: int, id: int, stage: int) -> Array:
	var result := [ELECTRIC if id in [5, 11] and stage > 0 else base]
	if stage == 2 and SECOND.has(id):
		result.append(SECOND[id])
	return result

static func label(base: int, id: int, stage: int) -> String:
	var names := PackedStringArray()
	for element in types(base, id, stage):
		names.append(NAMES[element])
	return "/".join(names)

# Una sola bonificación aunque coincidan varias debilidades.
static func advantage(elements: Array, source: Dictionary, target: Dictionary) -> bool:
	var defense := types(elements[target.character], target.character, target.stage)
	for attack in types(elements[source.character], source.character, source.stage):
		if attack == ELECTRIC and WATER in defense:
			return true
		if attack == WIND and ELECTRIC in defense:
			return true
		if attack != ELECTRIC and (attack + 2) % 3 in defense:
			return true
	return false
