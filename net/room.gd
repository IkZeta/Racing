extends "res://net/server.gd"
# Sala para dos en red local: elección de corredor, carrera, revancha y relevos.
const Lan = preload("res://net/lan.gd")
const SEATS := 2
# Centro de la primera fila, uno al lado del otro.
const GRID := [1, 2]
# Milisegundos sin noticias antes de dar por perdido a un jugador. Mover la ventana en
# Windows detiene el juego un momento, así que el margen no puede ser muy corto.
const TIMEOUT_MIN := 3000
const TIMEOUT_MAX := 8000
# Ticks que se espera la primera orden de cada jugador tras la cuenta atrás.
const START_LIMIT := 900
# Mensajes no válidos que se toleran a un jugador.
const MAX_REJECTED := 60

enum { LOBBY, RACING }

var state := LOBBY
var difficulty := 1
var members := {} # id -> seat, character, ready, rejected
var _waited := 0


func open_room(level: int, port := PORT, address := "*") -> Error:
	difficulty = level
	peer.set_bind_ip(address)
	peer.peer_connected.connect(_joined)
	peer.peer_disconnected.connect(_left)
	# Un hueco de más para poder decir que la sala está llena.
	return peer.create_server(port, SEATS + 1)


func _joined(id: int) -> void:
	_keep_all(id)
	var link: ENetPacketPeer = peer.get_peer(id)
	link.set_timeout(32, TIMEOUT_MIN, TIMEOUT_MAX)
	if not Lan.is_local(link.get_remote_address()):
		link.peer_disconnect_now()
		return
	var taken := members.values().map(func(m): return m.seat)
	var free := range(SEATS).filter(func(seat): return seat not in taken)
	if free.is_empty():
		_send(id, Protocol.encode_data(Protocol.REFUSED, {"reason": "La sala ya tiene dos jugadores"}), true)
		link.peer_disconnect_later()
		return
	members[id] = {"seat": free[0], "character": free[0] * 4, "ready": false, "rejected": 0}
	if state == RACING and authority.race.racers[GRID[free[0]]].finish == 0.0:
		# Entrar con la carrera en marcha devuelve el puesto que llevaba la IA.
		members[id].character = authority.race.racers[GRID[free[0]]].character
		_seat(id, true)
	_announce()


func _left(id: int) -> void:
	if not members.has(id):
		return
	members.erase(id)
	stats.erase(id)
	if authority:
		authority.leave(id)
	for other in members.values():
		other.ready = false
	_announce()


func _message(id: int, bytes: PackedByteArray) -> void:
	if not members.has(id):
		return
	var choice := Protocol.decode_choice(bytes)
	if not choice.is_empty():
		if state == LOBBY:
			members[id].merge(choice, true)
			# Cada corredor es único en la isla: no se puede estar listo con el del otro.
			for other in members:
				if other != id and members[other].character == choice.character:
					members[id].ready = false
			_announce()
		return
	var before := rejected
	# Entre carreras aún pueden llegar órdenes de la anterior.
	if state == RACING or bytes.is_empty() or bytes[0] != Protocol.ORDERS:
		_orders(id, bytes)
	if rejected > before:
		members[id].rejected += 1
		if members[id].rejected > MAX_REJECTED:
			peer.disconnect_peer(id)


func tick() -> void:
	if state == LOBBY:
		for message in _receive():
			_message(message[0], message[1])
		if members.size() == SEATS and members.values().all(func(m): return m.ready):
			_begin()
		return
	var at: int = authority.race.tick
	if not running:
		_waited += 1
		if _waited > START_LIMIT:
			for id in authority.peers.keys():
				if stats[id].newest < 0:
					peer.disconnect_peer(id)
					_left(id)
	# Si alguien se va antes de la salida, los demás no tienen que esperarlo.
	players = maxi(authority.peers.size(), 1)
	super()
	var race = authority.race
	if race.tick > at and not race.events.is_empty():
		var bytes := Protocol.encode_data(Protocol.EVENTS, {"events": race.events})
		for id in authority.peers:
			_send(id, bytes, true)
	if not result.is_empty() or authority.peers.is_empty():
		state = LOBBY
		for member in members.values():
			member.ready = false
		_announce()


func _begin() -> void:
	var race := Sim.new(0, difficulty, randi())
	var chosen := members.values().map(func(m): return m.character)
	# Los rivales son los demás personajes, sin repetir los elegidos.
	var others := range(12).filter(func(c): return c not in chosen)
	for i in race.racers.size():
		if i not in GRID:
			race.racers[i].character = others.pop_front()
	for member in members.values():
		race.racers[GRID[member.seat]].character = member.character
	authority = Authority.new(race)
	heat += 1
	stats = {}
	result = []
	running = false
	_waited = 0
	state = RACING
	for id in members:
		_seat(id, false)
	_announce()


func _seat(id: int, resumed: bool) -> void:
	var slot: int = GRID[members[id].seat]
	authority.join(id, slot)
	stats[id] = {"slot": slot, "newest": authority.race.tick - 1 if resumed else -1, "margin": Authority.MAX_AHEAD, "missed": 0}
	_send(id, Protocol.encode_data(Protocol.START, {"version": Protocol.VERSION, "heat": heat, "slot": slot,
		"state": authority.race.snapshot(), "resumed": resumed}), true)


func _announce() -> void:
	var seats := []
	seats.resize(SEATS)
	for member in members.values():
		seats[member.seat] = {"character": member.character, "ready": member.ready}
	for id in members:
		_send(id, Protocol.encode_data(Protocol.ROOM, {"version": Protocol.VERSION, "seat": members[id].seat,
			"seats": seats, "difficulty": difficulty, "racing": state == RACING}), true)


# Avisa a los demás antes de cerrar para que no tengan que esperar.
func close() -> void:
	for id in members:
		peer.get_peer(id).peer_disconnect_now()
	super()
