extends RefCounted
# Avanza y salta por una grabación. prepare() la recorre una vez para guardar una
# instantánea cada KEY_EVERY ticks, medir su duración y comprobar las huellas.
const Race = preload("res://race.gd")
const KEY_EVERY := 120
# Tras la última orden grabada, la IA termina la carrera durante un tiempo limitado.
const TAIL := 12000

var tape
var race
var total := 0
var ready := false
# Primer tick cuya huella no coincide con la grabada, o -1.
var mismatch := -1
var finishes := {} # puesto -> tick de llegada
var _keys := []


func _init(source) -> void:
	tape = source
	race = Race.new()
	race.restore(tape.first)
	_keys.append(race.snapshot())


# Ticks transcurridos desde el inicio de la grabación.
func position() -> int:
	return race.tick - tape.first.tick


func progress() -> float:
	return 1.0 if ready else minf(position() / float(maxi(tape.ticks, 1)), 1.0)


# Trabaja como mucho budget_ms. Devuelve true al terminar. 0 significa sin límite.
func prepare(budget_ms := 0) -> bool:
	var limit := Time.get_ticks_msec() + budget_ms
	while not ready:
		_step()
		var at := position()
		if at % KEY_EVERY == 0:
			_keys.append(race.snapshot())
		var expected: PackedByteArray = tape.check_at(at)
		if mismatch == -1 and not expected.is_empty() and expected != tape.digest(race):
			mismatch = at
		for event in race.events:
			if event.kind == "finish":
				finishes[event.source] = at
		if at >= tape.ticks and (at >= tape.ticks + TAIL or race.racers.all(func(r): return r.finish > 0.0)):
			total = at
			ready = true
			seek(0)
		elif budget_ms and Time.get_ticks_msec() >= limit:
			break
	return ready


# Un tick. false si ya está al final.
func advance() -> bool:
	if position() >= total:
		return false
	_step()
	return true


func orders() -> Dictionary:
	return tape.orders_at(position())


func seek(target: int) -> void:
	target = clampi(target, 0, total)
	var key := mini(int(target / float(KEY_EVERY)), _keys.size() - 1)
	# Hacia delante y cerca, seguir desde aquí cuesta menos que restaurar.
	if position() > target or position() < key * KEY_EVERY:
		race.restore(_keys[key])
	while position() < target:
		_step()
	race.events.clear()


func _step() -> void:
	race.advance_tick(orders())
