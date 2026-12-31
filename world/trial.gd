extends RefCounted
# Contrarreloj de la isla: un corredor sin rivales y el fantasma de su mejor carrera.
# Se guardan las órdenes de cada paso. Al cargarlas se simulan enteras y solo valen si
# repiten el tiempo guardado, así que un archivo dañado o de otras reglas se descarta.
const Sim = preload("res://world/sim.gd")
const Sheet = preload("res://world/sheet.gd")
const Species = preload("res://species.gd")
const VERSION := 4
const MAX_TICKS := 108000
const BYTES := Species.ORDER_BYTES

# Las pruebas usan otra carpeta para no tocar los récords del jugador.
static var folder := "user://contrarreloj-copa14"
var ghost = null
var record := {}
var new_record := false
var previous := 0.0
var _cache := {}
var _shown := {}
# La marca es la mejor, pero no se ha podido escribir.
var unsaved := false
var _orders := PackedByteArray()
var _character := 0
var _reach := 0.0


func path(character: int) -> String:
	return folder.path_join("%d.bin" % character)


# Mejor carrera de un personaje: time, sectors, orders y reach. Vacío si no hay.
func best(character: int) -> Dictionary:
	if not _cache.has(character):
		_cache[character] = _load(character)
	return _cache[character]


# Tiempo guardado sin comprobarlo, para enseñarlo en el menú sin simular nada. 0 si no hay.
func peek(character: int) -> float:
	if not _shown.has(character):
		var data := _read(character)
		_shown[character] = data.get("time", 0.0)
	return _shown[character]


func start(character: int) -> RefCounted:
	_character = character
	_orders.clear()
	_reach = 0.0
	new_record = false
	unsaved = false
	record = best(character)
	previous = record.get("time", 0.0)
	ghost = Sim.solo(character) if not record.is_empty() else null
	return Sim.solo(character)


func stop() -> void:
	ghost = null
	record = {}


# Orden tal como quedará grabada. Con ella se avanza la carrera, y con follow() el fantasma.
func take(order: Dictionary) -> Dictionary:
	var bytes := Species.encode_order(order)
	_orders.append_array(bytes)
	return Species.decode_order(bytes)


func follow(race) -> void:
	if ghost:
		ghost.step({0: Species.decode_order(record.orders, (race.tick - 1) * BYTES)})
	var me: Dictionary = race.racers[0]
	_reach = maxf(_reach, _progress(me))
	if me.finish > 0.0:
		_finish(me.finish)


# Segundos respecto al fantasma a la misma distancia de la meta. Negativo si se va por delante.
func gap(race) -> float:
	if record.is_empty():
		return 0.0
	return race.elapsed - (record.reach.bsearch(_reach) + 1) * Sim.TICK


# Metros ganados en línea recta hacia la meta.
static func _progress(r: Dictionary) -> float:
	return Sim.Cup.total * Sim.Cup.LAPS - Sim.Cup.remaining(r)


func _finish(time: float) -> void:
	new_record = previous == 0.0 or time < previous
	if not new_record or _orders.size() > MAX_TICKS * BYTES:
		return
	var data := {"version": VERSION, "character": _character, "time": time, "orders": _orders.duplicate(), "checksum": hash(_orders)}
	var checked := _simulate(data)
	if checked.is_empty():
		push_warning("La contrarreloj no se puede repetir y no se guarda")
		return
	# Si no se puede escribir, sigue valiendo la marca del disco.
	unsaved = not _save(data)
	if not unsaved:
		_cache[_character] = checked
		_shown[_character] = time


# Escribe aparte y renombra para no perder el récord anterior si algo falla.
func _save(data: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(folder)
	var target := path(data.character)
	var file := FileAccess.open(target + ".tmp", FileAccess.WRITE)
	if file == null:
		push_warning("No se puede guardar el récord en %s" % folder)
		return false
	var stored := file.store_buffer(var_to_bytes(data))
	file.close()
	if not stored or DirAccess.rename_absolute(target + ".tmp", target) != OK:
		push_warning("No se puede guardar el récord en %s" % target)
		return false
	return true


func _load(character: int) -> Dictionary:
	var data := _read(character)
	return {} if data.is_empty() else _simulate(data)


func _read(character: int) -> Dictionary:
	var bytes := FileAccess.get_file_as_bytes(path(character)) if FileAccess.file_exists(path(character)) else PackedByteArray()
	# Un diccionario serializado empieza por su tipo. Así no se intenta leer cualquier cosa.
	if bytes.size() < 8 or bytes.size() > MAX_TICKS * BYTES + 512 or bytes.decode_u32(0) != TYPE_DICTIONARY:
		return {}
	var data: Variant = bytes_to_var(bytes)
	if not data is Dictionary or data.get("version") != VERSION or data.get("character") != character \
			or not data.get("time") is float or not data.get("orders") is PackedByteArray or data.get("checksum") != hash(data.orders):
		return {}
	return data


static func _simulate(data: Dictionary) -> Dictionary:
	var race = Sim.solo(data.character)
	var sheet := Sheet.new()
	sheet.start(race)
	var me: Dictionary = race.racers[0]
	var reach := PackedFloat32Array()
	var most := 0.0
	for tick in int(data.orders.size() / float(BYTES)):
		race.step({0: Species.decode_order(data.orders, tick * BYTES)})
		sheet.follow(race)
		most = maxf(most, _progress(me))
		reach.append(most)
	if me.finish == 0.0 or me.finish != data.time:
		return {}
	return {"time": me.finish, "sectors": sheet.sectors.map(func(s): return s.time), "orders": data.orders, "reach": reach}
