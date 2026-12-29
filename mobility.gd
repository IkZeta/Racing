extends RefCounted
# Pilotaje vertical del vuelo y la excavación. Funciones puras y deterministas.
# vertical es positiva hacia arriba en los dos modos. Bajo tierra height es 0.

const GRAVITY := 23.0
const DEADZONE := 0.1
const EPSILON := 0.000001

const AIR_LIMIT := [0.0, 6.0, 9.0]
const HOVER := [0.0, 1.45, 2.1]
const CLIMB := [0.0, 8.0, 10.0]
const DIVE := 9.0
const GLIDE := 0.8
const TOUCHDOWN := 1.5
const AIR_BRAKE := 10.0

const DIG_LIMIT := [0.0, 2.0, 3.5]
const TUNNEL := 0.8
const SINK := 7.0
const RISE := 9.0
const DIG_BRAKE := 15.0
const RESPONSE := 45.0
const EXIT_HOP := 3.0
const LOOKAHEAD := 0.3

const LENGTH := 800.0
const BLEND := 12.0
# Costa, cerezos, roca y volcán. Los tramos coinciden con track.zone_at().
const COAST_DEPTH := 2.4
const BORDERS := [[200.0, 3.5], [380.0, 1.8], [560.0, 1.4], [720.0, COAST_DEPTH]]


# Sustituye a la gravedad durante un tick. axis: +1 sube, -1 baja, 0 planea o mantiene.
static func pilot(r: Dictionary, mode: String, axis: float, dt: float) -> void:
	if dt <= 0.0:
		return
	axis = clampf(axis, -1.0, 1.0)
	if absf(axis) < DEADZONE:
		axis = 0.0
	if mode == "dig" and r.height == 0.0 and (r.depth > 0.0 or r.vertical <= 0.0):
		_dig(r, axis, dt)
	elif mode == "air" and r.travel_left > EPSILON:
		_fly(r, axis, dt)
	else:
		# Un salto suspende la excavación hasta volver a tocar el suelo.
		_fall(r, dt)


# Velocidad lateral en m/s. Bajo tierra se gira peor cuanto más hondo.
static func lateral(mode: String, r: Dictionary) -> float:
	match mode:
		"air":
			return 17.0 if r.stage == 2 else 14.0
		"dig":
			return lerpf(14.0, 11.0, clampf(r.depth / DIG_LIMIT[2], 0.0, 1.0))
	return 9.0


# Profundidad que admite el terreno, con transición gradual entre tramos.
# Siempre supera la profundidad mínima del túnel, así que se puede excavar en toda la vuelta.
static func terrain_limit(distance: float) -> float:
	var s := fposmod(distance, LENGTH)
	var limit := COAST_DEPTH
	for border in BORDERS:
		limit = lerpf(limit, border[1], smoothstep(border[0] - BLEND, border[0] + BLEND, s))
	return limit


static func _fall(r: Dictionary, dt: float) -> void:
	r.vertical -= GRAVITY * dt
	r.height = maxf(0.0, r.height + r.vertical * dt)
	if r.height == 0.0:
		r.vertical = 0.0


static func _fly(r: Dictionary, axis: float, dt: float) -> void:
	var limit: float = AIR_LIMIT[r.stage]
	var hover: float = HOVER[r.stage]
	var goal := 0.0
	if r.height > limit:
		goal = -_approach(r.height - limit, DIVE, AIR_BRAKE, dt)
	elif axis > 0.0:
		goal = _approach(limit - r.height, CLIMB[r.stage] * axis, AIR_BRAKE, dt)
	elif axis < 0.0:
		goal = axis * minf(DIVE, maxf(TOUCHDOWN, sqrt(2.0 * AIR_BRAKE * r.height)))
	elif r.height < hover:
		goal = _approach(hover - r.height, CLIMB[r.stage], AIR_BRAKE, dt)
	else:
		goal = -_approach(r.height - hover, GLIDE, AIR_BRAKE, dt)
	# Sin frenar, el impulso de un salto se pierde al ritmo de la gravedad.
	var response := GRAVITY if goal < r.vertical and axis >= 0.0 else RESPONSE
	r.vertical = move_toward(r.vertical, goal, response * dt)
	var ceiling := maxf(limit, r.height)
	r.height += r.vertical * dt
	if r.height >= ceiling and r.vertical > 0.0:
		r.height = ceiling
		r.vertical = 0.0
	elif r.height <= 0.0:
		r.height = 0.0
		r.vertical = 0.0
		if axis < 0.0:
			r.travel_left = 0.0


static func _dig(r: Dictionary, axis: float, dt: float) -> void:
	# Al agotarse el tiempo sube solo. Acelerando hacia abajo se pierden hasta 3,5 ticks
	# de margen en uno, y el término final evita que la orden oscile durante la subida.
	if r.travel_left <= _time_to_surface(r) + 4.0 * dt + 0.1 * clampf(r.vertical / RISE, 0.0, 1.0):
		axis = 1.0
	var limit := minf(DIG_LIMIT[r.stage], minf(terrain_limit(r.distance),
		terrain_limit(r.distance + r.speed * LOOKAHEAD)))
	var goal := 0.0
	if axis > 0.0:
		goal = RISE * axis
	elif axis < 0.0:
		goal = -_approach(limit - r.depth, -SINK * axis, DIG_BRAKE, dt)
	elif r.depth < TUNNEL:
		goal = -_approach(TUNNEL - r.depth, SINK, DIG_BRAKE, dt)
	if r.depth > limit:
		goal = maxf(goal, minf(RISE, (r.depth - limit) * 8.0))
	r.vertical = move_toward(r.vertical, goal, RESPONSE * dt)
	var bottom := maxf(limit, r.depth)
	r.depth -= r.vertical * dt
	if r.depth >= bottom and r.vertical < 0.0:
		r.depth = bottom
		r.vertical = 0.0
	elif r.depth <= 0.0:
		r.depth = 0.0
		if r.vertical > 0.0:
			r.vertical = EXIT_HOP
			r.travel_left = 0.0


# Cota superior del tiempo de salida, contando el cambio de sentido.
static func _time_to_surface(r: Dictionary) -> float:
	var v: float = minf(r.vertical, RISE)
	var covered := (RISE * RISE - v * v) / (2.0 * RESPONSE)
	return maxf(0.0, (RISE - v) / RESPONSE + (r.depth - covered) / RISE)


# Velocidad máxima que permite detenerse en el hueco restante sin pasarse.
static func _approach(gap: float, top: float, brake: float, dt: float) -> float:
	gap = maxf(gap, 0.0)
	return minf(top, minf(sqrt(2.0 * brake * gap), gap / dt))
