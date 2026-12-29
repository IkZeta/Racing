extends RefCounted
# Navegación libre en dos dimensiones. Funciones puras y deterministas, sin conocer la carrera.
# heading es el rumbo respecto a la pista: 0 sigue el recorrido, positivo gira a la derecha y
# ±PI va en sentido contrario. El avance sale del rumbo y de la velocidad, nunca del eje.
# distance y lane siguen siendo la posición: metros de recorrido y separación del centro.
# Uso, campos y límites: navigation.md

const LENGTH := 800.0
const GATES := 8
const GATE_STEP := LENGTH / GATES
# Giro en rad/s: una parte fija y otra según la agilidad lateral de cada modo, en m/s.
const TURN_BASE := 0.55
const TURN_GRIP := 0.13
# Parado gira más. A FAST o más queda solo TURN_FAST del giro.
const TURN_FAST := 0.8
const FAST := 32.0
# La horquilla del metro 610 tiene 20 m de radio. Este mínimo evita cortar por su centro.
const MIN_SCALE := 0.35
# Rozar un borde endereza y resta velocidad según el ángulo del choque.
const SCRAPE_TURN := 3.0
const SCRAPE_SPEED := 2.5
# Segundos intentando avanzar sin mejorar la marca antes de volver a la pista.
const LOST_LIMIT := 8.0
const PROGRESS := 0.5

static var _bends := PackedFloat64Array()


# Campos que se añaden a cada corredor.
static func fields(distance: float) -> Dictionary:
	return {"heading": 0.0, "gate": floori(distance / GATE_STEP), "best": distance, "lost": 0.0}


# Curvatura horizontal en 1/m, positiva cuando la pista gira a la izquierda. El lado
# derecho (lane > 0) recorre entonces más metros que el centro.
static func bend(distance: float) -> float:
	if _bends.is_empty():
		_bends = _measure()
	var s := fposmod(distance, LENGTH)
	var i := int(s)
	return lerpf(_bends[i % 800], _bends[(i + 1) % 800], s - i)


# Metros reales por cada metro de recorrido en ese carril.
static func scale(distance: float, lane: float) -> float:
	return maxf(MIN_SCALE, 1.0 + bend(distance) * lane)


static func turn_rate(speed: float, grip: float) -> float:
	return (TURN_BASE + TURN_GRIP * grip) * lerpf(1.0, TURN_FAST, clampf(speed / FAST, 0.0, 1.0))


# Gira y devuelve el desplazamiento del tick: x avanza por el recorrido, y cambia de carril.
static func advance(r: Dictionary, steer: float, grip: float, dt: float) -> Vector2:
	var before: float = r.heading
	var yaw := clampf(steer, -1.0, 1.0) * turn_rate(r.speed, grip)
	var along: float = cos(before) * r.speed / scale(r.distance, r.lane)
	# Sin girar se sigue recto en el mundo, así que el rumbo cambia al curvarse la pista.
	r.heading = wrapf(before + (yaw + bend(r.distance) * along) * dt, -PI, PI)
	var middle := before + 0.5 * angle_difference(before, r.heading)
	return Vector2(cos(middle) * r.speed / scale(r.distance, r.lane), sin(middle) * r.speed) * dt


# Llamar cuando un borde ha impedido el cambio de carril. side: 1 a la derecha, -1 a la izquierda.
static func scrape(r: Dictionary, side: float, dt: float) -> void:
	var push := sin(r.heading) * side
	if push <= 0.0:
		return
	r.speed *= maxf(0.0, 1.0 - SCRAPE_SPEED * push * dt)
	var parallel := 0.0 if absf(r.heading) <= PI / 2.0 else PI * signf(r.heading)
	r.heading = wrapf(move_toward(r.heading, parallel, SCRAPE_TURN * push * dt), -PI, PI)


