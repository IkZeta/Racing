extends RefCounted

# El HUD se dibuja a 1280 × 720, también al cambiar el tamaño de la ventana.
static var path := "user://ajustes.cfg"
const TABS := ["PANTALLA", "GRÁFICOS", "SONIDO", "CARRERA"]
const ROWS := [
	["fullscreen", "resolution", "vsync", "fps", "background"],
	["aa", "shadows", "clouds", "trails", "lines"],
	["master", "music", "effects", "ambient", "steps", "wind"],
	["distance", "fov", "roll", "zoom", "tips"],
]
const SIZES := [Vector2i(960,540), Vector2i(1280,720), Vector2i(1600,900),
	Vector2i(1920,1080), Vector2i(2560,1440), Vector2i(3840,2160)]
const LIMITS := [0, 30, 60, 90, 120, 144, 165, 240]
const VOLUMES := ["master", "music", "effects", "ambient", "steps", "wind"]
const DEFAULTS := {
	"fullscreen":0, "resolution":1, "vsync":1, "fps":0, "background":1,
	"aa":1, "shadows":1, "clouds":1, "trails":1, "lines":1,
	"master":10, "music":8, "effects":10, "ambient":10, "steps":10, "wind":10,
	"distance":1, "fov":1, "roll":1, "zoom":1, "tips":1,
}
const LABELS := {
	"fullscreen":"Modo de pantalla", "resolution":"Resolución de ventana", "vsync":"Sincronización vertical",
	"fps":"Límite de FPS", "background":"Limitar FPS sin foco",
	"aa":"Suavizado de bordes", "shadows":"Sombras solares", "clouds":"Nubes",
	"trails":"Estelas de movimiento", "lines":"Efectos de pantalla",
	"master":"Volumen general", "music":"Música", "effects":"Habilidades y avisos", "ambient":"Ambiente y movimiento",
	"steps":"Pisadas", "wind":"Viento y velocidad",
	"distance":"Cámara de persecución", "fov":"Campo de visión", "roll":"Inclinación al girar",
	"zoom":"Zoom de impulso", "tips":"Consejos de ruta",
}
const CHOICES := {
	"fullscreen":["Ventana","Pantalla completa"], "background":["Sin cambio","30 FPS"],
	"aa":["No","MSAA 2×","MSAA 4×","MSAA 8×"],
	"distance":["Cerca","Normal","Lejos"], "fov":["−5°","Normal","+5°","+10°"],
}
const TITLE := Rect2(527, 625, 176, 40)
const PAUSE := Rect2(515, 431, 250, 54)
const BUTTONS := [Rect2(204,553,240,54),Rect2(524,553,234,54),Rect2(805,553,270,54)]
var game
var values := DEFAULTS.duplicate()
var draft := {}
var visible := false
var tab := 0
var row := 0
var error := ""
var deadline := 0

func count(key: String) -> int:
	if key in VOLUMES:
		return 11
	if key == "resolution":
		return SIZES.size()
	if key == "fps":
		return LIMITS.size()
	return CHOICES.get(key, ["No", "Sí"]).size()

func label(key: String) -> String:
	var v: int = draft[key]
	if key in VOLUMES:
		return "%d %%" % (v * 10)
	if key == "resolution":
		return "Nativa" if draft.fullscreen else "%d × %d" % [SIZES[v].x, SIZES[v].y]
	if key == "fps":
		return "Sin límite" if v == 0 else str(LIMITS[v])
	return CHOICES.get(key, ["No", "Sí"])[v]

func setup(owner) -> void:
	game = owner
	var file := ConfigFile.new()
	var saved := path != "" and FileAccess.file_exists(path) and file.load(path) == OK
	if saved:
		for key in DEFAULTS:
			var v = file.get_value("ajustes", key, DEFAULTS[key])
			if typeof(v) == TYPE_INT and v >= 0 and v < count(key):
				values[key] = v
	for key in VOLUMES.slice(1):
		var bus := "Rafaga_" + str(key)
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	for node in game.effects.get_children():
		if node is AudioStreamPlayer:
			if str(game.effects.sfx.find_key(node)).begins_with("step_"):
				node.bus = "Rafaga_steps"
			elif node in game.effects.sfx.values():
				node.bus = "Rafaga_effects"
			elif node == game.effects.wind or node in game.effects.travel_loops.values():
				node.bus = "Rafaga_ambient"
			else:
				node.bus = "Rafaga_steps"
	for node in game.speed_mix.get_children():
		node.bus = "Rafaga_wind"
	apply(values, saved and not game.get_window().has_meta("rafaga_display"))
	game.get_window().set_meta("rafaga_display", true)

