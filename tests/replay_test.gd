extends "res://tests/harness.gd"
const Race = preload("res://race.gd")
const Ai = preload("res://ai.gd")
const Sim = preload("res://tests/bench/race_sim.gd")
const Replay = preload("res://tests/replay/replay.gd")
const PEER := 7


# Trazada de la IA más bloqueo manual. El puesto 0 reacciona antes que el remoto.
func pilot(race, slot: int) -> Dictionary:
	var me: Dictionary = race.racers[slot]
	var lead := 0.0
	for racer in race.racers:
		lead = maxf(lead, racer.distance)
	var order: Dictionary = race._ai(slot, lead)
	order.block = not me.incoming.is_empty() and me.block_cd == 0.0 \
		and me.incoming.remaining < (0.35 if slot == 0 else 0.1)
	return order


# Pasa por bytes, como un archivo o la red, y no comparte referencias con el original.
func copy(recording: Dictionary) -> Dictionary:
	return bytes_to_var(var_to_bytes(recording))


# Primer bloqueo que gastó la recarga, sin contar el escudo propio de Brasa.
func manual_block(recording: Dictionary, slot: int) -> int:
	for event in recording.events:
		if event.kind == "block" and event.target == slot \
				and recording.orders[event.tick][slot].block:
			var racer: Dictionary = Replay.state_at(recording, event.tick).racers[slot]
			if racer.block_cd == Race.BLOCK_COOLDOWN:
				return event.tick
	return -1


func run() -> void:
	var pilots := {0: pilot, PEER: pilot}
	var recordings := []
	for level in [Ai.EASY, Ai.NORMAL, Ai.HARD]:
		var recording := Replay.record(Sim.grid(level * 5), level, 20 + level, pilots)
		recordings.append(recording)
		check_same(recording, "nivel %d" % level)
	check_defense(recordings[Ai.HARD])
	check_altered_orders(recordings[Ai.HARD])
	check_altered_setup(recordings[Ai.HARD])
	check_fields(recordings[Ai.HARD])
	check_truncated(recordings[Ai.EASY])


func check_same(recording: Dictionary, label: String) -> void:
	var report := Replay.replay(copy(recording))
	check(not report.truncated, label + ": grabación completa")
	check(report.order_tick == -1, label + ": mismas órdenes")
	check(report.state_tick == -1, label + ": mismo estado en todos los pasos, difiere en %d" % report.state_tick)
	check(report.snapshots > 10 and report.snapshot.is_empty(),
		label + ": instantáneas intermedias iguales, difieren %s" % [report.snapshot])
	check(report.result == recording.result, label + ": misma clasificación y tiempos")
	check(recording.result.map(func(r): return r.rank) == range(1, 13), label + ": clasificación completa")
	check(recording.result.all(func(r): return r.time > 0.0), label + ": todos terminan")


# La grabación debe ejercitar la defensa; si no, repetirla no probaría nada de ella.
func check_defense(recording: Dictionary) -> void:
	for kind in ["attack", "block", "dodge", "hit", "evolve", "dash"]:
		check(recording.events.any(func(e): return e.kind == kind), "la grabación incluye " + kind)
	for slot in [0, PEER]:
		var tick := manual_block(recording, slot)
		check(tick > 0, "el puesto %d bloquea a mano" % slot)
		if tick < 1:
			continue
		var before: Dictionary = Replay.state_at(copy(recording), tick - 1).racers[slot]
		var after: Dictionary = Replay.state_at(copy(recording), tick).racers[slot]
		check(before.incoming.has_all(["source", "lane", "remaining"]) and before.block_cd == 0.0,
			"la repetición reproduce el aviso previo")
		check(after.incoming.is_empty() and after.block_cd == Race.BLOCK_COOLDOWN,
			"la repetición reproduce el bloqueo y su recarga")


