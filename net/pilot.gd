extends RefCounted
# Jugador automático para las pruebas: sigue la carretera sin recordar nada, salta las
# rocas y bloquea al ver un aviso.
const Map = preload("res://world/map.gd")
const Rival = preload("res://world/pilot.gd")


static func drive(race, slot: int) -> Dictionary:
	var me: Dictionary = race.racers[slot]
	var road := PackedVector2Array(race.Cup.legs[me.gate])
	var aim := Map.along(road, minf(Map.nearest(road, me.pos).y + 11.0, Map.length_of(road)))
	var turn := wrapf(Map.bearing(me.pos, aim) - me.heading, -PI, PI)
	var order := {"steer": clampf(turn * 2.6, -1.0, 1.0), "throttle": 0.45 if absf(turn) > 1.1 else 1.0,
		"evolve": me.energy >= 100.0, "block": not me.incoming.is_empty() and me.block_cd == 0.0}
	if me.mode == "":
		Rival._leap(race, me, order, Map.direction(me.heading))
	return order
