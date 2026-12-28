extends RefCounted
# Pantalla de controles sobre el menú de inicio. La pinta el HUD. Se maneja con teclado, mando o ratón.
const Controls = preload("res://controls.gd")
const NAMES := {
	"run": "Acelerar", "brake": "Frenar", "left": "Izquierda", "right": "Derecha", "jump": "Saltar",
	"dash": "Impulso", "attack": "Atacar", "evolve": "Evolucionar", "block": "Bloquear"
}
const RESET := 9
const BACK := 10
const TOP := 172.0
const ROW := 40.0
const COLUMNS := [520.0, 790.0]
const CELL := Vector2(250, 34)

var game
var visible := false
var row := 0
var column := 0
var capturing := false
var notice := ""
# Ejes que ya estaban inclinados al empezar a escuchar: esperan a volver al centro.
var resting := {}
var latched := false


func open(pad: bool) -> void:
	row = 0
	column = int(pad)
	capturing = false
	latched = true
	notice = ""
	game._clear_controls()
	visible = true
	game.ui.queue_redraw()


func close() -> void:
	capturing = false
	visible = false
	game._clear_controls()


func cancel() -> void:
	capturing = false
	game.ui.queue_redraw()


func _begin(axes: Dictionary) -> void:
	capturing = true
	notice = ""
	resting.clear()
	for axis in axes:
		if absf(axes[axis]) > 0.3:
			resting[axis] = true


func _assign(code: int) -> void:
	var device: String = Controls.DEVICES[column]
	if not Controls.allowed(device, code):
		notice = "Ese botón está reservado. Prueba con otro." if column else "Esa tecla está reservada. Prueba con otra."
		return
	var action: String = Controls.ACTIONS[row]
	var other: String = game.controls.assign(device, action, code)
	capturing = false
	notice = "%s  →  %s" % [NAMES[action], Controls.code_name(device, code)]
	if other:
		notice += "      %s  →  %s" % [NAMES[other], game.controls.label(other, column == 1)]
	game.effects.sound("tick")


func _choose(axes: Dictionary) -> void:
	if row == RESET:
		game.controls.restore_defaults()
		notice = "Controles originales restaurados"
		game.effects.sound("tick")
	elif row == BACK:
		close()
	else:
		_begin(axes)


func _move(x: int, y: int) -> void:
	row = wrapi(row + y, 0, BACK + 1)
	column = posmod(column + x, 2)
	notice = ""


# Recibe todos los eventos mientras está abierta. axes: ejes antes de este evento.
func handle(event: InputEvent, axes: Dictionary) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		_key(event.keycode)
	elif event is InputEventJoypadButton and event.pressed:
		_button(event.button_index)
	elif event is InputEventJoypadMotion:
		_motion(event.axis, event.axis_value, axes)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not capturing:
		_click(event.position)
	game.ui.queue_redraw()


func _key(key: int) -> void:
	if capturing:
		if key == KEY_ESCAPE:
			capturing = false
		elif column == 0:
			_assign(key)
		return
	match key:
		KEY_ESCAPE: close()
		KEY_UP, KEY_W: _move(0, -1)
		KEY_DOWN, KEY_S: _move(0, 1)
		KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D: _move(1, 0)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: _choose({})


func _button(button: int) -> void:
	if capturing:
		if button == JOY_BUTTON_START:
			capturing = false
		elif column == 1:
			_assign(button)
		return
	match button:
		JOY_BUTTON_B, JOY_BUTTON_BACK: close()
		JOY_BUTTON_DPAD_UP: _move(0, -1)
		JOY_BUTTON_DPAD_DOWN: _move(0, 1)
		JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT: _move(1, 0)
		JOY_BUTTON_A: _choose(game.axes)


func _motion(axis: int, value: float, axes: Dictionary) -> void:
	if absf(value) < 0.3:
		resting.erase(axis)
	if capturing:
		if column == 1 and absf(value) > 0.6 and not resting.has(axis):
			resting[axis] = true
			_assign(Controls.axis_code(axis, value))
			latched = true
		return
	if axis not in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		return
	if absf(value) < 0.3 and absf(axes.get(JOY_AXIS_LEFT_X + JOY_AXIS_LEFT_Y - axis, 0.0)) < 0.3:
		latched = false
	elif absf(value) > 0.65 and not latched:
		latched = true
		if axis == JOY_AXIS_LEFT_X:
			_move(1, 0)
		else:
			_move(0, 1 if value > 0.0 else -1)


func _click(point: Vector2) -> void:
	var hit := floori((point.y - TOP) / ROW)
	if hit < 0 or hit > BACK or point.x < 240 or point.x > 1040:
		return
	row = hit
	if row < RESET:
		if point.x < COLUMNS[0]:
			return
		column = int(point.x >= COLUMNS[1])
	_choose({})


func paint(ui) -> void:
	ui.draw_rect(Rect2(0, 0, 1280, 720), Color("0c1839c8"))
	ui.plate(212, 48, 856, 624, ui.GLASS, 30)
	ui.text_at(250, 112, "CONTROLES", 44, ui.SUN, ui.SPEED)
	for i in 2:
		ui.center(COLUMNS[i] + CELL.x / 2, 153, ["TECLADO", "MANDO"][i], 18, ui.AQUA, ui.SPEED)
	for i in BACK + 1:
		var y := TOP + i * ROW
		if i >= RESET:
			var chosen := i == row
			ui.plate(COLUMNS[0], y + 3, 520, CELL.y, ui.SUN if chosen else ui.INK, 7)
			ui.center(COLUMNS[0] + 260, y + 27, "Restaurar controles originales" if i == RESET else "Volver", 18,
				ui.INK if chosen else ui.WHITE, ui.BOLD)
			continue
		var action: String = Controls.ACTIONS[i]
		ui.text_at(250, y + 27, NAMES[action], 21, ui.SUN if i == row else ui.WHITE, ui.BOLD)
		for j in 2:
			var active := i == row and j == column
			var names := PackedStringArray()
			for code in game.controls.maps[Controls.DEVICES[j]][action]:
				names.append(Controls.code_name(Controls.DEVICES[j], code))
			var value := "  /  ".join(names)
			if active and capturing:
				value = "Mueve o pulsa…" if j else "Pulsa una tecla…"
			ui.plate(COLUMNS[j], y + 3, CELL.x, CELL.y, ui.SUN if active else ui.INK, 7)
			ui.center(COLUMNS[j] + CELL.x / 2, y + 27, value, ui.fit(value, 18, CELL.x - 24, ui.BOLD),
				ui.INK if active else ui.WHITE, ui.BOLD)
	var help := "ESC   Cancelar" if capturing else "ENTER   Cambiar       Flechas   Moverse       ESC   Volver"
	if game.show_pad:
		help = "START   Cancelar" if capturing else "A   Cambiar       Stick   Moverse       B   Volver"
	ui.center(640, 655, notice if notice else help, ui.fit(notice, 18, 780, ui.BOLD), ui.AQUA if notice else ui.WHITE, ui.BOLD)
