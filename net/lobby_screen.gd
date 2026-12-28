extends "res://hud.gd"
# Menú, sala, carrera y resultado de la partida LAN con el estilo del juego.
const MAIN := Rect2(63, 520, 300, 64)
const SECOND := Rect2(383, 520, 240, 64)


func button(box: Rect2, label, key, strong):
	plate(box.position.x, box.position.y, box.size.x, box.size.y, SUN if strong else INK, 14)
	var ink := INK if strong else WHITE
	text_at(box.position.x + 24, box.position.y + 42, label, 23, ink, SPEED)
	var w = BOLD.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	text_at(box.end.x - w - 24, box.position.y + 41, key, 16, ink)


func runner_picker():
	var id = game.selected
	plate(RUNNER_RECT.position.x, RUNNER_RECT.position.y, RUNNER_RECT.size.x, RUNNER_RECT.size.y)
	center(836, 615, "‹", 44, SUN)
	center(1189, 615, "›", 44, SUN)
	center(1013, 592, NAMES[id].to_upper(), 25, COLORS[id])
	center(1013, 618, game.Race.SKILLS[id] + "  •  " + TRAVEL[game.Race.travel_kind(id)], 15, WHITE, BOLD)
	center(1013, 640, "Cruceta   Corredor" if game.show_pad else "A / D   Corredor", 15, WHITE, BOLD)


func title():
	for x in range(0, 780, 4):
		var a = 0.84 * (1.0 - smoothstep(310.0, 775.0, float(x)))
		draw_rect(Rect2(x, 0, 4, 720), Color(0.018, 0.06, 0.19, a))
	text_at(62, 116, "SALA LAN", 78, WHITE, SPEED, 10)
	plate(62, 136, 330, 6, SUN, 7)
	var pad: bool = game.show_pad
	var enter := "A" if pad else "ENTER"
	match game.screen:
		game.MENU:
			text_at(66, 196, "Dos jugadores en la misma red y diez rivales.", 20)
			text_at(66, 250, "Dificultad   %s" % LEVELS[game.difficulty], 20, AQUA)
			text_at(330, 250, "LB / RB" if pad else "Q / E", 16)
			text_at(66, 308, "B   Inicio" if pad else "ESC   Inicio", 17, AQUA)
			button(MAIN, "CREAR SALA", enter, true)
			button(SECOND, "UNIRSE", "X" if pad else "U", false)
		game.ADDRESS:
			text_at(66, 196, "Escribe la dirección que ve el otro jugador.", 20)
			plate(62, 226, 480, 62, INK, 10)
			text_at(88, 268, game.typed + ("|" if fmod(game.clock, 1.0) < 0.5 else ""), 30, AQUA)
			text_at(66, 322, "También puedes pegarla con Ctrl + V.", 16)
			button(MAIN, "ENTRAR", enter, true)
			button(SECOND, "VOLVER", "B" if pad else "ESC", false)
		game.CONNECTING:
			text_at(66, 210, "Conectando…", 28, AQUA, SPEED)
			button(SECOND, "CANCELAR", "B" if pad else "ESC", false)
		game.ROOM:
			room(enter)
	if game.notice:
		plate(62, 446, 640, 46, INK, 10)
		text_at(84, 476, game.notice, fit(game.notice, 17, 590), SUN)
	runner_picker()
	if game.controls_menu.visible:
		game.controls_menu.paint(self)


func room(enter):
	var info: Dictionary = game.client.room
	for i in info.seats.size():
		var seat = info.seats[i]
		var y: int = 252 + i * 84
		var mine: bool = i == info.seat
		plate(62, y, 560, 72, Color("235172") if mine else GLASS, 12)
		text_at(90, y + 44, "Tú" if mine else "Rival", 20, AQUA if mine else WHITE)
		if seat == null:
			text_at(190, y + 44, "Esperando a otro jugador…", 20, Color("b4c6d9"))
			continue
		text_at(190, y + 45, NAMES[seat.character], 25, COLORS[seat.character], SPEED)
		text_at(440, y + 44, "LISTO" if seat.ready else "Eligiendo", 19, SUN if seat.ready else WHITE)
	if game.is_host():
		var addresses = game.Lan.mine() if game.listen == "*" else PackedStringArray(["127.0.0.1 (solo este equipo)"])
		var shown := "   ó   ".join(addresses.slice(0, 3)) if not addresses.is_empty() else "sin conexión de red"
		text_at(66, 190, "Tu dirección:   " + shown, fit("Tu dirección:   " + shown, 21, 690), SUN)
	else:
		text_at(66, 190, "En la sala del otro jugador", 21, SUN)
	text_at(66, 226, "Dificultad   %s" % LEVELS[info.difficulty], 17)
	if info.racing:
		text_at(66, 436, "La carrera anterior está terminando", 17)
	button(MAIN, "NO ESTOY LISTO" if info.seats[info.seat].ready else "LISTO", enter, not info.seats[info.seat].ready)
	button(SECOND, "SALIR", "B" if game.show_pad else "ESC", false)


func results():
	draw_rect(Rect2(0, 0, 1280, 720), Color("0c18396b"))
	plate(332, 60, 616, 590, GLASS, 40)
	var done: bool = not game.client.result.is_empty()
	center(640, 135, "CLASIFICACIÓN" if done else "¡META!", 50, SUN, SPEED)
	var sim = game.client.race
	var players: Array = game.Room.GRID
	for slot in sim.racers.size():
		var r = sim.racers[slot]
		var rank = sim.rank_of(slot)
		var y = 156 + rank * 32
		if slot in players:
			plate(400, y - 23, 486, 30, Color("235172") if slot == game.client.slot else Color("4b3f66"))
		text_at(425, y, "%d.º" % rank, 19, COLORS[r.character], SPEED)
		text_at(490, y, NAMES[r.character], 18)
		if slot in players:
			text_at(620, y, "Tú" if slot == game.client.slot else "Rival", 16, AQUA)
		text_at(740, y, timer(r.finish) if r.finish > 0 else "En pista", 18)
	var wait := "Esperando a los demás corredores       %s   Salir" % ("B" if game.show_pad else "ESC")
	center(640, 618, wait if not done else "A   Volver a la sala       B   Salir" if game.show_pad else "ENTER   Volver a la sala       ESC   Salir", 20, AQUA, BOLD)


func _draw():
	match game.phase:
		"title":
			title()
		"results":
			results()
		"count":
			identity(game.race.racers[0])
			speedometer(game.race.racers[0])
			center(640, 329, str(ceili(game.pending)), 114, SUN, SPEED, 18)
			center(640, 400, "Mantén %s para acelerar" % key_of("run"), 25, WHITE, BOLD, 7)
		_:
			dashboard()
	if game.leaving:
		draw_rect(Rect2(0, 0, 1280, 720), Color("0c183997"))
		center(640, 300, "¿SALIR DE LA PARTIDA?", 50, SUN, SPEED, 9)
		center(640, 350, "La carrera no se detiene." + (" Al salir se cierra la sala." if game.is_host() else " La IA seguirá en tu puesto."), 20, WHITE, BOLD, 6)
		center(640, 400, "A   Salir       START   Seguir corriendo" if game.show_pad else "ENTER   Salir       C   Seguir corriendo", 22, WHITE, BOLD, 6)
