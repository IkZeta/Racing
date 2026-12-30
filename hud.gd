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
const WORLD_RECT := Rect2(470, 494, 243, 40)
const FORM_WIDTH := FORMS_RECT.size.x / 3.0
var game

# Trozos del HUD que casi no cambian. Cada uno es un lienzo propio que solo se
# redibuja cuando cambia key, en vez de repetir todos sus trazos en cada paso.
var _pieces := {}
var _part := Callable()

func cached(id, key, paint: Callable, behind := false):
	if not _pieces.has(id):
		if _pieces.is_empty():
			# draw se emite antes de _draw. Al acabar se oculta lo que no se haya pedido:
			# ocultar y mostrar un lienzo en el mismo paso obligaría a redibujarlo.
			draw.connect(func():
				for piece in _pieces.values():
					piece.used = false
				_sweep.call_deferred())
		var node = load("res://hud.gd").new()
		node.game = game
		node.mouse_filter = MOUSE_FILTER_IGNORE
		node.show_behind_parent = behind
		add_child(node)
		_pieces[id] = {"node": node, "key": null, "used": false}
		# La marca propia queda encima aunque las demás se creen después.
		if _pieces.has("mark0"):
			_pieces.mark0.node.move_to_front()
	var piece = _pieces[id]
	piece.used = true
	piece.node.show()
	# Al volver a mostrarse se repinta sin pasar por aquí: debe usar los datos de ahora.
	piece.node._part = paint
	if piece.key != key:
		piece.key = key
		piece.node.queue_redraw()

func _sweep():
	for piece in _pieces.values():
		piece.node.visible = piece.used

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
		plate(470,433,243,56,INK)
		center(591,454,("B" if game.show_pad else "N") + "    CONDUCCIÓN",15,AQUA,BOLD)
		center(591,479,"LIBRE" if game.free_run else "NORMAL",20,SUN if game.free_run else WHITE)
	if game.has_method("_open_world"):
		plate(WORLD_RECT.position.x, WORLD_RECT.position.y, WORLD_RECT.size.x, WORLD_RECT.size.y, AQUA)
		center(591, 521, ("LT" if game.show_pad else "K") + "    MUNDO ABIERTO", 18, INK)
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
	text_at(330, 660, ("START" if game.show_pad else "P") + "   Tutorial", 18, AQUA)
	settings_button(game.settings.TITLE)
	plate(65, 670, 225, 38, GLASS)
	plate(325, 670, 180, 38, GLASS)
	plate(534, 670, 162, 38, GLASS)
	center(615, 696, ("R3" if game.show_pad else "L") + "    SALA LAN", 17, AQUA)
	center(177, 696, ("↑" if game.show_pad else "H") + "    REPETICIONES", 17, WHITE)
	center(415, 696, ("↓" if game.show_pad else "J") + "    RETOS", 17, SUN)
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

func disc(pos, radius, tint):
	draw_circle(pos, radius, tint, true, -1, true)