func volume(config: Dictionary) -> void:
	for key in VOLUMES:
		var bus := 0 if key == "master" else AudioServer.get_bus_index("Rafaga_" + str(key))
		AudioServer.set_bus_mute(bus, config[key] == 0)
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxi(1, config[key]) / 10.0))

func limit(config: Dictionary) -> void:
	var fps: int = LIMITS[config.fps]
	Engine.max_fps = 30 if not game.focused and config.background and (fps == 0 or fps > 30) else fps

func apply(config: Dictionary, display: bool) -> void:
	volume(config)
	game.sun.shadow_enabled = config.shadows == 1
	game.track._clouds.visible = config.clouds == 1
	if DisplayServer.get_name() == "headless":
		return
	if path != "" or visible:
		limit(config)
	var win: Window = game.get_window()
	win.msaa_3d = config.aa
	if display:
		if config.fullscreen:
			win.mode = Window.MODE_FULLSCREEN
		else:
			win.mode = Window.MODE_WINDOWED
			var rect := DisplayServer.screen_get_usable_rect(win.current_screen)
			var size: Vector2i = SIZES[config.resolution]
			var fit := minf(1.0, minf((rect.size.x - 20.0) / size.x, (rect.size.y - 60.0) / size.y))
			win.size = Vector2i(Vector2(size) * fit)
			win.position = rect.position + (rect.size - win.size) / 2
	if not visible and not display:
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if config.vsync else DisplayServer.VSYNC_DISABLED)

func open() -> void:
	visible = true
	draft = values.duplicate()
	row = 0
	tab = 0
	error = ""
	game._clear_controls()
	game.ui.queue_redraw()

func close(save: bool) -> void:
	var changed: bool = draft.fullscreen != values.fullscreen or (not draft.fullscreen and draft.resolution != values.resolution)
	if save and deadline == 0 and changed and DisplayServer.get_name() != "headless":
		deadline = Time.get_ticks_msec() + 12000
		apply(draft, true)
		game.ui.queue_redraw()
		return
	if save and path != "":
		var file := ConfigFile.new()
		for key in draft:
			file.set_value("ajustes", key, draft[key])
		if file.save(path) != OK:
			error = "No se pudo guardar. Comprueba los permisos de la carpeta de usuario."
			save = false
	if save:
		values = draft.duplicate()
	apply(values, not save and deadline != 0)
	deadline = 0
	visible = error != ""
	game._clear_controls()
	game.ui.queue_redraw()

func tick() -> void:
	if deadline:
		if Time.get_ticks_msec() >= deadline:
			close(false)
		else:
			game.ui.queue_redraw()

func change(delta: int) -> void:
	var key: String = ROWS[tab][row]
	if key == "resolution" and draft.fullscreen:
		return
	if key in VOLUMES:
		draft[key] = clampi(draft[key] + delta, 0, 10)
		volume(draft)
		game.effects.sound("tick")
	else:
		draft[key] = posmod(draft[key] + delta, count(key))

