extends "res://main.gd"
# Sala LAN para dos. Hereda del juego el mundo, los controles y la vista. El equipo que
# crea la sala ejecuta el servidor y su propio cliente; el otro, solo un cliente.
# Uso, comprobaciones y límites: net/README.md
const Room = preload("res://net/room.gd")
const Client = preload("res://net/client.gd")
const Lan = preload("res://net/lan.gd")
const Perspective = preload("res://replay/perspective.gd")
const Screen = preload("res://net/lobby_screen.gd")
const COUNTDOWN := 3.0
const CONNECT_LIMIT := 6000

enum { MENU, ADDRESS, CONNECTING, ROOM }

var screen := MENU
var server
var client
var port := Room.PORT
# Las pruebas usan 127.0.0.1. "*" escucha en la red local.
var listen := "*"
var typed := ""
var notice := ""
var leaving := false
var view = Perspective.new()
var _latched := {}
var _axes_now := {}
var _started := 0
var _dialed := 0
var _seen_players := 0


func _init() -> void:
	ui.free()
	ui = Screen.new()
	view.pull = _pull


func _ready() -> void:
	if "--local" in OS.get_cmdline_user_args():
		listen = "127.0.0.1"
	super()
	var own := Lan.mine()
	typed = own[0].get_slice(".", 0) + "." + own[0].get_slice(".", 1) + "." + own[0].get_slice(".", 2) + "." if not own.is_empty() else ""


func is_host() -> bool:
	return server != null


func seat() -> int:
	return client.room.get("seat", 0) if client else 0


func host() -> void:
	leave()
	server = Room.new()
	if server.open_room(difficulty, port, listen) != OK:
		server = null
		notice = "No se puede crear la sala: el puerto %d está ocupado" % port
		return
	_dial("127.0.0.1")


func join(address: String) -> void:
	leave()
	if not Lan.is_local(address):
		notice = "Escribe la dirección de un equipo de tu red, por ejemplo 192.168.1.20"
		screen = ADDRESS
		return
	_dial(address)


func _dial(address: String) -> void:
	client = Client.new()
	client.countdown = true
	client.pilot = func(_race, _slot): return _order()
	notice = ""
	if client.open(port, address) != OK:
		leave("No se puede abrir la conexión")
		return
	_dialed = Time.get_ticks_msec()
	_started = 0
	_seen_players = 0
	screen = CONNECTING


# Cierra la partida y vuelve al menú. why: aviso para el jugador.
func leave(why := "") -> void:
	if client:
		client.close()
	if server:
		server.close()
	client = null
	server = null
	leaving = false
	notice = why
	_latched.clear()
	if screen != ADDRESS or why == "":
		screen = MENU
	if phase != "title":
		restart("title")
	ui.queue_redraw()


func select_runner(direction: int) -> void:
	if screen == ROOM and client.room.seats[seat()].ready:
		return
	super(direction)
	if screen == ROOM:
		client.choose(selected, false)


func set_ready() -> void:
	client.choose(selected, not client.room.seats[seat()].ready)
	effects.sound("tick")


# Sin pausa en red: al perder el foco solo se sueltan los controles.
func _pause() -> void:
	_clear_controls()


# Orden para el siguiente tick. Las pulsaciones se envían una sola vez, aunque el
# cliente avance cero o dos ticks en un fotograma para ajustar su adelanto.
func _order() -> Dictionary:
	var order := _axes_now.merged(_latched)
	_latched.clear()
	return order


func _pull(_dt: float, cmd: Dictionary) -> void:
	_axes_now = {"steer": cmd.get("steer", 0.0), "throttle": cmd.get("throttle", 0.0)}
	for action in Race.ACTIONS:
		if action in ["rise", "dive"]:
			_axes_now[action] = cmd.get(action, false)
		elif cmd.get(action, false):
			_latched[action] = true
	_pump()
	if client:
		_show_race()


func _pump() -> void:
	if server:
		server.tick()
	if client:
		client.tick()


# Copia la predicción a la vista y le suma la corrección que falta por suavizar.
func _show_race() -> void:
	view.copy(client.race)
	for i in view.racers.size():
		var r: Dictionary = view.racers[i]
		if r.finish == 0.0:
			var offset: Array = client.offsets[view.original(i)]
			r.distance = maxf(r.distance + offset[0], 0.0)
			r.lane = clampf(r.lane + offset[1], -Race.EDGE, Race.EDGE)
	view.events = client.events.map(func(e): return {"kind": e.kind, "source": view.seen(e.source), "target": view.seen(e.target)})
	client.events.clear()


func _physics_process(dt: float) -> void:
	clock += dt
	message_left -= dt
	if phase == "racing":
		advance(dt, command() if not leaving else {})
	elif client:
		_pump()
		if phase in ["count", "results"]:
			_show_race()
			view.events.clear()
	if client:
		_watch_connection()
	if client:
		if client.starts > _started:
			_begin()
		elif phase == "count":
			_count(dt)
		_watch_players()
	update_view(dt)


func _count(dt: float) -> void:
	var old := ceili(pending)
	pending -= dt
	if pending <= 0.001:
		_go("¡YA!")
	elif ceili(pending) < old:
		effects.sound("tick")


func _go(text: String) -> void:
	client.hold = false
	phase = "racing"
	notify_player(text)
	effects.sound("go")