func portrait(p, at := Vector2(68, 66), size := 1.0):
	var palette = game.Runner.PALETTES[p.character]
	var fur = Color(palette[0])
	var dark = Color(palette[1])
	var light = Color(palette[2])
	var accent = Color(palette[3])
	draw_set_transform(at, 0.0, Vector2.ONE * size)
	disc(Vector2.ZERO, 48, INK)
	disc(Vector2.ZERO, 45, WHITE)
	disc(Vector2.ZERO, 42, dark)
	disc(Vector2(-3, -4), 37, light)
	for side in [-1, 1]:
		var end = Vector2(side * 28, -32)
		if p.character in [7, 8]:
			disc(Vector2(side * 21, -19), 13, dark)
			disc(Vector2(side * 21, -19), 9, accent)
		else:
			if p.character in [2, 6, 10]:
				end = Vector2(side * 38, -14)
			elif p.character in [1, 4, 11]:
				end = Vector2(side * 18, -38)
			draw_colored_polygon([Vector2(side * 29, 1), end, Vector2(side * 3, -16)], dark)
			draw_colored_polygon([Vector2(side * 24, -4), end * 0.88, Vector2(side * 10, -14)], accent)
	disc(Vector2(0, 7), 29, dark)
	disc(Vector2(0, 5), 27, fur)
	for side in [-1, 1]:
		disc(Vector2(side * 8, 17), 12, Color("fff4d7"))
		var eye = Vector2(side * 13, 6)
		draw_line(eye + Vector2.UP * 3, eye + Vector2.DOWN * 3, INK, 10, true)
		disc(eye + Vector2.UP * 3, 5, INK)
		disc(eye + Vector2.DOWN * 3, 5, INK)
		disc(eye + Vector2(-1, -3), 2.4, WHITE)
		disc(Vector2(side * 21, 14), 3, light)
	draw_colored_polygon([Vector2(-5, 14), Vector2(5, 14), Vector2(0, 19)], INK)
	for i in range(-p.stage, p.stage + 1):
		var c = Vector2(10 * i, -11 - abs(i) * 3)
		draw_colored_polygon([c + Vector2.UP * 8, c + Vector2.RIGHT * 4, c + Vector2.DOWN * 7, c + Vector2.LEFT * 4], accent)
	draw_set_transform(Vector2.ZERO)

func identity(p):
	cached("identity", [p.character, p.stage, int(p.energy), key_of("evolve")], func(): _pieces.identity.node.paint_identity(p))

func paint_identity(p):
	var tint = COLORS[p.character]
	var ready_now = p.stage < 2 and p.energy >= 100
	var pct = 1.0 if p.stage == 2 else clampf(p.energy / 100.0, 0, 1)
	plate(62, 26, 283, 80, GLASS, 19)
	plate(79, 29, 262, 31, WHITE, 8)
	plate(229, 29, 112, 31, tint, 8)
	text_at(122, 52, NAMES[p.character].to_upper(), 20, INK, SPEED)
	center(285, 51, FORMS[p.stage], 15, INK)
	var caption = key_of("evolve") + "   EVOLUCIONAR" if ready_now else type_label(p.character, p.stage)
	text_at(120, 81, caption, fit(caption, 15, 151), SUN if ready_now else WHITE)
	center(295, 81, "MAX" if p.stage == 2 else "%d%%" % int(p.energy), 14, tint)
	for i in 20:
		var x = 115 + i * 10
		plate(x, 87, 11, 10, Color("425579"), 3)
		var fill = clampf(pct * 20 - i, 0, 1)
		if fill > 0:
			plate(x, 87, 3 + 8 * fill, 10, SUN if ready_now else tint, 3)
	portrait(p)

func speedometer(p):
	var speed = roundi(p.speed * 3.6)
	var start = PI * 0.85
	var sweep = PI * 1.3
	var angle = start + sweep * clampf(speed / 120.0, 0, 1)
	var tint = SUN if p.boost > 0 else AQUA
	cached("dial", 0, func(): _pieces.dial.node.paint_dial(start, sweep), true)
	draw_set_transform(Vector2(111, 612))
	draw_arc(Vector2.ZERO, 75, start, angle, 72, tint, 6, true)
	draw_arc(Vector2.ZERO, 36, start, angle, 48, tint, 3, true)
	var axis = Vector2.from_angle(angle)
	draw_colored_polygon([axis * 70, axis.orthogonal() * 6, -axis * 15, -axis.orthogonal() * 6], Color("ff633d"))
	draw_line(Vector2.ZERO, axis * 65, SUN, 2, true)
	disc(Vector2.ZERO, 10, WHITE)
	disc(Vector2.ZERO, 7, INK)
	disc(Vector2.ZERO, 4, tint)
	draw_set_transform(Vector2.ZERO)
	plate(23, 640, 199, 56, tint, 14)
	plate(26, 642, 193, 50, INK, 13)
	center(94, 682, str(speed), 45)
	text_at(145, 678, "km/h", 17, tint, SPEED)

