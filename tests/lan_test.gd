extends "res://tests/harness.gd"
# Sala LAN completa en 127.0.0.1: dos ventanas del juego en un proceso, con sus teclas.
# Entrar, elegir, correr, terminar, repetir, irse, volver y perder la conexión.
const Lan = preload("res://net/lan.gd")
const Room = preload("res://net/room.gd")
const Client = preload("res://net/client.gd")
const Protocol = preload("res://net/protocol.gd")
const Pilot = preload("res://net/pilot.gd")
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


func check_addresses() -> void:
	for good in ["127.0.0.1", "192.168.1.20", "10.0.0.5", "172.16.0.1", "172.31.9.9", "169.254.3.3", "::ffff:192.168.0.9", "fe80::1", "fd00::2", "::1"]:
		check(Lan.is_local(good), "red local: " + good)
	for bad in ["8.8.8.8", "172.32.0.1", "172.15.0.1", "192.169.0.1", "11.0.0.1", "2001:4860::8888", "::ffff:8.8.8.8", "", "casa", "192.168.1", "192.168.1.300"]:
		check(not Lan.is_local(bad), "no es red local: " + bad)


func check_choice() -> void:
	check(Protocol.decode_choice(Protocol.encode_choice(11, true)) == {"character": 11, "ready": true}, "elección recuperada")
	for bad in [PackedByteArray(), PackedByteArray([5, 12, 0]), PackedByteArray([5, 1, 2]), PackedByteArray([5, 1]), PackedByteArray([4, 1, 1])]:
		check(Protocol.decode_choice(bad).is_empty(), "elección no válida")


# Crear y entrar con el teclado, errores incluidos, y llegar a la salida.
func check_lobby() -> void:
	tap(b, KEY_U)
	b.typed = ""
	write(b, "8.8.8.8x")
	check(b.typed == "8.8.8.8", "solo se escriben direcciones: " + b.typed)
	tap(b, KEY_ENTER)
	check(b.client == null and b.notice != "" and b.screen == b.ADDRESS, "no se conecta a una dirección pública")
	b.typed = ""
	write(b, "127.0.0.12")
	hold(b, KEY_BACKSPACE, true)
	check(b.typed == "127.0.0.1", "se puede corregir")

	a.selected = 5
	tap(a, KEY_E)
	tap(a, KEY_ENTER)
	check(until([a], func(): return a.screen == a.ROOM), "el anfitrión entra en su sala")
	check(a.is_host() and a.client.room.seats[1] == null and a.client.room.difficulty == 2, "un hueco libre y dificultad elegida")
	tap(a, KEY_ENTER)
	for i in 30:
		a._physics_process(DT)
	check(a.phase == "title", "no empieza con un solo jugador")
	tap(b, KEY_ENTER)
	check(until([a, b], func(): return b.screen == b.ROOM and a.client.room.seats[1] != null), "el segundo entra")
	check(not b.is_host() and b.client.room.seat == 1, "cada uno ocupa su sitio")
	tap(b, KEY_D)
	check(until([a, b], func(): return a.client.room.seats[1].character == b.selected), "se ve el corredor del otro")

	# Un tercero recibe una explicación y no altera la sala.
	var third = open_game()
	third.join("127.0.0.1")
	check(until([a, b, third], func(): return third.client == null), "el tercero no entra")
	check(third.notice.contains("dos jugadores"), "se explica el motivo: " + third.notice)
	check(a.server.members.size() == 2, "la sala sigue con dos")
	third.free()


func ready_up() -> void:
	for game in [a, b]:
		if not game.client.room.seats[game.seat()].ready:
			tap(game, KEY_ENTER)
	check(until([a, b], func(): return a.phase == "count" and b.phase == "count"), "cuenta atrás en los dos")


