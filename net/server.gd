extends "res://net/endpoint.gd"
# Servidor autoritativo. Es el único que decide el estado y la clasificación.
const Authority = preload("res://net/authority.gd")
const STATE_EVERY := 6
const MAX_TICKS := 108000

var authority
var players := 2
var slots := []
var running := false
var result := []
# Por cliente: puesto, último tick recibido, margen mínimo y ticks sin orden a tiempo.
var stats := {}
var rejected := 0
# Número de la carrera. Sube con cada revancha.
var heat := 0


# free_slots: puestos de los clientes, por orden de conexión. El resto los lleva la IA.
func open(race, free_slots: Array, port := PORT, address := HOST) -> Error:
	authority = Authority.new(race)
	slots = free_slots.duplicate()
	players = slots.size()
	peer.set_bind_ip(address)
	peer.peer_connected.connect(_joined)
	peer.peer_disconnected.connect(_left)
	return peer.create_server(port, players)


func _joined(id: int) -> void:
	_keep_all(id)
	if running or slots.is_empty():
		peer.disconnect_peer(id)
		return
	var slot: int = slots.pop_front()
	authority.join(id, slot)
	stats[id] = {"slot": slot, "newest": -1, "margin": Authority.MAX_AHEAD, "missed": 0}
	_send(id, Protocol.encode_data(Protocol.START, {"version": Protocol.VERSION, "heat": heat, "slot": slot,
		"state": authority.race.snapshot()}), true)


# La IA releva a quien se desconecta. Antes de la salida, su puesto vuelve a quedar libre.
func _left(id: int) -> void:
	if not authority.peers.has(id):
		return
	if not running:
		slots.push_front(authority.peers[id].slot)
		stats.erase(id)
	authority.leave(id)


func tick() -> void:
	for message in _receive():
		_message(message[0], message[1])
	if not result.is_empty():
		return
	if not running:
		# La salida espera a que haya llegado la primera orden de todos.
		running = authority.peers.size() == players \
			and authority.peers.keys().all(func(id): return stats[id].newest >= 0)
		if not running:
			return
	var race = authority.race
	for id in authority.peers:
		stats[id].margin = mini(stats[id].margin, stats[id].newest - race.tick)
		if not authority.peers[id].queue.has(race.tick):
			stats[id].missed += 1
	authority.advance()
	if finished(race) or race.tick >= MAX_TICKS:
		result = classification(race)
		for id in authority.peers:
			_send(id, Protocol.encode_data(Protocol.RESULT, {"result": result, "state": race.snapshot()}), true)
	elif race.tick % STATE_EVERY == 0:
		_publish()


func _message(id: int, bytes: PackedByteArray) -> void:
	_orders(id, bytes)


func _orders(id: int, bytes: PackedByteArray) -> void:
	var orders := Protocol.decode_orders(bytes)
	if orders.is_empty() or not authority.peers.has(id):
		rejected += 1
		return
	# Una orden atrasada de la carrera anterior no cuenta como mensaje roto.
	if bytes[6] != heat & 255:
		return
	for at in orders:
		# Los repetidos y atrasados son normales: cada mensaje repite los últimos ticks.
		if authority.submit(id, at, orders[at]) == Authority.ACCEPTED:
			stats[id].newest = maxi(stats[id].newest, at)


# held permite a cada cliente predecir a los demás jugadores hasta el siguiente estado.
func _publish() -> void:
	var held := {}
	for player in authority.peers.values():
		held[player.slot] = player.held
	var state := Protocol.compact(authority.race.snapshot())
	for id in authority.peers:
		_send(id, Protocol.encode_data(Protocol.STATE,
			{"heat": heat, "state": state, "held": held, "margin": stats[id].margin}))
		stats[id].margin = Authority.MAX_AHEAD
