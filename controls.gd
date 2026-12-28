extends RefCounted
# Asignación de teclado y mando a las acciones de carrera, con guardado local.
# Los menús, la pausa y el reinicio usan teclas fijas, que no se pueden asignar.

const ACTIONS := ["run", "brake", "left", "right", "jump", "dash", "attack", "evolve", "block"]
const PRESSES := ["jump", "dash", "attack", "evolve", "block"]
const DEVICES := ["teclado", "mando"]
const VERSION := 1
# Un eje se guarda como AXIS + eje * 2, más 1 si es el sentido negativo.
const AXIS := 1000
const DEFAULTS := {
	"teclado": {
		"run": [KEY_W, KEY_UP], "brake": [KEY_S, KEY_DOWN], "left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT],
		"jump": [KEY_SPACE], "dash": [KEY_SHIFT], "attack": [KEY_F], "evolve": [KEY_E], "block": [KEY_C]
	},
	"mando": {
		"run": [AXIS + JOY_AXIS_TRIGGER_RIGHT * 2], "brake": [AXIS + JOY_AXIS_TRIGGER_LEFT * 2],
		"left": [AXIS + JOY_AXIS_LEFT_X * 2 + 1, JOY_BUTTON_DPAD_LEFT], "right": [AXIS + JOY_AXIS_LEFT_X * 2, JOY_BUTTON_DPAD_RIGHT],
		"jump": [JOY_BUTTON_A], "dash": [JOY_BUTTON_RIGHT_SHOULDER], "attack": [JOY_BUTTON_X],
		"evolve": [JOY_BUTTON_Y], "block": [JOY_BUTTON_LEFT_SHOULDER]
	}
}
const RESERVED := {
	"teclado": [KEY_NONE, KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_R, KEY_M, KEY_META, KEY_UNKNOWN],
	"mando": [JOY_BUTTON_START, JOY_BUTTON_BACK, JOY_BUTTON_GUIDE]
}
const KEY_NAMES := {
	KEY_SPACE: "ESPACIO", KEY_SHIFT: "SHIFT", KEY_CTRL: "CTRL", KEY_ALT: "ALT", KEY_TAB: "TAB",
	KEY_BACKSPACE: "RETROCESO", KEY_DELETE: "SUPR", KEY_INSERT: "INSERT", KEY_HOME: "INICIO", KEY_END: "FIN",
	KEY_PAGEUP: "RE PÁG", KEY_PAGEDOWN: "AV PÁG", KEY_CAPSLOCK: "BLOQ MAYÚS",
	KEY_UP: "ARRIBA", KEY_DOWN: "ABAJO", KEY_LEFT: "IZQUIERDA", KEY_RIGHT: "DERECHA",
	KEY_COMMA: ",", KEY_PERIOD: ".", KEY_MINUS: "-", KEY_PLUS: "+", KEY_SEMICOLON: ";", KEY_LESS: "<"
}
const BUTTON_NAMES := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_DPAD_UP: "CRUCETA ↑", JOY_BUTTON_DPAD_DOWN: "CRUCETA ↓",
	JOY_BUTTON_DPAD_LEFT: "CRUCETA ←", JOY_BUTTON_DPAD_RIGHT: "CRUCETA →"
}
const AXIS_NAMES := [
	["STICK →", "STICK ←"], ["STICK ↓", "STICK ↑"],
	["STICK 2 →", "STICK 2 ←"], ["STICK 2 ↓", "STICK 2 ↑"], ["LT", ""], ["RT", ""]
]

var maps: Dictionary = DEFAULTS.duplicate(true)
# Las pruebas usan otra ruta. Vacía no lee ni guarda.
static var path := "user://controles.json"


func load_saved() -> void:
	maps = DEFAULTS.duplicate(true)
	if path == "" or not FileAccess.file_exists(path):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary \
			or json.data.get("version") != float(VERSION):
		return
	# Cada dispositivo se lee por separado: uno dañado no afecta al otro.
	for device in DEVICES:
		var map: Dictionary = _parse(device, json.data.get(device))
		if not map.is_empty():
			maps[device] = map