# Puertas y recuperación. Una puerta ocupa todo el ancho y cualquier altura, así que valen
# todas las rutas. Devuelve "gate" al cruzar una nueva, "rescue" al recolocar o "".
static func track_progress(r: Dictionary, trying: bool, dt: float) -> String:
	var gate := floori(r.distance / GATE_STEP)
	if r.distance > r.best:
		if r.distance >= r.best + PROGRESS or gate > r.gate:
			r.lost = 0.0
			r.best = r.distance
		if gate > r.gate:
			r.gate = gate
			return "gate"
	if trying and r.distance < r.best + PROGRESS:
		r.lost += dt
	if r.lost < LOST_LIMIT:
		return ""
	rescue(r)
	return "rescue"


# Vuelve al centro de la carretera. Nunca adelanta: como mucho, a la última puerta cruzada.
static func rescue(r: Dictionary) -> void:
	r.distance = maxf(r.distance, r.gate * GATE_STEP)
	r.lane = 0.0
	r.heading = 0.0
	r.speed = 0.0
	r.lost = 0.0


static func wrong_way(r: Dictionary) -> bool:
	return absf(r.heading) > 0.6 * PI and r.speed > 3.0


# Giro para llegar a un carril siguiendo el recorrido. Lo usa la IA.
static func steer_to(r: Dictionary, lane: float, grip: float) -> float:
	var goal := clampf((lane - r.lane) / (2.0 + r.speed * 0.45), -0.9, 0.9)
	return _toward(r, goal, grip, 6.0)


# Ayuda opcional para el jugador, antes de crear la orden. Sin girar, acompaña la curva y
# mantiene el rumbo elegido. La simulación recibe el resultado como un giro normal.
static func assist(r: Dictionary, steer: float, grip: float) -> float:
	if absf(steer) > 0.05 or absf(r.heading) > 0.7:
		return steer
	return _toward(r, r.heading * 0.98, grip, 6.0)


static func _toward(r: Dictionary, goal: float, grip: float, gain: float) -> float:
	var drift: float = bend(r.distance) * cos(r.heading) * r.speed / scale(r.distance, r.lane)
	var yaw := angle_difference(r.heading, goal) * gain - drift
	return clampf(yaw / turn_rate(r.speed, grip), -1.0, 1.0)


# Valores que puede tener un estado recibido.
static func valid(r: Dictionary, finish: float) -> bool:
	return absf(r.heading) <= PI + 0.000001 and r.best >= r.distance - PROGRESS and r.best <= finish \
		and r.gate == floori(r.best / GATE_STEP) and r.lost >= 0.0 and r.lost <= LOST_LIMIT


# La misma línea central que track.gd, medida por longitud. navigation_test compara las dos.
static func center(turn: float) -> Vector3:
	var a := turn * TAU
	return Vector3(113 * cos(a) + 6 * cos(3 * a) - 2 * cos(5 * a) + 4 * sin(2 * a) - 2 * sin(4 * a),
		4 * (1 - cos(3 * a)) + 2 * (1 - cos(6 * a)) + 3 * sin(a) * sin(a),
		-115 * sin(a) + 7 * (cos(4 * a) - 1) + 6 * sin(3 * a))


static func _measure() -> PackedFloat64Array:
	const FINE := 4000
	var lengths := PackedFloat64Array([0.0])
	var last := center(0.0)
	for i in range(1, FINE + 1):
		var point := center(i / float(FINE))
		lengths.append(lengths[-1] + last.distance_to(point))
		last = point
	var points := []
	var at := 0
	for s in 800:
		var goal := lengths[FINE] * s / 800.0
		while lengths[at + 1] < goal:
			at += 1
		var place := center((at + (goal - lengths[at]) / (lengths[at + 1] - lengths[at])) / FINE)
		points.append(Vector2(place.x, place.z) * 800.0 / lengths[FINE])
	var bends := PackedFloat64Array()
	for s in 800:
		# Ventana de 6 m para que la malla y la simulación no noten los puntos.
		var here: Vector2 = points[s]
		var back: Vector2 = here - points[(s + 797) % 800]
		var front: Vector2 = points[(s + 3) % 800] - here
		# Redondeado para que una diferencia mínima entre plataformas no se acumule.
		bends.append(snappedf(-back.angle_to(front) / 3.0, 0.000001))
	return bends
