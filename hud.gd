extends Control

const BOLD = preload("res://fonts/OpenSans-Bold.ttf")
const SPEED = preload("res://fonts/OpenSans-ExtraBoldItalic.ttf")
const INK = Color("101e43")
const SUN = Color("ffdf45")
const AQUA = Color("55ffe2")
const GLASS = Color("0d1b3ae8")
const WHITE = Color.WHITE
const NAMES = ["Nilo", "Brasa", "Cala", "Ocaso", "Brote", "Chispa", "Coral", "Nube", "Risco", "Sombra", "Loto", "Cobre"]
const TYPES = ["VIENTO", "FUEGO", "AGUA"]
const COLORS = [AQUA, Color("ff8564"), Color("7dcaff"), Color("cda4ff"), Color("91ef75"), Color("ffd43b"), Color("ff91ba"), Color("abdbfd"), Color("f2b586"), Color("b4a7ff"), Color("f499ef"), Color("ffad54")]
const LEVELS := ["FÁCIL", "NORMAL", "DIFÍCIL"]
const LEVELS_RECT := Rect2(803, 74, 420, 42)
const LEVEL_WIDTH := LEVELS_RECT.size.x / 3.0
const TRAVEL := {"wire": "CABLE", "air": "VUELO", "water": "SURF", "dig": "TÚNEL"}
const FORMS := ["CRÍA", "JUVENIL", "ADULTA"]
const RUNNER_RECT := Rect2(790, 555, 446, 93)
const FORMS_RECT := Rect2(803, 648, 420, 40)
const FORM_WIDTH := FORMS_RECT.size.x / 3.0
var game

func text_at(x, y, value, px, color = WHITE, font = BOLD, border = 0):
	var p = Vector2(x, y)
	if border:
		draw_string_outline(font, p, value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, border, INK)
	draw_string(font, p, value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)

func center(x, y, value, px, color = WHITE, font = SPEED, border = 0):
	var w = font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	text_at(x - w / 2, y, value, px, color, font, border)

func plate(x, y, w, h, color = GLASS, tilt = 9):
	draw_colored_polygon(PackedVector2Array([Vector2(x + tilt, y), Vector2(x + w, y), Vector2(x + w - tilt, y + h), Vector2(x, y + h)]), color)

# Tamaño de letra que cabe en el ancho dado.
func fit(value, px, width, font = BOLD) -> int:
	var w = font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	return px if w <= width else maxi(8, floori(px * width / w))

func key_of(action) -> String:
	return game.controls.label(action, game.show_pad)

func controls_line(y, pairs):
	var parts := PackedStringArray()
	for pair in pairs:
		parts.append(pair[0] + "   " + pair[1])
	var line := "       ".join(parts)
	text_at(68, y, line, fit(line, 18, 690))

func type_label(id, stage):
	return game.Race.Affinity.label(game.Race.ELEMENTS[id], id, stage)

