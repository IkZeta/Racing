extends "res://tests/harness.gd"
# Navegación libre: geometría, rumbo, bordes, puertas, recuperación y ayudas.
const Nav = preload("res://navigation.gd")
const Track = preload("res://track.gd")
const TICK := 1.0 / 60.0
const GRIP := 9.0
var track = Track.new()


func racer(values := {}) -> Dictionary:
	var r := {"distance": 100.0, "lane": 0.0, "speed": 24.0}
	r.merge(values, true)
	r.merge(Nav.fields(r.distance))
	r.merge(values, true)
	return r


func move(r: Dictionary, steer: float, ticks := 1, edges := Vector2(-INF, INF)) -> void:
	for i in ticks:
		var step := Nav.advance(r, steer, GRIP, TICK)
		r.distance += step.x
		var lane := clampf(r.lane + step.y, edges.x, edges.y)
		if lane != r.lane + step.y:
			Nav.scrape(r, signf(step.y), TICK)
		r.lane = lane


func world(r: Dictionary) -> Vector2:
	var p: Vector3 = track.pos(r.distance, r.lane)
	return Vector2(p.x, p.z)


func check_geometry() -> void:
	var worst := 0.0
	for s in range(0, 800, 5):
		for lane in [-21.0, -5.0, 0.0, 5.0, 23.0]:
			var a: Vector3 = track.pos(s - 1.0, lane)
			var b: Vector3 = track.pos(s + 1.0, lane)
			var real := Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z)) / 2.0
			if Nav.scale(s, lane) > Nav.MIN_SCALE:
				worst = maxf(worst, absf(real - Nav.scale(s, lane)))
	check(worst < 0.05, "la escala coincide con la pista: error máximo %.3f" % worst)
	check(is_equal_approx(Nav.bend(37.5), Nav.bend(1637.5)), "igual en cada vuelta")


# Sin girar se avanza en línea recta en el mundo, no a lo largo de la pista.
func check_straight() -> void:
	for start in [0.0, 130.0, 300.0, 520.0, 700.0]:
		for heading in [0.0, 0.4, -0.5, 2.5, PI]:
			var r := racer({"distance": start + 800.0, "heading": heading, "speed": 20.0})
			var from := world(r)
			move(r, 0.0, 15)
			var half := world(r)
			move(r, 0.0, 15)
			var end := world(r)
			check(absf((half - from).angle_to(end - half)) < 0.03, "recto en %.0f m con rumbo %.1f" % [start, heading])
			check(absf(from.distance_to(end) - 10.0) < 0.7, "recorre lo que marca su velocidad: %.2f m" % from.distance_to(end))


func check_free() -> void:
	var r := racer()
	move(r, 1.0, 20)
	check(r.lane > 0.5 and r.heading > 0.2, "gira a la derecha")
	r = racer({"speed": 0.0})
	move(r, 1.0, 120)
	check(is_equal_approx(r.distance, 100.0) and r.lane == 0.0, "sin velocidad no avanza")
	check(absf(r.heading) > 1.0, "parado puede dar la vuelta")
	r = racer({"heading": PI})
	move(r, 0.0, 30)
	check(r.distance < 90.0 and Nav.wrong_way(r), "puede volver atrás")
	r = racer({"heading": PI / 2.0, "speed": 10.0})
	move(r, 0.0, 6)
	check(absf(r.distance - 100.0) < 0.1 and r.lane > 0.9, "puede cruzar la pista de lado")


func check_edges() -> void:
	var r := racer({"heading": 1.2, "lane": 5.0})
	move(r, 0.0, 60, Vector2(-5.3, 5.3))
	check(r.lane < 5.301 and r.speed < 16.0, "chocar de frente frena: %.1f" % r.speed)
	check(absf(r.heading) < 0.6, "el borde lo endereza: %.2f" % r.heading)
	r = racer({"heading": 0.08, "lane": 5.3})
	move(r, 0.0, 30, Vector2(-5.3, 5.3))
	check(r.speed > 21.0, "rozar el borde apenas frena: %.1f" % r.speed)
	r = racer({"heading": 2.6, "lane": 5.3})
	move(r, 0.0, 40, Vector2(-5.3, 5.3))
	check(absf(r.heading) > 2.6, "en sentido contrario sigue la pared sin girarse")


