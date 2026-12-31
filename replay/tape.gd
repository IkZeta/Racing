extends RefCounted
# Grabación de una carrera: estado de partida y órdenes externas de cada tick.
# La IA no se guarda, se recalcula. Una huella cada CHECK_EVERY ticks permite avisar
# si las reglas o la IA han cambiado desde que se grabó.
const Sim = preload("res://world/sim.gd")
const Species = preload("res://species.gd")
# Las pruebas usan otra carpeta.
# Repetición que debe abrir el reproductor. Vacío para la más reciente.
static var asked := ""
static var folder := "user://repeticiones-copa14"
const EXTENSION := "rafaga"
const VERSION := 4
const MAX_TICKS := 108000
const MAX_FILE := 4 << 20
const CHECK_EVERY := 300
# Giro y acelerador exactos (8 + 8 bytes) y las acciones en un byte.
const BYTES := 17
const ABSENT := 0x80
const HASH := 32

var first := {}
var ticks := 0
var slots := {} # puesto -> órdenes seguidas, BYTES por tick
var checks := PackedByteArray()


static func begin(race) -> RefCounted:
	var tape = new()
	tape.first = race.snapshot()
	return tape


# Llamar después de cada tick con las órdenes que se le dieron a la carrera.
# Devuelve false si no cabe más: la grabación se queda como está.
func add(race, orders: Dictionary) -> bool:
	if ticks >= MAX_TICKS:
		return false
	for slot in orders:
		if not slots.has(slot):
			var empty := PackedByteArray()
			empty.resize(ticks * BYTES)
			for i in ticks:
				empty[i * BYTES + 16] = ABSENT
			slots[slot] = empty
	for slot in slots:
		slots[slot].append_array(_encode(orders[slot]) if orders.has(slot) else _missing())
	ticks += 1
	if ticks % CHECK_EVERY == 0:
		checks.append_array(digest(race))
	return true


func orders_at(tick: int) -> Dictionary:
	var orders := {}
	if tick >= ticks:
		return orders
	for slot in slots:
		var bytes: PackedByteArray = slots[slot]
		var at := tick * BYTES
		var actions := bytes[at + 16]
		if actions & ABSENT:
			continue
		var order := {"steer": bytes.decode_double(at), "throttle": bytes.decode_double(at + 8)}
		for i in Species.ACTIONS.size():
			order[Species.ACTIONS[i]] = bool(actions & (1 << i))
		orders[slot] = order
	return orders


# Huella grabada al terminar ese número de ticks. Vacía si no había una.
func check_at(count: int) -> PackedByteArray:
	if count == 0 or count % CHECK_EVERY != 0 or count > ticks:
		return PackedByteArray()
	var at := (int(count / float(CHECK_EVERY)) - 1) * HASH
	return checks.slice(at, at + HASH)


static func digest(race) -> PackedByteArray:
	return _sha(var_to_bytes(race.snapshot()))


func to_bytes() -> PackedByteArray:
	var packed := {}
	for slot in slots:
		packed[slot] = slots[slot].compress(FileAccess.COMPRESSION_ZSTD)
	var body := var_to_bytes({"version": VERSION, "first": first, "ticks": ticks,
		"slots": packed, "checks": checks})
	return _sha(body) + body


# null si los datos están dañados o no son una grabación de esta versión.
static func from_bytes(bytes: PackedByteArray) -> RefCounted:
	if bytes.size() <= HASH or bytes.size() > MAX_FILE or _sha(bytes.slice(HASH)) != bytes.slice(0, HASH):
		return null
	var data: Variant = bytes_to_var(bytes.slice(HASH))
	if not data is Dictionary or data.get("version") != VERSION or not data.get("ticks") is int \
			or data.ticks < 1 or data.ticks > MAX_TICKS or not data.get("slots") is Dictionary \
			or not data.get("checks") is PackedByteArray \
			or data.checks.size() != int(data.ticks / float(CHECK_EVERY)) * HASH \
			or not Sim.new().restore(data.get("first")):
		return null
	var tape = new()
	tape.first = data.first
	tape.ticks = data.ticks
	tape.checks = data.checks
	for slot in data.slots:
		if not slot is int or slot < 0 or slot >= data.first.racers.size() \
				or not data.slots[slot] is PackedByteArray or data.slots[slot].is_empty():
			return null
		var orders: PackedByteArray = data.slots[slot].decompress(data.ticks * BYTES, FileAccess.COMPRESSION_ZSTD)
		if orders.size() != data.ticks * BYTES:
			return null
		tape.slots[slot] = orders
	return tape


# Escribe aparte y renombra para no dejar un archivo a medias. Devuelve la ruta o "".
func save(where: String) -> String:
	DirAccess.make_dir_recursive_absolute(where)
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var base := where.path_join(stamp)
	var path := "%s.%s" % [base, EXTENSION]
	var copy := 2
	while FileAccess.file_exists(path):
		path = "%s_%d.%s" % [base, copy, EXTENSION]
		copy += 1
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		push_warning("No se puede guardar la repetición en %s" % where)
		return ""
	var stored := file.store_buffer(to_bytes())
	file.close()
	if not stored or DirAccess.rename_absolute(path + ".tmp", path) != OK:
		push_warning("No se puede guardar la repetición en %s" % path)
		return ""
	return path


static func read(path: String) -> RefCounted:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_FILE:
		return null
	return from_bytes(file.get_buffer(file.get_length()))


# Rutas guardadas, de la más antigua a la más reciente.
static func saved(where: String) -> PackedStringArray:
	var paths := PackedStringArray()
	if DirAccess.dir_exists_absolute(where):
		for entry in DirAccess.get_files_at(where):
			if entry.get_extension() == EXTENSION:
				paths.append(where.path_join(entry))
	paths.sort()
	return paths


static func _encode(raw: Variant) -> PackedByteArray:
	var order := Species.clean_order(raw)
	var bytes := PackedByteArray()
	bytes.resize(BYTES)
	bytes.encode_double(0, order.steer)
	bytes.encode_double(8, order.throttle)
	for i in Species.ACTIONS.size():
		if order.get(Species.ACTIONS[i], false):
			bytes[16] |= 1 << i
	return bytes


static func _missing() -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(BYTES)
	bytes[16] = ABSENT
	return bytes


static func _sha(bytes: PackedByteArray) -> PackedByteArray:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(bytes)
	return context.finish()
