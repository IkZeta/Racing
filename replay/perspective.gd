extends "res://world/sim.gd"
# La misma carrera vista desde otro puesto. world.gd, su cámara y sus efectos siguen
# siempre al puesto 0, así que aquí se giran corredores y eventos para que el elegido
# sea el 0. No simula nada: copia el estado de la carrera original.
var hero := 0
# Quien use world.gd pone aquí cómo se avanza la carrera original.
var pull := Callable()
var _before := []


# Puesto original que ocupa el lugar i en esta vista, y al revés.
func original(i: int) -> int:
	return (i + hero) % racers.size()


func seen(slot: int) -> int:
	return posmod(slot - hero, racers.size())


func step(orders: Dictionary = {}) -> void:
	events.clear()
	if pull.is_valid():
		pull.call(orders.get(0, {}))


# Guarda las posiciones actuales para poder mostrar un punto intermedio entre dos pasos.
func remember(race) -> void:
	_before = race.racers.map(func(r): return [r.pos, r.y, r.heading])


func forget() -> void:
	_before = []


# blend va de 0 (paso anterior, el guardado con remember) a 1 (paso actual).
func copy(race, blend := 1.0) -> void:
	tick = race.tick
	elapsed = race.elapsed
	difficulty = race.difficulty
	rng_seed = race.rng_seed
	for i in racers.size():
		var slot := original(i)
		var r: Dictionary = racers[i]
		r.merge(race.racers[slot], true)
		if not r.incoming.is_empty():
			r.incoming = r.incoming.merged({"source": seen(r.incoming.source)}, true)
		if blend < 1.0 and not _before.is_empty():
			var old: Array = _before[slot]
			r.pos = old[0].lerp(r.pos, blend)
			r.y = lerpf(old[1], r.y, blend)
			r.heading = lerp_angle(old[2], r.heading, blend)
	events = race.events.map(mirror)


func mirror(event: Dictionary) -> Dictionary:
	return event.merged({"source": seen(event.source), "target": seen(event.target)}, true)