func check_gates() -> void:
	# Cada ruta cruza las mismas puertas en el mismo orden y sin repetirlas.
	for lane in [-20.0, 0.0, 22.0]:
		var r := racer({"distance": 0.0, "lane": lane})
		var passed := []
		while r.distance < 800.0:
			move(r, Nav.steer_to(r, lane, GRIP))
			if Nav.track_progress(r, true, TICK) == "gate":
				passed.append(r.gate)
		check(passed == range(1, 9), "ocho puertas por el carril %.0f: %s" % [lane, passed])
	# Ir y volver por la meta no suma vueltas ni puertas.
	var r := racer({"distance": 795.0})
	var count := 0
	for turn in 6:
		r.heading = 0.0 if turn % 2 == 0 else PI
		for i in 30:
			move(r, 0.0)
			count += int(Nav.track_progress(r, true, TICK) == "gate")
	check(count == 1 and r.gate == 8, "la meta cuenta una sola vez: %d" % count)
	check(Nav.valid(r, 2400.0), "el estado sigue siendo válido")


func check_rescue() -> void:
	var r := racer({"distance": 250.0, "heading": PI, "speed": 10.0})
	var ticks := 0
	while Nav.track_progress(r, true, TICK) != "rescue" and ticks < 1000:
		move(r, Nav.steer_to(r, 0.0, GRIP) * 0.0)
		ticks += 1
	check(absf(ticks * TICK - Nav.LOST_LIMIT) < 0.1, "recupera a los %.1f s" % (ticks * TICK))
	check(r.distance == 200.0 and r.lane == 0.0 and r.heading == 0.0, "vuelve a la última puerta: %.1f" % r.distance)
	r = racer({"distance": 250.0, "lane": 15.0, "speed": 0.0})
	for i in 500:
		Nav.track_progress(r, true, TICK)
	check(r.distance == 250.0 and r.lane == 0.0, "atascado, vuelve al centro sin perder metros")
	r = racer({"speed": 0.0, "lane": 4.0})
	for i in 1000:
		Nav.track_progress(r, false, TICK)
	check(r.lane == 4.0, "quien se detiene a propósito no se mueve")
	r = racer()
	for i in 1200:
		move(r, Nav.steer_to(r, 0.0, GRIP))
		check(Nav.track_progress(r, true, TICK) != "rescue", "avanzar nunca activa la recuperación")


func check_pilots() -> void:
	for speed in [8.0, 24.0, 34.0]:
		for lane in [-4.0, 0.0, 4.0]:
			var r := racer({"distance": 0.0, "speed": speed, "lane": -lane})
			move(r, 0.0)
			var worst := 0.0
			var hairpin := 0.0
			for i in 3000:
				move(r, Nav.steer_to(r, lane, GRIP))
				var s := fposmod(r.distance, 800.0)
				if s > 585.0 and s < 680.0:
					hairpin = maxf(hairpin, absf(r.lane - lane))
				elif i > 150:
					worst = maxf(worst, absf(r.lane - lane))
			check(worst < 0.5, "sigue su carril a %.0f m/s: %.2f m" % [speed, worst])
			check(hairpin < (0.5 if speed < 30.0 else 3.0), "toma la horquilla a %.0f m/s: %.2f m" % [speed, hairpin])
	# La ayuda acompaña la curva, pero no lleva al centro ni corrige a quien gira.
	var free := racer({"lane": 2.0})
	var helped := racer({"lane": 2.0})
	for i in 180:
		move(free, 0.0)
		move(helped, Nav.assist(helped, 0.0, GRIP))
	check(absf(helped.lane - 2.0) < 0.5 and absf(free.lane - 2.0) > 3.0, "ayuda %.1f, sin ayuda %.1f" % [helped.lane, free.lane])
	check(Nav.assist(racer(), 0.6, GRIP) == 0.6, "no toca el giro del jugador")


func run() -> void:
	check_geometry()
	check_straight()
	check_free()
	check_edges()
	check_gates()
	check_rescue()
	check_pilots()
	track.free()