func _watch_connection() -> void:
	if client.refused or client.failed:
		leave(client.refused if client.refused else "No se entiende la respuesta del otro equipo")
	elif screen == CONNECTING:
		if not client.room.is_empty():
			screen = ROOM
			client.choose(selected, false)
		elif Time.get_ticks_msec() - _dialed > CONNECT_LIMIT:
			leave("Nadie responde en esa dirección. Comprueba que la sala está abierta")
	elif not client.connected:
		leave("Se ha perdido la conexión con la sala")


# Avisa cuando el otro jugador entra o se va.
func _watch_players() -> void:
	if screen != ROOM:
		return
	var count: int = client.room.seats.filter(func(s): return s != null).size()
	if _seen_players and count != _seen_players:
		if phase == "racing":
			notify_player("El otro jugador ha vuelto" if count > _seen_players else "El otro jugador se ha ido. Sigue la IA")
		notice = "" if count > _seen_players else "El otro jugador se ha ido"
		effects.sound("alert")
	_seen_players = count


func _begin() -> void:
	_started = client.starts
	race = view
	view.hero = client.slot
	_clear_presses()
	_seat_view()
	_stop_audio()
	effects.clear_fx()
	preview_stage = 0
	message_left = 0.0
	notice = ""
	leaving = false
	pending = COUNTDOWN
	phase = "count"
	_show_race()
	if client.resumed:
		_go("De vuelta en la carrera")
	else:
		effects.sound("tick")


func _clear_presses() -> void:
	presses.clear()
	_latched.clear()


# Un modelo por puesto, girados para que el propio sea el 0.
func _seat_view() -> void:
	for twin in twins:
		twin.hide()
		twin.queue_free()
	twins.clear()
	for actor in roster:
		actor.hide()
	for i in actors.size():
		var id: int = client.race.racers[view.original(i)].character
		actors[i] = roster[id] if roster[id] not in actors.slice(0, i) else _add_twin(id)
		colors[i] = Hud.COLORS[id]


func in_race() -> bool:
	return phase in ["count", "racing"]


func back() -> void:
	if screen == ADDRESS:
		screen = MENU
	elif screen == MENU:
		get_tree().change_scene_to_file("res://main.tscn")
	elif in_race() and not leaving:
		leaving = true
		_clear_controls()
	else:
		leave()


func confirm() -> void:
	if leaving:
		leave()
	elif screen == MENU:
		host()
	elif screen == ADDRESS:
		join(typed)
	elif screen == ROOM and phase == "title":
		set_ready()
	elif phase == "results" and not client.result.is_empty():
		restart("title")


func ask_address() -> void:
	screen = ADDRESS
	notice = ""


func _unhandled_key_input(ev) -> void:
	if not focused or not ev.pressed or controls_menu.visible:
		super(ev)
		return
	if screen == ADDRESS and _type(ev):
		ui.queue_redraw()
		return
	if ev.echo:
		return
	show_pad = false
	match ev.keycode:
		KEY_ESCAPE: back()
		KEY_ENTER, KEY_KP_ENTER: confirm()
		KEY_R, KEY_P, KEY_T, KEY_G, KEY_V:
			if in_race():
				_queue_action(controls.action_of("teclado", ev.keycode))
		KEY_U when screen == MENU: ask_address()
		_:
			if leaving:
				if ev.keycode == KEY_C:
					leaving = false
			elif phase != "title" or ev.keycode in [KEY_M, KEY_A, KEY_D, KEY_LEFT, KEY_RIGHT] \
					or (screen == MENU and ev.keycode in [KEY_Q, KEY_E, KEY_O]):
				super(ev)
	ui.queue_redraw()


# true si la tecla forma parte de la dirección.
func _type(ev) -> bool:
	if ev.keycode == KEY_BACKSPACE:
		typed = typed.left(-1)
	elif ev.is_command_or_control_pressed() and ev.keycode == KEY_V and not ev.echo:
		typed = DisplayServer.clipboard_get().strip_edges().left(39)
	elif ev.unicode and char(ev.unicode) in "0123456789.:abcdef" and typed.length() < 39:
		typed += char(ev.unicode)
	else:
		return ev.keycode in [KEY_A, KEY_D, KEY_LEFT, KEY_RIGHT]
	return true


func _pad_button(ev) -> void:
	if not ev.pressed or controls_menu.visible:
		super(ev)
		return
	show_pad = true
	if in_race() and not leaving:
		if ev.button_index == JOY_BUTTON_START:
			back()
		elif ev.button_index != JOY_BUTTON_BACK:
			super(ev)
		return
	match ev.button_index:
		JOY_BUTTON_A: confirm()
		JOY_BUTTON_B: back()
		JOY_BUTTON_START: leaving = false
		JOY_BUTTON_X when screen == MENU: ask_address()
		JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT:
			if phase == "title":
				select_runner(-1 if ev.button_index == JOY_BUTTON_DPAD_LEFT else 1)
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			if screen == MENU:
				select_difficulty(difficulty + (-1 if ev.button_index == JOY_BUTTON_LEFT_SHOULDER else 1))
	ui.queue_redraw()


func _input(ev) -> void:
	if ev is InputEventMouseButton and phase == "title" and not controls_menu.visible:
		if focused and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			show_pad = false
			if Screen.MAIN.has_point(ev.position):
				confirm()
			elif Screen.SECOND.has_point(ev.position):
				if screen == MENU:
					ask_address()
				else:
					back()
			elif Hud.RUNNER_RECT.has_point(ev.position):
				select_runner(-1 if ev.position.x < Hud.RUNNER_RECT.get_center().x else 1)
		return
	super(ev)


func _exit_tree() -> void:
	if client:
		client.close()
	if server:
		server.close()
