extends Control
# Piezas de dibujo del HUD: textos, placas, velocímetro, habilidades y efectos.
# La pantalla de la isla está en world/screen.gd.

const BOLD = preload("res://fonts/OpenSans-Bold.ttf")
const SPEED = preload("res://fonts/OpenSans-ExtraBoldItalic.ttf")
const INK = Color("101e43")
const SUN = Color("ffdf45")
const AQUA = Color("55ffe2")
const GLASS = Color("0d1b3ae8")
const WHITE = Color.WHITE
const NAMES = ["Nilo", "Brasa", "Cala", "Ocaso", "Brote", "Chispa", "Coral", "Nube", "Risco", "Sombra", "Loto", "Cobre"]
const COLORS = [AQUA, Color("ff8564"), Color("7dcaff"), Color("cda4ff"), Color("91ef75"), Color("ffd43b"), Color("ff91ba"), Color("abdbfd"), Color("f2b586"), Color("b4a7ff"), Color("f499ef"), Color("ffad54")]
const LEVELS := ["FÁCIL", "NORMAL", "DIFÍCIL"]
const TRAVEL := {"wire": "CABLE", "air": "VUELO", "water": "SURF", "dig": "TÚNEL"}
const FORMS := ["CRÍA", "JUVENIL", "ADULTA"]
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
		var node = get_script().new()
		node.game = game
		node.mouse_filter = MOUSE_FILTER_IGNORE
		node.show_behind_parent = behind
		add_child(node)
		_pieces[id] = {"node": node, "key": null, "used": false}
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


func type_label(id, stage):
	return game.Species.Affinity.label(game.Species.ELEMENTS[id], id, stage)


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
	var gallery = game.get("gallery")
	if gallery and gallery.texture:
		disc(at, 48 * size, INK)
		disc(at, 45 * size, WHITE)
		disc(at, 42 * size, dark.lerp(light, 0.55))
		gallery.draw_face(self, p.character, p.stage, at, 42 * size)
		return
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