func save() -> bool:
	if path == "":
		return true
	var data := {"version": VERSION}
	data.merge(maps)
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return false
	var stored := file.store_string(JSON.stringify(data, "\t"))
	file.close()
	return stored and DirAccess.rename_absolute(path + ".tmp", path) == OK


func restore_defaults() -> bool:
	maps = DEFAULTS.duplicate(true)
	return save()


# Devuelve el mapa con enteros, o vacío si falta algo, se repite o está reservado.
static func _parse(device: String, raw: Variant) -> Dictionary:
	if not raw is Dictionary or raw.size() != ACTIONS.size():
		return {}
	var map := {}
	var used := {}
	for action in ACTIONS:
		var codes: Variant = raw.get(action)
		if not codes is Array or codes.is_empty() or codes.size() > 2:
			return {}
		map[action] = []
		for value in codes:
			if not value is float or value != floorf(value) or absf(value) > 1e9:
				return {}
			var code := int(value)
			if not allowed(device, code) or used.has(code):
				return {}
			used[code] = true
			map[action].append(code)
	return map


static func allowed(device: String, code: int) -> bool:
	if code in RESERVED[device]:
		return false
	if device == "teclado":
		return code > 0 and OS.get_keycode_string(code as Key) != ""
	if code >= AXIS:
		var axis := (code - AXIS) >> 1
		return axis < AXIS_NAMES.size() and AXIS_NAMES[axis][(code - AXIS) & 1] != ""
	return BUTTON_NAMES.has(code)


# Asigna y guarda. Si el código era de otra acción que se queda sin ninguno, recibe
# el que se libera. Devuelve esa otra acción, o "" si no había conflicto.
func assign(device: String, action: String, code: int) -> String:
	if not allowed(device, code):
		return ""
	var map: Dictionary = maps[device]
	var freed: int = map[action][0]
	var other := action_of(device, code)
	map[action] = [code]
	if other == action:
		other = ""
	if other:
		map[other].erase(code)
		if map[other].is_empty():
			map[other].append(freed)
	save()
	return other


func action_of(device: String, code: int) -> String:
	for action in ACTIONS:
		if code in maps[device][action]:
			return action
	return ""


# Código del eje en el sentido en que se mueve.
static func axis_code(axis: int, value: float) -> int:
	return AXIS + axis * 2 + int(value < 0.0)


# Recorrido útil del eje, de 0 a 1. Los gatillos tienen menos zona muerta.
static func axis_strength(code: int, axes: Dictionary) -> float:
	var axis := (code - AXIS) >> 1
	var value: float = axes.get(axis, 0.0) * (-1.0 if (code - AXIS) & 1 else 1.0)
	var dead := 0.05 if axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT] else 0.2
	return clampf((value - dead) / (1.0 - dead), 0.0, 1.0)


func pressed(action: String, keys: Dictionary, buttons: Dictionary) -> bool:
	return maps.teclado[action].any(func(code): return keys.has(code)) \
		or maps.mando[action].any(func(code): return buttons.has(code))


func analog(action: String, axes: Dictionary) -> float:
	var strength := 0.0
	for code in maps.mando[action]:
		if code >= AXIS:
			strength = maxf(strength, axis_strength(code, axes))
	return strength


static func code_name(device: String, code: int) -> String:
	if device == "teclado":
		return KEY_NAMES.get(code, OS.get_keycode_string(code as Key).to_upper().replace("KP ", "NUM "))
	if code >= AXIS:
		return AXIS_NAMES[(code - AXIS) >> 1][(code - AXIS) & 1]
	return BUTTON_NAMES[code]


func label(action: String, pad: bool) -> String:
	var device: String = DEVICES[int(pad)]
	return code_name(device, maps[device][action][0])


# Los dos sentidos de giro juntos: "A / D", o "STICK" si son del mismo eje.
func steer_label(pad: bool) -> String:
	if pad:
		var left: int = maps.mando.left[0]
		var right: int = maps.mando.right[0]
		if left >= AXIS and right >= AXIS and (left - AXIS) >> 1 == (right - AXIS) >> 1:
			return "STICK" if (left - AXIS) >> 1 < 2 else "STICK 2"
	return label("left", pad) + " / " + label("right", pad)