func check_altered_orders(recording: Dictionary) -> void:
	for slot in [0, PEER]:
		var tick := manual_block(recording, slot)
		if tick < 1:
			continue
		var altered := copy(recording)
		altered.orders[tick][slot].block = false
		var report := Replay.replay(altered, true)
		check(report.order_tick == tick and report.state_tick == tick,
			"quitar un bloqueo del puesto %d se detecta en su paso" % slot)
		var fields := Replay.changes(Replay.state_at(recording, tick), Replay.state_at(altered, tick))
		check(fields.has("racers/%d/block_cd" % slot), "la diferencia señala block_cd")
		check(fields.any(func(f): return f.begins_with("racers/%d/incoming" % slot)),
			"la diferencia señala incoming")

	var middle: int = recording.orders.size() / 2
	# Al terminar un impulso, la velocidad baja incluso con el acelerador pisado.
	# Usar un paso de crucero para que soltarlo tenga un efecto observable.
	for offset in range(0, 600, 20):
		var candidate := middle + offset
		var me: Dictionary = Replay.state_at(recording, candidate - 1).racers[0]
		if me.boost == 0.0 and me.stun == 0.0 and me.speed == 25.0 and not recording.orders[candidate][0].dash:
			middle = candidate
			break
	var slowed := copy(recording)
	slowed.orders[middle][0].throttle = 0.0
	var late := Replay.replay(slowed)
	check(late.order_tick == middle and late.state_tick == middle, "soltar el acelerador un paso se detecta")
	check(late.result != recording.result, "soltar el acelerador un paso cambia el resultado final")

	# La clasificación final no basta: un giro de un solo paso puede dejarla igual.
	var steered := copy(recording)
	steered.orders[middle][0].steer = -1.0 if recording.orders[middle][0].steer > 0.0 else 1.0
	var changed := Replay.replay(steered)
	check(changed.order_tick == middle and changed.state_tick == middle, "un giro alterado se detecta en su paso")
	check(not changed.snapshot.is_empty(), "el giro alterado llega a una instantánea posterior")

	# Bloquear sin aviso no cambia la carrera, pero la orden ya no es la grabada.
	var inert := copy(recording)
	inert.orders[0][0].block = true
	var untouched := Replay.replay(inert)
	check(untouched.order_tick == 0, "se detecta una orden alterada sin efecto")
	check(untouched.state_tick == -1 and untouched.result == recording.result,
		"bloquear sin aviso no altera el estado")


func check_altered_setup(recording: Dictionary) -> void:
	for change in [["seed", recording.seed + 1], ["level", Ai.EASY], ["grid", Sim.grid(1)]]:
		var altered := copy(recording)
		altered[change[0]] = change[1]
		var report := Replay.replay(altered, true)
		check(report.order_tick == -1 and report.state_tick != -1, "se detecta otro valor de " + change[0])


# Una variación mínima en cualquier campo de la defensa cambia la huella del estado.
func check_fields(recording: Dictionary) -> void:
	var tick := manual_block(recording, 0)
	if tick < 1:
		return
	var original := Replay.state_at(recording, tick - 1)
	for field in ["block_cd", "incoming/source", "incoming/lane", "incoming/remaining"]:
		var altered := original.duplicate(true)
		var target: Dictionary = altered.racers[0]
		var key: String = field.get_file()
		if field.begins_with("incoming/"):
			target = target.incoming
		target[key] += 1 if key == "source" else 1e-9
		check(Replay.digest(altered) != Replay.digest(original), "la huella cubre " + field)
		check(Replay.changes(original, altered) == ["racers/0/" + field], "la diferencia localiza " + field)


func check_truncated(recording: Dictionary) -> void:
	for lists in [["orders"], ["order_hashes"], ["state_hashes"], ["orders", "order_hashes", "state_hashes"]]:
		var cut := copy(recording)
		for list in lists:
			cut[list].resize(300)
		var report := Replay.replay(cut)
		check(report.truncated, "se detecta el corte de %s" % [lists])
		check(report.state_tick == -1 and report.result != recording.result, "el tramo restante coincide, pero no termina")
	var last := copy(recording)
	last.orders.pop_back()
	check(Replay.replay(last, true).truncated, "se detecta la falta del último paso")