func paint_dial(start, sweep):
	draw_set_transform(Vector2(111, 612))
	disc(Vector2.ZERO, 84, GLASS)
	draw_arc(Vector2.ZERO, 81, start, start + sweep, 72, WHITE, 2, true)
	draw_arc(Vector2.ZERO, 75, start, start + sweep, 72, Color("40567c"), 6, true)
	disc(Vector2.ZERO, 34, Color("22446a"))
	for i in 31:
		var d = Vector2.from_angle(start + sweep * i / 30)
		var major = i % 5 == 0
		draw_line(d * 69, d * (58 if major else 64), WHITE if i < 25 else Color("ff8867"), 3 if major else 1.5, true)
		if major:
			center(d.x * 47, d.y * 47 + 4, str(i * 4), 11)

func ability(x, action, label, seconds, duration, tint):
	# La recarga avanza en pasos de 0,05 s.
	var left = ceilf(seconds * 20.0) / 20.0
	cached(action, [x, label, left, duration, key_of(action)], func(): _pieces[action].node.paint_ability(x, action, label, left, duration, tint))

func paint_ability(x, action, label, seconds, duration, tint):
	var key = key_of(action)
	var ready_now = seconds <= 0
	var color = tint if ready_now else Color("bad0e4")
	var primary: bool = action == "dash" or action == "attack"
	draw_set_transform(Vector2(x, 625 if primary else 641), 0.0, Vector2.ONE if primary else Vector2.ONE * 0.78)
	disc(Vector2.ZERO, 39, GLASS)
	disc(Vector2.ZERO, 28, INK.lerp(color, 0.19))
	draw_arc(Vector2.ZERO, 34, -PI / 2, -PI / 2 + TAU * clampf(1.0 - seconds / duration, 0, 1), 56, color, 4, true)
	if not ready_now:
		center(0, 8, "%.1f" % seconds, 23)
	elif action == "block":
		draw_colored_polygon([Vector2(-16,-11), Vector2(0,-17), Vector2(16,-11), Vector2(13,7), Vector2(0,19), Vector2(-13,7)], tint)
		draw_colored_polygon([Vector2(0,-11), Vector2(11,-7), Vector2(9,5), Vector2(0,13)], INK)
	elif action == "attack":
		draw_colored_polygon([Vector2(18,-18), Vector2(7,8), Vector2(-3,16), Vector2(-15,13), Vector2(-16,1), Vector2(-9,-7)], tint)
		disc(Vector2(-6,6), 7, WHITE)
	else:
		for offset in [-7, 6]:
			var d = Vector2.UP if action == "jump" else Vector2.RIGHT
			draw_polyline([d * (offset - 5) + d.orthogonal() * 13, d * (offset + 5), d * (offset - 5) - d.orthogonal() * 13], color, 6, true)
	plate(-28, 27, 56, 22, color, 5)
	center(0, 43, key, fit(key, 14, 46), INK, BOLD)
	center(0, 67, label, 14, WHITE, SPEED, 5)
	draw_set_transform(Vector2.ZERO)

