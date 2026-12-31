extends "res://tests/harness.gd"
# Base de las pruebas de la sala LAN: dos ventanas del juego en un proceso, por 127.0.0.1.
const Lan = preload("res://net/lan.gd")
const Room = preload("res://net/room.gd")
const Client = preload("res://net/client.gd")
const Protocol = preload("res://net/protocol.gd")
const Pilot = preload("res://net/pilot.gd")
const Sim = preload("res://world/sim.gd")
const DT := 1.0 / 60.0
var port := 0
var a
var b


func open_game():
	var game = load("res://net/lobby.tscn").instantiate()
	game.port = port
	game.listen = "127.0.0.1"
	root.add_child(game)
	game.set_physics_process(false)
	game.effects.set_muted(true)
	game.focused = true
	return game


func tap(game, code: Key) -> void:
	hold(game, code, true)
	hold(game, code, false)


func hold(game, code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	game._unhandled_key_input(event)


func write(game, text: String) -> void:
	for letter in text:
		var event := InputEventKey.new()
		event.unicode = letter.unicode_at(0)
		event.pressed = true
		game._unhandled_key_input(event)


# Avanza las ventanas hasta que se cumpla la condición. Con carrera en marcha no espera.
func until(games: Array, done: Callable, milliseconds := 15000) -> bool:
	var end := Time.get_ticks_msec() + milliseconds
	while not done.call():
		if Time.get_ticks_msec() > end:
			return false
		for game in games:
			game._physics_process(DT)
		if not games.any(func(g): return g.phase == "racing"):
			OS.delay_msec(1)
	return true


# Sala abierta por a, con b dentro.
func meet() -> void:
	a.host()
	b.selected = 1
	b.join("127.0.0.1")
	check(until([a, b], func(): return a.screen == a.ROOM and b.screen == b.ROOM), "los dos en la sala")


# Lleva a todos cerca de la meta para no simular la carrera entera.
func near_finish() -> void:
	for racer in a.server.authority.race.racers:
		racer.gate = Sim.Cup.legs.size() - 1
		racer.brain.turns = racer.gate
		racer.pos = Sim.Map.along(Sim.Cup.legs[-1], Sim.Cup.lengths[-1] - 64.0 + 4.0 * (absi(racer.character) % 4))
		racer.y = Sim.Map.probe(racer.pos).y
		racer.heading = Sim.Map.bearing(racer.pos, Sim.Cup.legs[-1][-1])
		racer.mode = ""
		racer.wire = -1
		racer.airborne = false
		racer.vertical = 0.0
		racer.safe = racer.pos
		racer.brain.next = Sim.Cup.legs[-1].size() - 1


func ready_up() -> void:
	for game in [a, b]:
		if not game.client.room.seats[game.seat()].ready:
			tap(game, KEY_ENTER)
	check(until([a, b], func(): return a.phase == "count" and b.phase == "count"), "cuenta atrás en los dos")


func open_both() -> void:
	port = 32000 + randi() % 12000
	a = open_game()
	b = open_game()
	await process_frame


func close_both() -> void:
	a.queue_free()
	b.queue_free()
	await create_timer(0.25).timeout