func title():
	for x in range(0, 780, 4):
		var a = 0.84 * (1.0 - smoothstep(310.0, 775.0, float(x)))
		draw_rect(Rect2(x, 0, 4, 720), Color(0.018, 0.06, 0.19, a))
	plate(62, 92, 48, 7, AQUA, 4)
	text_at(122, 103, "COPA DEL ALBA     /     01", 19)
	for i in 3:
		plate(57 + i * 6, 181 + i * 18, 78 - i * 14, 10, SUN, 6)
	text_at(93, 251, "RÁFAGA", 117, INK, SPEED, 10)
	text_at(93, 244, "RÁFAGA", 117, WHITE, SPEED, 10)
	plate(86, 261, 405, 6, SUN, 7)
	plate(469, 261, 42, 6, AQUA, 6)
	text_at(68, 332, "Costa del Faro", 33, WHITE, SPEED, 4)
	text_at(70, 367, "3 vueltas     •     2,4 km     •     " + ("Contra tu fantasma" if game.time_trial else "12 corredores"), 19)
	if game.time_trial:
		var best = game.trial.best(game.selected)
		text_at(70, 399, ("X" if game.show_pad else "T") + "    Contrarreloj   /   " + ("Récord " + timer(best.time) if best else "Sin récord"), 17, SUN)
	else:
		text_at(70, 399, "G    Parrilla   /   " + ("6 parejas" if game.mixed else "12 especies"), 17, AQUA)
		text_at(330, 399, ("X" if game.show_pad else "T") + "    Contrarreloj", 17, AQUA)
	var pulse = sin(game.clock * 3.0) * 3
	plate(63, 431 + pulse, 388, 72, INK, 16)
	plate(63, 425 + pulse, 388, 72, SUN, 16)
	text_at(91, 471 + pulse, "CORRER", 32, INK, SPEED)
	plate(303, 441 + pulse, 117, 39, INK, 7)
	center(361, 467 + pulse, ("A  ›" if game.show_pad else "ENTER  ›"), 19, WHITE)
	controls_line(550, [[key_of("run"), "Acelerar"], [game.controls.steer_label(game.show_pad), "Moverse"], [key_of("brake"), "Frenar"]])
	controls_line(583, [[key_of("jump"), "Saltar"], [key_of("dash"), "Impulso"], [key_of("block"), "Bloquear"]])
	controls_line(616, [[key_of("attack"), "Atacar"], [key_of("evolve"), "Evolucionar"], ["START" if game.show_pad else "ESC", "Pausa"]])
	text_at(68, 660, ("BACK" if game.show_pad else "O") + "   Cambiar controles", 18, AQUA)
	text_at(330, 660, ("START" if game.show_pad else "P") + "   Practicar", 18, AQUA)
	plate(790, 30, 446, 96)
	text_at(820, 61, "DIFICULTAD", 18, WHITE, SPEED)
	text_at(1136, 60, "LB / RB" if game.show_pad else "Q / E", 16, AQUA)
	for i in LEVELS.size():
		var x := LEVELS_RECT.position.x + i * LEVEL_WIDTH
		var active = i == game.difficulty
		plate(x, LEVELS_RECT.position.y, LEVEL_WIDTH, LEVELS_RECT.size.y, SUN if active else INK)
		center(x + LEVEL_WIDTH * 0.5, 102, LEVELS[i], 18, INK if active else WHITE)
	var id = game.selected
	plate(RUNNER_RECT.position.x, RUNNER_RECT.position.y, RUNNER_RECT.size.x, RUNNER_RECT.size.y + FORMS_RECT.size.y + 10)
	center(836, 615, "‹", 44, SUN)
	center(1189, 615, "›", 44, SUN)
	center(1013, 586, "%02d / 12     %s" % [id + 1, NAMES[id].to_upper()], 25)
	center(1013, 613, type_label(id, game.preview_stage) + "  •  " + game.Race.SKILLS[id] + "  •  " + TRAVEL[game.Race.travel_kind(id)], 15, COLORS[id], BOLD)
	center(1013, 637, "Stick   Corredor      Y   Ver etapas" if game.show_pad else "A / D   Corredor      V   Ver etapas", 16, WHITE, BOLD)
	for i in FORMS.size():
		var x := FORMS_RECT.position.x + i * FORM_WIDTH
		var active = i == game.preview_stage
		plate(x, FORMS_RECT.position.y, FORM_WIDTH, FORMS_RECT.size.y, AQUA if active else INK)
		center(x + FORM_WIDTH * 0.5, 675, FORMS[i], 18, INK if active else WHITE)

func timer(t):
	var cs = int(t * 100)
	return "%02d:%02d.%02d" % [floori(cs / 6000.0), floori(cs / 100.0) % 60, cs % 100]

func ability(x, key, label, seconds, color):
	plate(x, 632, 187, 54)
	plate(x + 10, 641, 58, 36, color if seconds <= 0 else Color("8ba3ba"), 6)
	center(x + 39, 665, key, fit(key, 15, 44), INK, BOLD)
	center(x + 121, 666, label if seconds <= 0 else "%.1f s" % seconds, 17, WHITE, SPEED)

func wind_lines():
	for k in 38:
		var angle = 2.4 * k
		var v = Vector2(cos(angle) * 1.8, sin(angle))
		var t = fmod(game.clock * 1.9 + k * 0.732, 1.0)
		var a = Vector2(640, 340) + v * (214.0 + 240 * t)
		draw_line(a, a + v * (60 * t + 15), Color(0.82, 1, 1, 0.64 * t), 2.5 * t + 0.5, true)