func wind_lines():
	var hero = game.race.racers[0]
	var tint: Color = COLORS[hero.character].lerp(WHITE, 0.3)
	var origin := Vector2(640.0 + game.camera_bank * 48.0, 365.0)
	var power: float = game.rush_mix
	# El anillo de arranque sale del centro antes de que se disipe la estela.
	var u := clampf(game.impulse_age / 0.42, 0.0, 1.0)
	if u < 1.0 and hero.incoming.is_empty():
		var radius := 74.0 + 533.0 * pow(u, 1.32)
		var opacity := sin(PI * sqrt(u))
		draw_arc(origin, radius, 0.0, TAU, 96, Color(tint,opacity * 0.32), 24.0, true)
		draw_arc(origin, radius + 8.0, 0.0, TAU, 96, Color(WHITE,opacity * 0.78), 2.0, true)
		for k in 3:
			var a := u * 1.6 + k * TAU / 3.0
			draw_arc(origin, radius, a, a + 1.85, 44, Color(tint, opacity * 0.33), 12.0, true)
			draw_arc(origin, radius, a, a + 1.65, 44, Color(WHITE, opacity * 0.86), 2.5, true)
	for k in 88:
		var ray := Vector2.from_angle(2.4 * k) * Vector2(1.78, 1.0)
		var t := fmod(float(game.clock) * (1.7 + 0.17 * (k % 4)) + k * 0.732, 1.0)
		if t < 0.005 or power < 0.02:
			continue
		var a := origin + ray * (157.0 + 278.0 * t)
		var b := a + ray * (22.0 + 105.0 * t) * power
		var ink := Color(tint if k % 3 == 0 else WHITE, power * 0.62 * sin(t * PI))
		draw_line(a, b, ink, 0.8 + 1.7 * t, true)
		if k % 4 == 0:
			draw_line(a.lerp(b, 0.42), b, Color(tint, ink.a * 0.33), 5.0, true)
	# Trazos largos solo en los bordes: el centro queda libre.
	if power > 0.3:
		for k in 54:
			var ray := Vector2.from_angle(2.4 * k + 0.3) * Vector2(1.7, 1.0)
			var t := fmod(float(game.clock) * (2.3 + 0.21 * (k % 5)) + k * 0.618, 1.0)
			var a := origin + ray * (330.0 + 130.0 * t)
			var b := a + ray * (70.0 + 170.0 * t)
			var side := (b - a).orthogonal().normalized() * (1.5 + 5.0 * t)
			draw_colored_polygon(PackedVector2Array([a, b + side, b - side]), Color(tint if k % 3 == 0 else WHITE, (power - 0.3) * 1.1 * sin(PI * t) + 0.002))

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
	plate(913, 534, 335, 40)
	text_at(934, 561, label, 18, color, BOLD)
	text_at(1100, 560, "ALCANCE %d m" % limit, 15, WHITE, BOLD)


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
			var escape: float = shot.lane + side * game.Race.DODGE_WIDTH
			if escape < -game.Race.EDGE or escape > game.Race.right_edge(p.distance):
				continue
			var x: float = 640.0 + side * (114.0 + 34.0 * (1.0 - left))
			var chevron := PackedVector2Array([Vector2(x, 417), Vector2(x + 16 * side, 434), Vector2(x, 451)])
			draw_polyline(chevron, INK, 12, true)
			draw_polyline(chevron, tint, 6, true)


# Vuelta, tiempo y posición de cada corredor en la carrera.
func race_progress():
	var sim = game.race
	var p = sim.racers[0]
	plate(1072, 26, 180, 40)
	center(1162, 54, "VUELTA   %d / 3" % mini(3, 1 + floori(p.distance / sim.LENGTH)), 20)
	plate(1065, 69, 180, 39)
	center(1155, 97, timer(sim.elapsed), 21, AQUA)
	draw_line(Vector2(443, 48), Vector2(837, 48), GLASS, 10)
	draw_line(Vector2(443, 48), Vector2(443 + 394 * clampf(p.distance / sim.FINISH, 0, 1), 48), SUN, 6)
	if game.trial.ghost:
		draw_circle(Vector2(443 + 394 * clampf(game.trial.ghost.racers[0].distance / sim.FINISH, 0, 1), 48), 7, Color(1, 1, 1, 0.6))
	# Cada marca se pinta una vez y después solo se desplaza.
	for i in range(0 if game.time_trial else sim.racers.size() - 1, -1, -1):
		var id := "mark%d" % i
		cached(id, game.colors[i], func(): _pieces[id].node.paint_mark(i))
		_pieces[id].node.position = Vector2(443 + 394 * clampf(sim.racers[i].distance / sim.FINISH, 0, 1), 48)


