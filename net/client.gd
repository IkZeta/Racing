extends "res://net/endpoint.gd"
# Cliente con predicción. Simula por delante del servidor lo justo para que sus órdenes
# lleguen a tiempo y, con cada estado recibido, vuelve a él y repite sus órdenes.
const MIN_MARGIN := 1
const MAX_MARGIN := 5
const TARGET_MARGIN := 3
const MAX_LEAD := 60
const SMOOTH := 0.86
# Una corrección mayor se muestra de golpe: no es un error de predicción.
const MAX_OFFSET := 8.0

var race = Race.new()
var slot := -1
# Callable(race, puesto) que devuelve la orden del jugador en cada tick.
var pilot: Callable
var connected := false
var failed := false
var result := []
var states := 0
var laps := 0
# Metros entre la posición propia predicha y la del servidor, por cada estado.
var errors := []
# Avisos del servidor pendientes de mostrar: kind, source y target.
var events := []
# Sala: puesto propio y jugadores. refused: motivo por el que no se pudo entrar.
var room := {}
var refused := ""
# Mientras dura la cuenta atrás no se envían órdenes.
var hold := false
# La vista lo activa para retener cada salida hasta terminar su cuenta atrás.
var countdown := false
# Sube con cada carrera recibida, para que la vista sepa que hay otra.
var starts := 0
var resumed := false
# Diferencia entre lo que se veía y lo corregido, por puesto. Se reduce en cada tick.
var offsets := []
var _orders := {}
var _positions := {}
var _held := {}
var _server_tick := 0
var _settled := 0
var _pending := 1


func open(port := PORT, address := HOST) -> Error:
	peer.peer_connected.connect(_joined)
	peer.peer_disconnected.connect(_left)
	return peer.create_client(address, port)


func _joined(id: int) -> void:
	_keep_all(id)
	connected = true


func _left(_id: int) -> void:
	connected = false


func tick() -> void:
	for message in _receive():
		if message[1].is_empty():
			continue
		match message[1][0]:
			Protocol.START: _start(Protocol.decode_data(message[1]))
			Protocol.STATE: _state(Protocol.decode_data(message[1]))
			Protocol.RESULT: _result(Protocol.decode_data(message[1]))
			Protocol.ROOM: _room(Protocol.decode_data(message[1]))
			Protocol.EVENTS: events.append_array(Protocol.decode_data(message[1]).get("events", []))
			Protocol.REFUSED: refused = str(Protocol.decode_data(message[1]).get("reason", ""))
	if slot < 0 or failed or hold or not result.is_empty():
		return
	for offset in offsets:
		offset[0] *= SMOOTH
		offset[1] *= SMOOTH
	# _pending ajusta el ritmo: 1 normal, más para adelantarse y 0 o menos para esperar.
	for i in _pending:
		if race.tick - _server_tick < MAX_LEAD:
			_step()
	_pending = mini(_pending + 1, 1)


func _step() -> void:
	# Se predice con la orden tal como la leerá el servidor.
	var order := Protocol.encode_order(pilot.call(race, slot))
	_orders[race.tick] = order
	var first := race.tick as int
	while _orders.has(first - 1) and race.tick - first + 1 < Protocol.MAX_ORDERS:
		first -= 1
	_send(1, Protocol.encode_orders(first, range(first, race.tick + 1).map(func(at): return _orders[at])))
	_simulate()
	# Solo cuenta la primera predicción, que es la que habría visto el jugador.
	var me: Dictionary = race.racers[slot]
	_positions[race.tick] = Vector2(me.distance, me.lane)


func _simulate() -> void:
	var orders := _held.duplicate()
	orders[slot] = Protocol.decode_order(_orders[race.tick]) if _orders.has(race.tick) else {}
	race.advance_tick(orders)


func choose(character: int, ready: bool) -> void:
	_send(1, Protocol.encode_choice(character, ready), true)


func _room(data: Dictionary) -> void:
	if data.get("version") != Protocol.VERSION:
		failed = true
		refused = "El otro equipo tiene otra versión del juego"
		return
	room = data


func _start(data: Dictionary) -> void:
	if data.get("version") != Protocol.VERSION or not race.restore(data.get("state")) \
			or not data.get("slot") is int or data.slot < 0 or data.slot >= race.racers.size():
		failed = true
		return
	slot = data.slot
	# Cada carrera empieza sin nada de la anterior.
	resumed = data.get("resumed", false)
	hold = countdown and not resumed
	result = []
	states = 0
	laps = 0
	errors.clear()
	events.clear()
	_orders.clear()
	_positions.clear()
	_held = {}
	_server_tick = race.tick
	_settled = 0
	_pending = 1
	offsets = race.racers.map(func(_r): return [0.0, 0.0])
	starts += 1


func _state(data: Dictionary) -> void:
	if slot < 0 or not result.is_empty() or not data.has_all(["state", "held", "margin"]):
		return
	Protocol.expand(data.state, race)
	var predicted: int = race.tick
	var seen: Array = race.racers.map(func(r): return [r.distance, r.lane])
	# Los estados pueden llegar desordenados.
	if data.state.tick <= _server_tick or not race.restore(data.state):
		return
	_server_tick = race.tick
	_held = data.held
	states += 1
	var me: Dictionary = race.racers[slot]
	laps = maxi(laps, floori(me.distance / Race.LENGTH))
	if _positions.has(race.tick):
		errors.append(_positions[race.tick].distance_to(Vector2(me.distance, me.lane)))
	while race.tick < predicted:
		_simulate()
	if race.tick == predicted:
		for i in race.racers.size():
			var r: Dictionary = race.racers[i]
			var gap := Vector2(offsets[i][0] + seen[i][0] - r.distance, offsets[i][1] + seen[i][1] - r.lane)
			offsets[i] = [gap.x, gap.y] if gap.length() < MAX_OFFSET else [0.0, 0.0]
	for at in _orders.keys():
		if at < _server_tick - Protocol.MAX_ORDERS:
			_orders.erase(at)
			_positions.erase(at)
	# Espera a que el servidor llegue al último ajuste antes de hacer otro.
	if _server_tick > _settled and (data.margin < MIN_MARGIN or data.margin > MAX_MARGIN):
		_pending = 1 + TARGET_MARGIN - int(data.margin)
		_settled = predicted + maxi(_pending, 0)


func _result(data: Dictionary) -> void:
	if not race.restore(data.get("state")):
		failed = true
		return
	laps = floori(race.racers[slot].distance / Race.LENGTH)
	offsets = race.racers.map(func(_r): return [0.0, 0.0])
	result = data.result
