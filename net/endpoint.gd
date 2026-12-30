extends RefCounted
# Extremo ENet con una red simulada: retrasa y descarta lo que recibe. Se mide en ticks
# para que las pruebas puedan ir más deprisa que el reloj.
const Protocol = preload("res://net/protocol.gd")
const Sim = preload("res://world/sim.gd")
const Species = preload("res://species.gd")
# Por defecto no se aceptan ni crean conexiones fuera de este equipo.
const HOST := "127.0.0.1"
const PORT := 24542

var peer := ENetMultiplayerPeer.new()
var latency := 0
var jitter := 0
var loss := 0.0
var clock := 0
var dropped := 0
var bytes_sent := 0
# Mayor mensaje no fiable. Por encima de 1392 bytes ENet lo parte y se pierde más.
var largest_state := 0
var _rng := RandomNumberGenerator.new()
var _inbox := []
var _last_reliable := 0


# latency y jitter en ticks por trayecto. loss entre 0 y 1, solo en mensajes no fiables.
func simulate(trip: int, variation: int, lost: float, noise_seed: int) -> void:
	latency = trip
	jitter = variation
	loss = lost
	_rng.seed = noise_seed


# Pares [remitente, bytes] que llegan en este tick. El remitente lo da ENet.
func _receive() -> Array:
	clock += 1
	if peer.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED:
		peer.poll()
	while peer.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED \
			and peer.get_available_packet_count() > 0:
		var sender := peer.get_packet_peer()
		var reliable := peer.get_packet_mode() == MultiplayerPeer.TRANSFER_MODE_RELIABLE
		var bytes := peer.get_packet()
		if not reliable and _rng.randf() < loss:
			dropped += 1
			continue
		var due := clock + maxi(latency + _rng.randi_range(-jitter, jitter), 0)
		if reliable:
			due = maxi(due, _last_reliable)
			_last_reliable = due
		_inbox.append([due, sender, bytes])
	var arrived := []
	var waiting := []
	for message in _inbox:
		if message[0] <= clock:
			arrived.append([message[1], message[2]])
		else:
			waiting.append(message)
	_inbox = waiting
	return arrived


func _send(to: int, bytes: PackedByteArray, reliable := false) -> void:
	if peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	peer.set_target_peer(to)
	peer.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE if reliable \
		else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE
	peer.put_packet(bytes)
	bytes_sent += bytes.size()
	if not reliable:
		largest_state = maxi(largest_state, bytes.size())


# ENet descarta por su cuenta mensajes no fiables si la respuesta tarda más de lo
# habitual, aunque la red vaya bien. Aquí se envía muy poco y cada uno hace falta.
func _keep_all(id: int) -> void:
	peer.get_peer(id).throttle_configure(5000, 32, 0)


func close() -> void:
	peer.close()


static func classification(race) -> Array:
	var rows := []
	for i in race.racers.size():
		rows.append({"slot": i, "character": race.racers[i].character,
			"rank": race.rank_of(i), "time": race.racers[i].finish})
	rows.sort_custom(func(a, b): return a.rank < b.rank)
	return rows


static func finished(race) -> bool:
	return race.racers.all(func(r): return r.finish > 0.0)
