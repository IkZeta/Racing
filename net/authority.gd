extends RefCounted
# Autoridad de una carrera en red, sin transporte. Asigna pares a puestos, valida sus
# órdenes por tick y avanza la simulación. Quien reciba los mensajes debe tomar
# peer del remitente real de la conexión, nunca del contenido del mensaje.

const Species = preload("res://species.gd")

enum { ACCEPTED, UNKNOWN_PEER, BAD_ORDER, LATE, TOO_EARLY, DUPLICATE }

const MAX_AHEAD := 30
# Ticks que se mantienen los ejes de un par cuando falta su orden.
const HOLD_TICKS := 15

var race
var peers := {}


func _init(simulation) -> void:
	race = simulation


# El puesto deja de conducirlo la IA hasta que el par se marche.
func join(peer: int, slot: int) -> bool:
	if peers.has(peer) or slot < 0 or slot >= race.racers.size() \
			or peers.values().any(func(p): return p.slot == slot):
		return false
	peers[peer] = {"slot": slot, "queue": {}, "held": {}, "missed": 0}
	return true


# La IA toma el puesto desde donde esté: su plan anterior era el de la salida.
func leave(peer: int) -> void:
	if peers.has(peer):
		var r: Dictionary = race.racers[peers[peer].slot]
		race.Pilot._rejoin(r, r.brain)
	peers.erase(peer)


# tick: el valor de race.tick en el que debe aplicarse la orden.
# La primera orden recibida para un tick es la definitiva.
func submit(peer: int, tick: Variant, order: Variant) -> int:
	if not peers.has(peer):
		return UNKNOWN_PEER
	if not tick is int or not Species.valid_order(order):
		return BAD_ORDER
	if tick < race.tick:
		return LATE
	if tick > race.tick + MAX_AHEAD:
		return TOO_EARLY
	var queue: Dictionary = peers[peer].queue
	if queue.has(tick):
		return DUPLICATE
	queue[tick] = Species.clean_order(order)
	return ACCEPTED


# Sin orden a tiempo se mantienen giro y acelerador un momento, nunca las acciones.
func advance() -> void:
	var orders := {}
	for peer in peers.values():
		var order := {}
		if peer.queue.has(race.tick):
			order = peer.queue[race.tick]
			peer.queue.erase(race.tick)
			peer.held = {"steer": order.steer, "throttle": order.throttle}
			peer.missed = 0
		else:
			peer.missed += 1
			if peer.missed <= HOLD_TICKS:
				order = peer.held
		orders[peer.slot] = order
	race.step(orders)
