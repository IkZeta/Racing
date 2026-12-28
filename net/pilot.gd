extends RefCounted
# Jugador automático para las pruebas: trazada de la IA y bloqueo al ver un aviso.
static func drive(race, slot: int) -> Dictionary:
	var me: Dictionary = race.racers[slot]
	var lead := 0.0
	for racer in race.racers:
		lead = maxf(lead, racer.distance)
	var order: Dictionary = race._ai(slot, lead)
	order.block = not me.incoming.is_empty() and me.block_cd == 0.0
	return order
