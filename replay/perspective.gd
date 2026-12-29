extends "res://race.gd"
# La misma carrera vista desde otro puesto. main.gd, su cámara y sus efectos siguen
# siempre al puesto 0, así que aquí se giran corredores, objetos y eventos para que el
# puesto elegido sea el 0. No simula nada: copia el estado de la carrera original.

var hero := 0
# Quien use main.gd pone aquí cómo se avanza la carrera original.
var pull := Callable()
var _before := []


# Puesto original que ocupa el lugar i en esta vista, y al revés.
func original(i: int) -> int:
	return (i + hero) % racers.size()


func seen(slot: int) -> int:
	return posmod(slot - hero, racers.size())


func step(dt: float, command: Dictionary, _peers: Dictionary = {}, _slot: int = 0) -> void:
	events.clear()
	if pull.is_valid():
		pull.call(dt, command)


# Guarda las posiciones actuales para poder mostrar un punto intermedio entre dos ticks.
func remember(race) -> void:
	_before = race.racers.map(func(r): return [r.distance, r.lane, r.height, r.get("heading", 0.0)])


func forget() -> void:
	_before = []


# blend va de 0 (tick anterior, el guardado con remember) a 1 (tick actual).
# Los diccionarios de racers se conservan entre copias, porque main.gd guarda referencias.
func copy(race, blend := 1.0) -> void:
	tick = race.tick
	free = race.free
	elapsed = race.elapsed
	difficulty = race.difficulty
	rng_seed = race.rng_seed
	for i in racers.size():
		var slot := original(i)
		var r: Dictionary = racers[i]
		r.merge(race.racers[slot], true)
		if not free:
			# La vista pudo mostrar antes una carrera con rumbo.
			r.erase("heading")
		if not r.incoming.is_empty():
			r.incoming = r.incoming.merged({"source": seen(r.incoming.source)}, true)
		if blend < 1.0 and not _before.is_empty():
			var old: Array = _before[slot]
			r.distance = lerpf(old[0], r.distance, blend)
			r.lane = lerpf(old[1], r.lane, blend)
			r.height = lerpf(old[2], r.height, blend)
			if free:
				r.heading = lerp_angle(old[3], r.heading, blend)
	var count := racers.size()
	for i in items.size():
		var bits: int = race.items[i].taken
		items[i].taken = ((bits >> hero) | (bits << (count - hero))) & ((1 << count) - 1)
	events = race.events.map(func(e): return {"kind": e.kind, "source": seen(e.source), "target": seen(e.target)})