# Con 50 ms por trayecto, variación y un 5 % de pérdida para el invitado.
func check_race() -> void:
	b.client.simulate(3, 1, 0.05, 7)
	ready_up()
	var starts: Array = a.server.authority.race.racers.map(func(r): return r.distance)
	var chars: Array = a.server.authority.race.racers.map(func(r): return r.character)
	for id in 12:
		check(chars.count(id) == 1, "doce personajes distintos")
	for game in [a, b]:
		check(game.race.racers[0].character == game.selected, "cada jugador se ve con su corredor")
		check(game.actors[0]._kind == game.selected and game.actors.all(func(x): return game.actors.count(x) == 1), "un modelo por puesto")
	check(a.client.slot != b.client.slot, "puestos distintos")
	hold(a, KEY_W, true)
	check(until([a, b], func(): return a.server.running and a.server.authority.race.tick > 120), "salen los dos")
	var race = a.server.authority.race
	var moved := func(game): return race.racers[game.client.slot].distance - starts[game.client.slot]
	check(moved.call(a) > 15.0 and moved.call(b) < 1.0, "la tecla W solo mueve a su jugador: %.1f y %.1f m" % [moved.call(a), moved.call(b)])
	# Una pulsación, un salto, aunque los clientes ajusten su adelanto.
	var jumps := [0]
	hold(b, KEY_W, true)
	for n in 5:
		tap(b, KEY_SPACE)
		var before: bool = race.racers[b.client.slot].height > 0.0
		for i in 80:
			a._physics_process(DT)
			b._physics_process(DT)
			var now: bool = race.racers[b.client.slot].height > 0.0
			jumps[0] += int(now and not before)
			before = now
	check(jumps[0] == 5, "cinco pulsaciones, cinco saltos: %d" % jumps[0])
	var me: Dictionary = b.race.racers[0]
	var real: Dictionary = b.client.race.racers[b.client.slot]
	check(absf(me.distance - real.distance) < 0.5, "la vista sigue a la predicción")
	# Perder el foco no detiene la carrera ni deja teclas pulsadas.
	b.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	check(b.phase == "racing" and b.held.is_empty(), "sin pausa al perder el foco")
	b.focused = true
	tap(b, KEY_ESCAPE)
	check(b.leaving and b.phase == "racing", "Esc pregunta antes de salir")
	tap(b, KEY_C)
	check(not b.leaving, "se puede seguir corriendo")

	for game in [a, b]:
		game.client.pilot = Pilot.drive
	var step := [0.0]
	var shown: Dictionary = b.race.racers[0]
	var last := [shown.distance]
	check(until([a, b], func():
		step[0] = maxf(step[0], absf(shown.distance - last[0]))
		last[0] = shown.distance
		return a.phase == "results" and b.phase == "results", 40000), "los dos llegan a meta")
	check(step[0] < 1.5, "avance sin saltos visibles: %.2f m en un tick" % step[0])
	check(until([a, b], func(): return not a.client.result.is_empty() and not b.client.result.is_empty()), "clasificación final")
	check(a.client.result == b.client.result and a.client.result.all(func(r): return r.time > 0.0), "la misma en los dos equipos")
	var errors: Array = b.client.errors.duplicate()
	errors.sort()
	print("Predicción: mediana %.3f m, p95 %.3f m. Mayor avance por tick %.2f m. Estado mayor %d bytes." % [errors[errors.size() / 2],
		errors[int(errors.size() * 0.95)], step[0], a.server.largest_state])
	check(a.server.rejected == 0, "sin mensajes rechazados")