func paint_mark(i):
	draw_circle(Vector2.ZERO, 10 if i == 0 else 8, INK)
	draw_circle(Vector2.ZERO, 7 if i == 0 else 5, game.colors[i])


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


# Espirales del elemento. El centro sigue al corredor durante el cambio de forma.
func hero_node():
	return game.actors[0]

func evolution(p):
	var elapsed: float = game.evolution_age
	var pivot: Vector2 = game.camera.unproject_position(hero_node().position + Vector3.UP * 0.83)
	var tint: Color = COLORS[p.character].lerp(WHITE,0.25)
	var gather := smoothstep(0.0,0.37,elapsed)
	var burst := smoothstep(0.32,0.78,elapsed)
	var alpha := smoothstep(0.0,0.09,elapsed) * (1.0 - burst)
	for i in 3:
		var arc := PackedVector2Array()
		for n in 32:
			var a := i*TAU/3.0 + n*0.075 + 9.0*elapsed
			var radial := Vector2(cos(a),0.38*sin(a)).rotated(i*1.04-1.04)
			arc.append(pivot + radial * (168.0 - 92.0*gather + 164.0*burst))
		draw_polyline(arc,Color(tint,alpha*0.25),12.0,true)
		draw_polyline(arc,Color(WHITE,alpha*0.92),2.6,true)
	for j in 34:
		var ray := Vector2.from_angle(2.4*j+elapsed*2.7)
		var offset := 0.55 + 0.45 * sin(j*3.1)
		var spot := pivot + ray * ((125.0+146.0*offset)*(1.0-gather+burst)+44.0)
		var size := 3.0 + offset*7.0
		draw_line(spot-Vector2.UP*size,spot+Vector2.UP*size,Color(tint,alpha),2.4,true)
		draw_line(spot-Vector2.RIGHT*size*0.62,spot+Vector2.RIGHT*size*0.62,Color(WHITE,alpha),2.0,true)

