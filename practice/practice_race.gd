extends "res://race.gd"
# Reglas normales con los obstáculos del circuito de práctica y sin rivales.
# Añade el muro, que ocupa toda la pista y solo se cruza por debajo.
const FIELD_ROWS := 4
const FIELD_STEP := 10.0
# Cinco rocas por fila: sin huecos entre carriles ni en los bordes.
const ROW := [-4.8, -2.4, 0.0, 2.4, 4.8]
const FIELDS := [228.0, 352.0, 662.0]
const WALLS := [440.0, 562.0, 584.0]
const SURF_ORBS := [Vector2(90, -4.4), Vector2(106, 4.4), Vector2(122, -4.4),
	Vector2(138, 4.4), Vector2(154, -4.4), Vector2(170, 4.4)]
const SURF_ROCKS := [98.0, 130.0, 162.0]
const WIRE_ORBS := [Vector2(728, -3.4), Vector2(752, 3.4), Vector2(776, -3.4)]


func _init(selected: int = 0, level: int = Ai.NORMAL, race_seed: int = 0) -> void:
	super(selected, level, race_seed)
	# Un corredor que ya ha terminado no se mueve ni puede ser objetivo.
	for i in range(1, racers.size()):
		racers[i].finish = TICK
	items.clear()
	for start in FIELDS:
		for row in FIELD_ROWS:
			for lane in ROW:
				_place(start + row * FIELD_STEP, lane, "rock")
	for s in WALLS:
		_place(s, 0.0, "wall")
	for at in SURF_ORBS + WIRE_ORBS:
		_place(at.x, at.y, "orb")
	for s in SURF_ROCKS:
		_place(s, 0.0, "rock")


# Coloca al corredor adulto, parado y con las habilidades listas en la salida del reto.
func prepare(challenge: Dictionary) -> void:
	racers[0].merge({"stage": 2, "evolved": true, "distance": challenge.start, "lane": 0.0}, true)


func _cross_items(i: int, before: float) -> void:
	super(i, before)
	var r: Dictionary = racers[i]
	var lap := floorf(before / LENGTH) * LENGTH
	for s in WALLS:
		if lap + s > before and lap + s <= r.distance and travel_mode(r) != "dig":
			_hit(i, i, 0.55)
