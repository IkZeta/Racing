extends "res://net/endpoint.gd"
# Cliente con predicción. Simula por delante del servidor lo justo para que sus órdenes
# lleguen a tiempo y, con cada estado recibido, vuelve a él y repite sus órdenes.
const MIN_MARGIN := 1
const MAX_MARGIN := 5
const TARGET_MARGIN := 3
const MAX_LEAD := 60
# Lo que puede retrasarse de verdad una orden. Un margen mayor no es creíble.
const MARGIN_LIMIT := 12000
const SMOOTH := 0.86
# Una corrección mayor se muestra de golpe: no es un error de predicción.
const MAX_OFFSET := 8.0

var race = Sim.new()
var slot := -1
# Callable(race, puesto) que devuelve la orden del jugador en cada tick.
var pilot: Callable
var connected := false
var failed := false
var result := []
var states := 0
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
var _heat := 0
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
			Protocol.EVENTS: events.append_array(Protocol.valid_events(Protocol.decode_data(message[1]).get("events")))
			Protocol.REFUSED: refused = str(Protocol.decode_data(message[1]).get("reason", ""))
	if slot < 0 or failed or hold or not result.is_empty():
		return
	for i in offsets.size():
		offsets[i] *= SMOOTH
	# _pending ajusta el ritmo: 1 normal, más para adelantarse y 0 o menos para esperar.
	for i in clampi(_pending, 0, MAX_LEAD):
		if race.tick - _server_tick < MAX_LEAD:
			_step()
	_pending = mini(_pending + 1, 1)


func _step() -> void:
	# Se predice con la orden tal como la leerá el servidor.
	var order := Species.encode_order(pilot.call(race, slot))
	_orders[race.tick] = order
	var first := race.tick as int
	while _orders.has(first - 1) and race.tick - first + 1 < Protocol.MAX_ORDERS:
		first -= 1
	_send(1, Protocol.encode_orders(_heat, first, range(first, race.tick + 1).map(func(at): return _orders[at])))
	_simulate()
	# Solo cuenta la primera predicción, que es la que habría visto el jugador.
	var me: Dictionary = race.racers[slot]
	_positions[race.tick] = me.pos


# Al recalcular tras un estado solo cuentan los jugadores: los demás siguen su rumbo.
# Simular a los doce cada vez costaría más de un fotograma.
func _simulate(again := false) -> void:
	var orders := _held.duplicate()
	orders[slot] = Species.decode_order(_orders[race.tick]) if _orders.has(race.tick) else {}
	if again:
		race.coast(orders, orders.keys())
	else:
		race.step(orders)


func choose(character: int, ready: bool) -> void:
	_send(1, Protocol.encode_choice(character, ready), true)


func _room(data: Dictionary) -> void:
	if data.get("version") != Protocol.VERSION:
		failed = true
		refused = "El otro equipo tiene otra versión del juego"
		return
	if not Protocol.valid_room(data):
		failed = true
		return
	room = data


func _start(data: Dictionary) -> void:
	if data.get("version") != Protocol.VERSION or not data.get("heat") is int \
			or not race.restore(data.get("state")) or not data.get("slot") is int or data.slot < 0 or data.slot >= race.racers.size():
		failed = true
		return
	slot = data.slot
	_heat = data.heat
	# Cada carrera empieza sin nada de la anterior.
	resumed = data.get("resumed") == true
	hold = countdown and not resumed
	result = []
	states = 0
	errors.clear()
	events.clear()
	_orders.clear()
	_positions.clear()
	_held = {}
	_server_tick = race.tick
	_settled = 0
	_pending = 1
	offsets = race.racers.map(func(_r): return Vector3.ZERO)
	starts += 1


func _state(data: Dictionary) -> void:
	if slot < 0 or not result.is_empty() or not data.has_all(["state", "held", "margin"]) \
			or data.get("heat") != _heat or not data.margin is int or absi(data.margin) > MARGIN_LIMIT or not Protocol.valid_held(data.held):
		return
	var state: Variant = Protocol.expand(data.state, race)
	if state == null or not state.get("tick") is int:
		return
	var predicted: int = race.tick
	var seen: Array = race.racers.map(func(r): return Vector3(r.pos.x, r.y, r.pos.y))
	# Los estados pueden llegar desordenados.
	if state.tick <= _server_tick or not race.restore(state):
		return
	_server_tick = race.tick
	_held = data.held
	states += 1
	var me: Dictionary = race.racers[slot]
	if _positions.has(race.tick):
		errors.append(_positions[race.tick].distance_to(me.pos))
	while race.tick < predicted:
		_simulate(true)
	if race.tick == predicted:
		for i in race.racers.size():
			var r: Dictionary = race.racers[i]
			var gap: Vector3 = offsets[i] + seen[i] - Vector3(r.pos.x, r.y, r.pos.y)
			offsets[i] = gap if gap.length() < MAX_OFFSET else Vector3.ZERO
	for at in _orders.keys():
		if at < _server_tick - Protocol.MAX_ORDERS:
			_orders.erase(at)
			_positions.erase(at)
	# Espera a que el servidor llegue al último ajuste antes de hacer otro.
	if _server_tick > _settled and (data.margin < MIN_MARGIN or data.margin > MAX_MARGIN):
		_pending = 1 + TARGET_MARGIN - int(data.margin)
		_settled = predicted + maxi(_pending, 0)


func _result(data: Dictionary) -> void:
	if not Protocol.valid_result(data.get("result")) or not race.restore(data.get("state")):
		failed = true
		return
	offsets = race.racers.map(func(_r): return Vector3.ZERO)
	result = data.result
