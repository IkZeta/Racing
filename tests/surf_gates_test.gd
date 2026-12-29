extends "res://tests/harness.gd"
# Puertas de surf: cada orbe de la bahía da un impulso breve solo a quien surfea.

const Race = preload("res://race.gd")
const GO := {"throttle": 1.0}


# Un único corredor a unos centímetros de la marca. Los rivales quedan retirados.
func setup(character: int, at: Vector2, state := {}) -> RefCounted:
	var sim = Race.new(character)
	for i in range(1, sim.racers.size()):
		sim.racers[i].finish = Race.TICK
	sim.racers[0].merge({"stage": 2, "speed": 24.0, "distance": at.x - 0.1, "lane": at.y}, true)
	sim.racers[0].merge(state, true)
	return sim


func pickups(sim: RefCounted) -> int:
	return sim.events.count({"kind": "pickup", "source": 0, "target": 0})


func run() -> void:
	check_boost()
	check_width()
	check_once()
	check_laps()
	check_other_modes()
	check_other_orbs()
	check_replay()


func check_boost() -> void:
	for at in Race.BAY_ORBS:
		for stage in [1, 2]:
			var sim = setup(2, at, {"stage": stage, "energy": 40.0})
			var me: Dictionary = sim.racers[0]
			sim.advance_tick({0: GO})
			check(Race.travel_mode(me) == "water", "surfea en la puerta")
			check(is_equal_approx(me.boost, 0.8), "%s/%d: impulso de 0,8 s" % [at, stage])
			check(sim.events == [{"kind": "pickup", "source": 0, "target": 0}], "un solo evento pickup normal")
			check(is_equal_approx(me.energy, 40.0 if stage == 2 else 55.0 + 2.7 * Race.TICK), "conserva la recarga de energía")
	for previous in [0.3, 2.0]:
		var sim = setup(2, Race.BAY_ORBS[0], {"boost": previous})
		sim.advance_tick({0: GO})
		check(is_equal_approx(sim.racers[0].boost, maxf(0.8, previous - Race.TICK)), "no recorta ni suma el impulso previo")
	# El impulso se nota en el avance frente a pasar por fuera de la puerta.
	var inside = setup(2, Race.BAY_ORBS[1])
	var outside = setup(2, Race.BAY_ORBS[1] + Vector2(0, 4))
	for tick in 40:
		inside.advance_tick({0: GO})
		outside.advance_tick({0: GO})
	check(inside.racers[0].distance > outside.racers[0].distance + 0.5, "la puerta acelera")


func check_width() -> void:
	for at in Race.BAY_ORBS:
		for offset in [-3.7, -3.5, 3.5, 3.7]:
			var sim = setup(2, at + Vector2(0, offset))
			sim.advance_tick({0: GO})
			var hit: bool = absf(offset) < 3.6
			check(pickups(sim) == int(hit) and (sim.racers[0].boost > 0.0) == hit, "%s: margen lateral %.1f" % [at, offset])
			check((sim.snapshot().taken.max() > 0) == hit, "un fallo no marca la puerta")


func check_once() -> void:
	var sim = setup(2, Race.BAY_ORBS[0])
	var me: Dictionary = sim.racers[0]
	sim.advance_tick({0: GO})
	me.merge({"distance": Race.BAY_ORBS[0].x - 0.1, "boost": 0.0}, true)
	sim.advance_tick({0: GO})
	check(me.distance > Race.BAY_ORBS[0].x and me.boost == 0.0 and pickups(sim) == 0, "sin duplicar en la misma vuelta")


func check_laps() -> void:
	var sim = setup(2, Race.BAY_ORBS[0])
	var me: Dictionary = sim.racers[0]
	for lap in Race.LAPS:
		me.merge({"distance": lap * Race.LENGTH + 97.9, "lane": 10.0, "boost": 0.0}, true)
		sim.advance_tick({0: GO})
		check(is_equal_approx(me.boost, 0.8) and pickups(sim) == 1, "vuelta %d: puerta disponible" % (lap + 1))
		if lap < Race.LAPS - 1:
			# La marca se limpia al cruzar la línea de vuelta en la simulación.
			me.merge({"distance": (lap + 1) * Race.LENGTH - 0.1, "lane": 0.0}, true)
			sim.advance_tick({0: GO})


func check_other_modes() -> void:
	var at: Vector2 = Race.BAY_ORBS[1]
	for row in [
			["nado de otra especie", 0, {}],
			["vuelo", 1, {"travel_left": 1.0, "height": 2.1}],
			["excavación", 4, {"travel_left": 1.0}],
			["salto de especie de agua", 2, {"height": 3.0, "vertical": 2.0}],
			["especie de agua sin evolucionar", 2, {"stage": 0}]]:
		var sim = setup(row[1], at, row[2])
		sim.advance_tick({0: GO})
		check(Race.travel_mode(sim.racers[0]) != "water", row[0] + ": no surfea")
		check(pickups(sim) == 1 and sim.racers[0].boost == 0.0, row[0] + ": recoge sin impulso")
	var stunned = setup(2, at, {"stun": 0.4})
	stunned.advance_tick({0: GO})
	check(stunned.racers[0].boost == 0.0, "aturdido no recibe impulso")


# Los demás orbes no son puertas, ni siquiera con la corriente activa.
func check_other_orbs() -> void:
	var tested := 0
	for item in Race.new().items:
		var at := Vector2(item.s, item.lane)
		if item.kind != "orb" or at in Race.BAY_ORBS:
			continue
		var sim = setup(2, at, {"travel_left": 1.0})
		sim.advance_tick({0: GO})
		check(Race.travel_mode(sim.racers[0]) == "water" and pickups(sim) == 1, "%s: orbe recogido" % at)
		check(sim.racers[0].boost == 0.0, "%s: orbe normal sin impulso" % at)
		tested += 1
	check(tested == 18, "todos los orbes normales")


# Restaurar antes, entre puertas y con el impulso activo da la misma carrera.
func check_replay() -> void:
	var start = setup(2, Vector2(90, 10))
	var orders := []
	var sim = Race.new()
	check(sim.restore(start.snapshot()), "restaurar antes de la bahía")
	var copies := []
	var gates := 0
	for tick in 180:
		var me: Dictionary = sim.racers[0]
		var target: float = 10.0 if me.distance < 98.0 else 16.0 if me.distance < 123.0 else 12.0
		var order := {"throttle": 1.0, "steer": clampf(target - me.lane, -1.0, 1.0)}
		orders.append(order)
		sim.advance_tick({0: order})
		for copy in copies:
			copy.advance_tick({0: order})
		var crossed := pickups(sim)
		gates += crossed
		if crossed > 0:
			check(me.boost >= 0.8, "impulso en recorrido continuo")
			var copy = Race.new()
			check(copy.restore(sim.snapshot()), "restaurar con impulso y puerta marcada")
			copies.append(copy)
	check(gates == 3, "tres puertas seguidas (%d)" % gates)
	for order in orders:
		start.advance_tick({0: order})
	for copy in copies + [start]:
		check(var_to_bytes(copy.snapshot()) == var_to_bytes(sim.snapshot()), "repetición idéntica")