func attack_hint():
	var sim = game.race
	var p = sim.racers[0]
	var limit = int(sim.attack_range(0))
	var index = sim.attack_target(0)
	var label = "Sin objetivo"
	var color = Color("b4c6d9")
	if p.stun > 0.0:
		label = "Aturdido"
	elif p.attack_cd > 0.0:
		label = "Recargando"
	elif index >= 0:
		var rival = sim.racers[index]
		label = "%s  ·  %d m" % [NAMES[rival.character], ceili(rival.distance - p.distance)]
		color = game.colors[index]
		var point = game.actors[index].position + Vector3.UP * 1.95
		if game.actors[index].visible and game.camera.is_position_in_frustum(point):
			var tip = game.camera.unproject_position(point)
			if tip.y > 120 and tip.y < 555:
				var chevron = PackedVector2Array([tip + Vector2(-9, -6), tip, tip + Vector2(9, -6)])
				draw_polyline(chevron, INK, 8, true)
				draw_polyline(chevron, SUN, 4, true)
	plate(930, 579, 318, 42)
	text_at(951, 607, label, 18, color, BOLD)
	text_at(1103, 606, "ALCANCE %d m" % limit, 15, WHITE, BOLD)


func incoming_hint(p):
	var shot = p.incoming
	var clear: bool = absf(p.lane - shot.lane) >= game.Race.DODGE_WIDTH
	var tint := AQUA if clear else Color("ff715b")
	var name_tag: String = NAMES[game.race.racers[shot.source].character].to_upper()
	var label := "FUERA DE ALCANCE" if clear else "ATAQUE DE " + name_tag
	var tip: String = "Mantén el carril" if clear else game.controls.steer_label(game.show_pad) + "    Esquivar"
	if not clear and p.block_cd <= 0.0:
		tip += "       " + key_of("block") + "    Bloquear"
	plate(441, 80, 398, 77, GLASS, 13)
	plate(441, 80, 19, 77, tint, 13)
	center(640, 111, label, 23, tint)
	center(640, 139, tip, fit(tip, 17, 370), WHITE, BOLD)
	var left: float = clampf(shot.remaining / game.Race.ATTACK_DELAY, 0.0, 1.0)
	draw_rect(Rect2(465, 153, 350 * left, 4), tint)
	# Indicar las salidas posibles incluso en los bordes de la pista.
	if not clear:
		for side in [-1, 1]:
			if absf(shot.lane + side * game.Race.DODGE_WIDTH) > game.Race.EDGE:
				continue
			var x: float = 640.0 + side * (114.0 + 34.0 * (1.0 - left))
			var chevron := PackedVector2Array([Vector2(x, 417), Vector2(x + 16 * side, 434), Vector2(x, 451)])
			draw_polyline(chevron, INK, 12, true)
			draw_polyline(chevron, tint, 6, true)


# Vuelta, tiempo y posición de cada corredor en la carrera.
func race_progress():
	var sim = game.race
	var p = sim.racers[0]
	plate(176, 26, 180, 40)
	center(266, 54, "VUELTA   %d / 3" % mini(3, 1 + floori(p.distance / sim.LENGTH)), 20)
	plate(169, 71, 180, 43)
	center(259, 101, timer(sim.elapsed), 21, AQUA)
	draw_line(Vector2(443, 48), Vector2(837, 48), GLASS, 10)
	draw_line(Vector2(443, 48), Vector2(443 + 394 * clampf(p.distance / sim.FINISH, 0, 1), 48), SUN, 6)
	if game.trial.ghost:
		draw_circle(Vector2(443 + 394 * clampf(game.trial.ghost.racers[0].distance / sim.FINISH, 0, 1), 48), 7, Color(1, 1, 1, 0.6))
	for i in range(0 if game.time_trial else sim.racers.size() - 1, -1, -1):
		var pt = Vector2(443 + 394 * clampf(sim.racers[i].distance / sim.FINISH, 0, 1), 48)
		draw_circle(pt, 10 if i == 0 else 8, INK)
		draw_circle(pt, 7 if i == 0 else 5, game.colors[i])


func lesson_panel():
	var lesson = game.tutorial.lesson()
	var names := {"steer": game.controls.steer_label(game.show_pad)}
	for action in game.Controls.ACTIONS:
		names[action] = key_of(action)
	plate(30, 128, 396, 148, GLASS, 12)
	text_at(58, 163, lesson.title, fit(lesson.title, 25, 340, SPEED), SUN, SPEED)
	var lines: PackedStringArray = lesson.text.format(names).split("\n")
	for i in lines.size():
		text_at(54, 193 + i * 25, lines[i], fit(lines[i], 18, 350))
	var note: String = "Mantén %s para empezar" % key_of("run")
	var tint := AQUA
	match game.tutorial.state:
		"play":
			note = ("BACK" if game.show_pad else "R") + "   Repetir lección"
			tint = Color("b4c6d9")
		"done":
			note = "¡Conseguido!"
			tint = SUN
		"fail":
			note = game.tutorial.reason
			tint = Color("ff8b73")
	text_at(50, 257, note, fit(note, 18, 350), tint)