func dashboard():
	var sim = game.race
	var p = sim.racers[0]
	if game.settings.values.lines and (game.rush_mix > 0.02 or game.impulse_age < 0.42):
		wind_lines()
	if game.evolution_age < 0.78 and game.settings.values.lines and p.incoming.is_empty():
		evolution(p)
	identity(p)
	speedometer(p)
	if game.tutorial.active:
		plate(1040, 26, 212, 54)
		center(1146, 61, "PRÁCTICA   %d / %d" % [game.tutorial.index + 1, game.Tutorial.LESSONS.size()], 21, SUN)
		lesson_panel()
	else:
		race_progress()
		plate(922, 26, 144, 82)
		if game.time_trial:
			ghost_marker()
			trial_gap()
		else:
			center(980, 82, "%d.º" % sim.rank_of(0), 42, SUN)
			text_at(1017, 84, "/12", 17)
	ability(936, "block", "BLOQUEO", p.block_cd, game.Race.BLOCK_COOLDOWN, AQUA)
	ability(1014, "jump", "SALTO", 0, 1, WHITE)
	var dash_label = TRAVEL[game.Race.travel_kind(p.character)] if p.stage else "IMPULSO"
	if game.Race.can_wire(p) or game.Race.travel_mode(p) == "wire":
		dash_label = "CABLE"
		if p.dash_cd <= 0 and p.incoming.is_empty() and game.phase == "racing":
			center(640, 196, key_of("dash") + "   /   SUBIR AL CABLE", 19, SUN, SPEED, 6)
	ability(1102, "dash", dash_label, p.dash_cd, 3.2 if p.character == 4 else game.Race.DASH_COOLDOWN, SUN)
	ability(1202, "attack", "RÁFAGA", p.attack_cd, 2.8 if p.character == 8 else game.Race.ATTACK_COOLDOWN, Color("ff885b"))
	if game.phase == "racing" and (not game.time_trial or game.tutorial.active):
		attack_hint()
	if game.phase == "racing" and not p.incoming.is_empty():
		incoming_hint(p)
	elif game.message_left > 0:
		center(640, 147, game.message, 28, WHITE, SPEED, 8)
	elif game.phase == "racing" and not game.tutorial.active:
		var coast := fmod(float(p.distance), game.Race.LENGTH)
		var move_mode: String = game.Race.travel_mode(p)
		if move_mode in ["air", "dig"]:
			var height: float = p.height if move_mode == "air" else -p.depth
			plate(390, 75, 500, 39)
			center(640, 102, "%s  ↑    %s  ↓     %.1f m    %.1f s" % [key_of("jump"), key_of("brake"), height, p.travel_left], 18, AQUA)
		elif not game.settings.values.tips:
			pass
		elif coast >= 26 and coast < 154 and p.lane <= game.Race.SHORE:
			plate(429, 75, 422, 39)
			var hint := "ASFALTO ↑    /    MAR →   %d m" % ceili(65.0 - coast) if coast < 65 else "MAR →    %s + %s    SALTAR" % [key_of("right"), key_of("jump")]
			center(640, 102, hint, 18, AQUA)
		elif p.lane > game.Race.SHORE:
			plate(485, 75, 310, 39)
			center(640, 102, "←   SUBIDA A TIERRA" if coast > 150 else ("AROS   /   TURBO DE SURF" if move_mode == "water" else "BAHÍA DEL FARO"), 18, SUN if coast > 150 else AQUA)
		elif coast >= 194 and coast < 238:
			plate(453, 75, 374, 39)
			center(640, 102, "← PUENTE    /    CEREZOS ↑", 18, SUN)
		elif p.lane < -9.0 and coast < 338:
			plate(490, 75, 300, 39)
			center(640, 102, "PUENTE DE LA LUNA", 18, SUN)
	if game.phase == "count":
		center(640, 258, str(ceili(game.pending)), 114, SUN, SPEED, 18)
		var hint := "Mantén %s para acelerar" if game.time_trial else "Pulsa %s al ver TURBO y mantén"
		if not game.time_trial and game.pending <= 0.45:
			hint = "TURBO   %s"
		center(640, 526, hint % key_of("run"), 25, WHITE if game.pending > 0.45 else SUN, BOLD, 7)

func signed(seconds):
	return ("+" if seconds >= 0 else "−") + "%.2f" % absf(seconds)

func trial_gap():
	if game.trial.record.is_empty():
		center(994, 66, "SIN", 19, WHITE, SPEED)
		center(994, 92, "FANTASMA", 19, WHITE, SPEED)
		return
	var gap = game.trial.gap(game.race) if game.phase != "count" else 0.0
	center(994, 57, "FANTASMA", 16, WHITE, SPEED)
	center(994, 92, signed(gap), 26, AQUA if gap < 0 else Color("ff8b73"), SPEED)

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
	var options := "A   Repetir       B   Inicio" if game.show_pad else "ENTER   Repetir       ESC   Inicio"
	if game.get("saved_path"):
		options += "       %s   Ver carrera" % ("Y" if game.show_pad else "V")
	center(640, 605, options, fit(options, 20, 565), AQUA, BOLD)

func settings_button(rect: Rect2) -> void:
	plate(rect.position.x, rect.position.y, rect.size.x, rect.size.y, AQUA)
	center(rect.get_center().x,rect.get_center().y+7,("L3" if game.show_pad else "F2") + "    AJUSTES",18,INK)

func _draw():
	if _part.is_valid():
		_part.call()
	elif game.settings.visible:
		game.settings.paint(self)
	elif game.phase == "title":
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
		if game.has_method("_open_mode"):
			settings_button(game.settings.PAUSE)
		center(640, 310, "PAUSA", 70, SUN, SPEED, 9)
		center(640, 387, ("START   Continuar       BACK   Reiniciar       B   Inicio" if game.show_pad else "ESC   Continuar       R   Reiniciar       Q   Inicio"), 24, WHITE, BOLD, 6)
	else:
		dashboard()