func handle(ev) -> void:
	var key := 0
	if ev is InputEventKey and ev.pressed and not ev.echo:
		game.show_pad = false
		key = ev.keycode
	elif ev is InputEventJoypadButton and ev.pressed:
		game.show_pad = true
		key = {JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN,
			JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,
			JOY_BUTTON_LEFT_SHOULDER:KEY_Q,JOY_BUTTON_RIGHT_SHOULDER:KEY_E,
			JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_START:KEY_F2,
			JOY_BUTTON_Y:KEY_DELETE}.get(ev.button_index,0)
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		game.show_pad = false
		var p: Vector2 = ev.position
		if not deadline:
			if Rect2(204,152,872,46).has_point(p):
				tab = int((p.x-204)/218)
				row = 0
			elif Rect2(204,214,872,290).has_point(p):
				row = int((p.y-214)/pitch())
				key = KEY_LEFT if p.x < 860 else KEY_RIGHT
		for i in BUTTONS.size():
			if BUTTONS[i].has_point(p):
				key = [KEY_DELETE, KEY_ESCAPE, KEY_F2][i]
	else:
		return
	error = ""
	game.ui.queue_redraw()
	if key == KEY_ESCAPE:
		close(false)
	elif key == KEY_F2 or key == KEY_ENTER or key == KEY_KP_ENTER:
		close(true)
	elif not deadline:
		match key:
			KEY_Q, KEY_E, KEY_TAB:
				tab = posmod(tab + (-1 if key == KEY_Q else 1), TABS.size())
				row = 0
			KEY_UP, KEY_DOWN: row = posmod(row + (-1 if key == KEY_UP else 1), ROWS[tab].size())
			KEY_LEFT, KEY_RIGHT: change(-1 if key == KEY_LEFT else 1)
			KEY_DELETE:
				draft = DEFAULTS.duplicate()
				volume(draft)

# Alto de cada fila. La pestaña con más opciones las junta un poco.
func pitch() -> float:
	return 290.0 / ROWS[tab].size()

func paint(h) -> void:
	h.draw_rect(Rect2(0,0,1280,720), Color("050e29be"))
	h.draw_rect(Rect2(168,55,944,606), Color("0d1b3afb"))
	h.plate(204,87,10,42,h.AQUA,4)
	h.text_at(230,124,"AJUSTES",43,h.WHITE,h.SPEED)
	var pad: bool = game.show_pad
	h.text_at(719,117,"LB / RB    Pestaña       Cruceta    Cambiar" if pad else "Q / E    Pestaña       ↑ ↓    Elegir       ← →    Cambiar",15,h.AQUA)
	for i in TABS.size():
		h.plate(204+218*i,152,217,46,h.AQUA if tab==i else h.INK)
		h.center(312+218*i,183,TABS[i],19,h.INK if tab==i else h.WHITE)
	var tall := pitch()
	for i: int in ROWS[tab].size():
		var k: String = ROWS[tab][i]
		var y := 214.0+tall*i
		var line := y+tall*0.6
		var active := i==row
		var off: bool = k=="resolution" and draft.fullscreen
		var ink := Color("9cafcf") if off else Color.WHITE
		h.draw_rect(Rect2(204,y,872,tall-4),Color("253e65") if active else Color("15294c"))
		if active:
			h.draw_rect(Rect2(204,y,5,tall-4),h.SUN)
		h.text_at(230,line,LABELS[k],20,ink)
		if k in VOLUMES:
			for n in 10:
				h.draw_rect(Rect2(534+20*n,line-14,16,13),h.AQUA if n<draft[k] else h.INK)
		h.center(884,line,label(k),20,h.SUN if active and not off else ink,h.BOLD)
		if not off:
			h.center(757,line+1,"‹",30,h.AQUA)
			h.center(1030,line+1,"›",30,h.AQUA)
	var hint: String = ["La ventana se ajusta al escritorio. Pantalla completa usa la resolución nativa.",
		"Reduce el suavizado y las sombras para mejorar la fluidez.",
		"Los cambios se escuchan al instante. M silencia el juego durante la carrera.",
		"Los avisos de ataque siguen activos aunque ocultes los consejos."][tab]
	h.center(640,531,hint if not error else error,16,h.AQUA if not error else h.SUN,h.BOLD)
	if deadline:
		h.draw_rect(Rect2(188,151,904,389),h.INK)
		h.center(640,320,"¿Conservar esta pantalla?",32)
		h.center(640,370,"Se restaurará en %d s" % ceili((deadline-Time.get_ticks_msec())/1000.0),22,h.AQUA,h.BOLD)
	var labels := ["Y   Restaurar" if pad else "Supr   Restaurar", "B   Cancelar" if pad else "Esc   Cancelar", "A   Guardar" if pad else "Intro   Guardar"]
	for i in BUTTONS.size():
		if deadline and i==0:
			continue
		var b: Rect2 = BUTTONS[i]
		h.plate(b.position.x,b.position.y,b.size.x,b.size.y,h.SUN if i==2 else Color("284167"))
		h.center(b.get_center().x,b.position.y+35,labels[i],20,h.INK if i==2 else h.WHITE)