func tutorial_results():
	draw_rect(Rect2(0, 0, 1280, 720), Color("0c18396b"))
	plate(332, 190, 616, 300, GLASS, 30)
	center(640, 275, "¡PRÁCTICA COMPLETA!", 50, SUN, SPEED)
	center(640, 335, "Ya conoces las cuatro especialidades.", 22, WHITE, BOLD)
	center(640, 367, "Cada corredor usa la suya desde la forma juvenil.", 22, WHITE, BOLD)
	center(640, 445, ("A   Correr       B   Inicio" if game.show_pad else "ENTER   Correr       ESC   Inicio"), 21, AQUA, BOLD)


func dashboard():
	var sim = game.race
	var p = sim.racers[0]
	if p.boost > 0:
		wind_lines()
	plate(30, 26, 142, 88)
	if game.tutorial.active:
		text_at(49, 62, "PRÁCTICA", 18, WHITE, SPEED)
		text_at(49, 98, "%d / %d" % [game.tutorial.index + 1, game.Tutorial.LESSONS.size()], 30, SUN, SPEED)
		lesson_panel()
	elif game.time_trial:
		ghost_marker()
		trial_gap()
	else:
		text_at(49, 87, "%d.º" % sim.rank_of(0), 38, SUN, SPEED)
		text_at(128, 91, "/12", 18)
	if not game.tutorial.active:
		race_progress()
	plate(1034, 26, 212, 59)
	center(1140, 66, "%d km/h" % roundi(p.speed * 3.6), 30, WHITE)
	plate(31, 616, 311, 70)
	var ready_now = p.energy >= 100
	var caption = key_of("evolve") + "   EVOLUCIONAR" if ready_now else "%s   /   %d %%" % [FORMS[p.stage], int(p.energy)]
	if p.stage == 2:
		caption = NAMES[p.character].to_upper() + "   /   " + FORMS[p.stage]
	text_at(60, 650, caption, fit(caption, 18, 262, SPEED), SUN if ready_now else WHITE, SPEED)
	plate(56, 663, 253, 9, Color("3c5279"), 3)
	var pct = 1.0 if p.stage == 2 else clampf(p.energy / 100.0, 0, 1)
	if pct > 0.02:
		plate(56, 663, 253 * pct, 9, SUN if ready_now else AQUA, 3)
	ability(463, key_of("block"), "BLOQUEO", p.block_cd, AQUA)
	ability(662, key_of("jump"), "SALTO", 0, WHITE)
	var dash_label = TRAVEL[game.Race.travel_kind(p.character)] if p.stage else "IMPULSO"
	if game.Race.can_wire(p) or game.Race.travel_mode(p) == "wire":
		dash_label = "CABLE"
		if p.dash_cd <= 0 and p.incoming.is_empty() and game.phase == "racing":
			center(640, 196, key_of("dash") + "   /   SUBIR AL CABLE", 19, SUN, SPEED, 6)
	ability(861, key_of("dash"), dash_label, p.dash_cd, SUN)
	ability(1060, key_of("attack"), "RÁFAGA", p.attack_cd, AQUA)
	if game.phase == "racing" and (not game.time_trial or game.tutorial.active):
		attack_hint()
	if game.phase == "racing" and not p.incoming.is_empty():
		incoming_hint(p)
	elif game.message_left > 0:
		center(640, 147, game.message, 28, WHITE, SPEED, 8)
	if game.phase == "count":
		center(640, 329, str(ceili(game.pending)), 114, SUN, SPEED, 18)
		center(640, 400, "Mantén %s para acelerar" % key_of("run"), 25, WHITE, BOLD, 7)

func signed(seconds):
	return ("+" if seconds >= 0 else "−") + "%.2f" % absf(seconds)

func trial_gap():
	if game.trial.record.is_empty():
		text_at(49, 66, "SIN", 19, WHITE, SPEED)
		text_at(49, 92, "FANTASMA", 19, WHITE, SPEED)
		return
	var gap = game.trial.gap(game.race) if game.phase != "count" else 0.0
	text_at(49, 57, "FANTASMA", 16, WHITE, SPEED)
	text_at(49, 95, signed(gap), 32, AQUA if gap < 0 else Color("ff8b73"), SPEED)