# Revancha, marcha a mitad de carrera, relevo y regreso al mismo puesto.
func check_departures() -> void:
	for game in [a, b]:
		tap(game, KEY_ENTER)
		check(game.phase == "title" and game.screen == game.ROOM, "de vuelta en la sala")
	check(until([a, b], func(): return not a.client.room.racing and not a.client.room.seats[0].ready), "la sala vuelve a pedir que estén listos")
	ready_up()
	for game in [a, b]:
		game.client.pilot = Pilot.drive
	check(until([a, b], func(): return a.server.running and a.server.authority.race.tick > 200), "revancha en marcha")
	check(a.client.race.elapsed < 20.0 and a.client.result.is_empty(), "sin restos de la carrera anterior")
	var slot: int = b.client.slot
	tap(b, KEY_ESCAPE)
	tap(b, KEY_ENTER)
	check(b.client == null and b.phase == "title" and b.screen == b.MENU, "salir vuelve al menú")
	check(until([a], func(): return a.server.members.size() == 1), "el anfitrión lo detecta")
	check(until([a], func(): return a.message.contains("Sigue la IA")), "y avisa: " + a.message)
	var racer: Dictionary = a.server.authority.race.racers[slot]
	var at: float = racer.distance
	var tick: int = a.server.authority.race.tick
	check(until([a], func(): return a.server.authority.race.tick > tick + 120), "la carrera continúa")
	check(racer.distance > at + 20.0, "la IA conduce su puesto")

	b.join("127.0.0.1")
	check(until([a, b], func(): return b.phase == "racing"), "se puede volver a la misma carrera")
	b.client.pilot = Pilot.drive
	check(b.client.slot == slot and b.race.racers[0].distance > at, "en el mismo puesto y sitio")
	tick = a.server.authority.race.tick
	check(until([a, b], func(): return a.server.authority.race.tick > tick + 300), "siguen los dos")
	var stat: Dictionary = a.server.stats.values().filter(func(s): return s.slot == slot)[0]
	var missed: int = stat.missed
	tick = a.server.authority.race.tick
	until([a, b], func(): return a.server.authority.race.tick > tick + 300)
	check(stat.missed - missed < 10, "sus órdenes llegan a tiempo tras volver: %d perdidas" % (stat.missed - missed))

	# El anfitrión cierra la sala.
	a.leave()
	check(until([b], func(): return b.client == null), "el otro equipo se entera")
	check(b.notice.contains("perdido") and b.phase == "title", "y vuelve al menú con un aviso")


# Quien solo envía mensajes imposibles acaba fuera de la sala.
func check_abuse() -> void:
	var room := Room.new()
	check(room.open_room(1, port + 1, "127.0.0.1") == OK, "sala de prueba")
	var rogue := Client.new()
	rogue.open(port + 1)
	var spin := func(done: Callable) -> bool:
		var end := Time.get_ticks_msec() + 5000
		while not done.call() and Time.get_ticks_msec() < end:
			room.tick()
			rogue.tick()
			OS.delay_msec(1)
		return done.call()
	check(spin.call(func(): return room.members.size() == 1), "entra en la sala")
	for i in Room.MAX_REJECTED + 1:
		rogue._send(1, PackedByteArray([99, i]), true)
	check(spin.call(func(): return room.members.is_empty()), "se expulsa a quien solo envía basura")
	rogue.close()
	room.close()


func captures() -> void:
	await shot(a, "lan_sala")
	ready_up()
	for game in [a, b]:
		game.client.pilot = Pilot.drive
	until([a, b], func(): return a.server.running and a.server.authority.race.tick > 420)
	await shot(b, "lan_carrera")


func shot(game, label: String) -> void:
	for other in [a, b]:
		other.visible = other == game
		for layer in other.find_children("*", "CanvasLayer", true, false):
			layer.visible = other == game
	game.camera.current = true
	game.update_view(0.0)
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png("res://build/%s.png" % label) == OK, "captura " + label)


func run() -> void:
	port = 32000 + randi() % 12000
	check_addresses()
	check_choice()
	a = open_game()
	b = open_game()
	await process_frame
	check_lobby()
	if OS.get_cmdline_user_args().has("--captures"):
		await captures()
	else:
		check_race()
		check_departures()
		check_abuse()
	a.queue_free()
	b.queue_free()
	await create_timer(0.25).timeout
