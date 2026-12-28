extends "res://tests/lan_tools.gd"
# Sala LAN: entrar con el teclado, elegir y correr hasta la clasificación.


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
	near_finish()
	var target: int = race.tick + 60
	check(until([a, b], func(): return race.tick > target), "los clientes alcanzan la nueva posición")
	var step := [0.0]
	var shown: Dictionary = b.race.racers[0]
	var last := [shown.distance]
	check(until([a, b], func():
		step[0] = maxf(step[0], absf(shown.distance - last[0]))
		last[0] = shown.distance
		return a.phase == "results" and b.phase == "results", 30000), "los dos llegan a meta")
	check(step[0] < 1.5, "avance sin saltos visibles: %.2f m en un tick" % step[0])
	check(until([a, b], func(): return not a.client.result.is_empty() and not b.client.result.is_empty()), "clasificación final")
	check(a.client.result == b.client.result and a.client.result.all(func(r): return r.time > 0.0), "la misma en los dos equipos")
	var errors: Array = b.client.errors.duplicate()
	errors.sort()
	print("Predicción: mediana %.3f m, p95 %.3f m. Mayor avance por tick %.2f m. Estado mayor %d bytes." % [errors[errors.size() / 2],
		errors[int(errors.size() * 0.95)], step[0], a.server.largest_state])
	check(a.server.rejected == 0, "sin mensajes rechazados")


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
	check_addresses()
	check_choice()
	await open_both()
	check_lobby()
	if OS.get_cmdline_user_args().has("--captures"):
		await captures()
	else:
		check_race()
	await close_both()