# Marca sobre el fantasma mientras va por delante. A lo lejos se confunde con el paisaje.
func ghost_marker():
	var ghost = game.ghost_actor
	if ghost == null or not ghost.visible or game.trial.ghost.racers[0].distance - game.race.racers[0].distance < 1.5:
		return
	var point = ghost.position + Vector3.UP * 1.95
	if not game.camera.is_position_in_frustum(point):
		return
	var tip = game.camera.unproject_position(point)
	if tip.y > 170 and tip.y < 555:
		var mark = PackedVector2Array([tip + Vector2(0, -14), tip + Vector2(9, -5), tip + Vector2(0, 4), tip + Vector2(-9, -5)])
		draw_colored_polygon(mark, AQUA)
		mark.append(mark[0])
		draw_polyline(mark, INK, 3, true)

func trial_results():
	draw_rect(Rect2(0, 0, 1280, 720), Color("0c18396b"))
	plate(332, 80, 616, 556, GLASS, 40)
	var run = game.trial
	var time = game.race.racers[0].finish
	center(640, 163, "¡NUEVO RÉCORD!" if run.new_record else "¡META!", 58, SUN, SPEED)
	center(640, 205, "CONTRARRELOJ    /    " + NAMES[game.selected].to_upper(), 17)
	center(640, 300, timer(time), 72, AQUA, SPEED)
	if run.previous > 0:
		center(640, 342, "Récord anterior  %s    (%s)" % [timer(run.previous), signed(time - run.previous)] if run.new_record \
			else "Récord  %s    (%s)" % [timer(run.previous), signed(time - run.previous)], 20, WHITE, BOLD)
	else:
		center(640, 342, "Tu primer fantasma ya está guardado", 20, WHITE, BOLD)
	for i in run.laps.size():
		var lap = run.laps[i] - (run.laps[i - 1] if i else 0.0)
		text_at(470, 410 + i * 40, "Vuelta %d" % (i + 1), 22)
		text_at(610, 410 + i * 40, timer(lap), 22, AQUA)
		if run.record and i < run.record.laps.size():
			var old = run.record.laps[i] - (run.record.laps[i - 1] if i else 0.0)
			text_at(735, 410 + i * 40, signed(lap - old), 22, AQUA if lap < old else Color("ff8b73"))
	center(640, 605, ("A   Repetir       B   Inicio" if game.show_pad else "ENTER   Repetir       ESC   Inicio"), 21, AQUA, BOLD)

func results():
	draw_rect(Rect2(0, 0, 1280, 720), Color("0c18396b"))
	plate(332, 80, 616, 556, GLASS, 40)
	center(640, 163, "¡META!", 64, SUN, SPEED)
	center(640, 205, "COSTA DEL FARO    /    " + LEVELS[game.difficulty] + "    /    CLASIFICACIÓN", 17)
	var sim = game.race
	for i in sim.racers.size():
		var r = sim.racers[i]
		var rank = sim.rank_of(i)
		var y = 219 + rank * 28
		if i == 0:
			plate(408, y - 21, 470, 27, Color("235172"))
		text_at(431, y, str(rank) + ".º", 19, game.colors[i], SPEED)
		text_at(495, y, NAMES[r.character], 18)
		text_at(604, y, type_label(r.character,r.stage), 13, game.colors[i])
		text_at(730, y, timer(r.finish) if r.finish > 0 else "En pista", 19)
	center(640, 605, ("A   Repetir       B   Inicio" if game.show_pad else "ENTER   Repetir       ESC   Inicio"), 21, AQUA, BOLD)

func _draw():
	if game.phase == "title":
		title()
		if game.controls_menu.visible:
			game.controls_menu.paint(self)
	elif game.phase == "results" and game.tutorial.finished:
		tutorial_results()
	elif game.phase == "results" and game.time_trial:
		trial_results()
	elif game.phase == "results":
		results()
	elif game.phase == "paused":
		draw_rect(Rect2(0, 0, 1280, 720), Color("0c183997"))
		center(640, 310, "PAUSA", 70, SUN, SPEED, 9)
		center(640, 387, ("START   Continuar       BACK   Reiniciar       B   Inicio" if game.show_pad else "ESC   Continuar       R   Reiniciar       Q   Inicio"), 24, WHITE, BOLD, 6)
	else:
		dashboard()
