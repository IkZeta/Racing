extends "res://tests/lan_tools.gd"
# Sala LAN: revancha, marchas, regreso, cierre del anfitrión y mensajes no válidos.


# Metros hasta la meta por la carretera.
func race_left(r: Dictionary) -> float:
	var road: PackedVector2Array = Sim.Map.highway()
	return Sim.Map.length_of(road) - Sim.Map.nearest(road, r.pos).y


# Revancha, marcha a mitad de carrera, relevo y regreso al mismo puesto.
func check_departures() -> void:
	ready_up()
	for game in [a, b]:
		game.client.pilot = Pilot.drive
	check(until([a, b], func(): return a.server.running and a.server.authority.race.tick > 60), "primera carrera en marcha")
	near_finish()
	check(until([a, b], func(): return not a.client.result.is_empty() and not b.client.result.is_empty(), 25000), "primera carrera terminada")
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
	var at: float = race_left(racer)
	var tick: int = a.server.authority.race.tick
	check(until([a], func(): return a.server.authority.race.tick > tick + 120), "la carrera continúa")
	check(race_left(racer) < at - 20.0, "la IA conduce su puesto")

	b.join("127.0.0.1")
	check(until([a, b], func(): return b.phase == "racing"), "se puede volver a la misma carrera")
	b.client.pilot = Pilot.drive
	check(b.client.slot == slot and race_left(b.race.racers[0]) < at, "en el mismo puesto y sitio")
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
	port = 20000 + randi() % 12000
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


func run() -> void:
	check_abuse()
	await open_both()
	meet()
	check_departures()
	await close_both()
