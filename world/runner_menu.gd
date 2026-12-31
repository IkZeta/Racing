extends RefCounted
# Coordenadas de lienzo. Godot aplica el mismo estiramiento al dibujo y a la entrada.
const Hud = preload("res://hud.gd")
const Map = preload("res://world/map.gd")
const Species = preload("res://species.gd")
const Affinity = preload("res://affinities.gd")
const Combat = preload("res://world/combat.gd")
const COLUMNS := 4
const CARD := Rect2(120, 83, 248, 118)
const DETAILS := Rect2(120, 481, 1040, 149)
const MAP_BUTTON := Rect2(866, 20, 178, 42)
const EXIT := Rect2(1056, 20, 104, 42)
const PREVIOUS := Rect2(772, 104, 48, 48)
const NEXT := Rect2(832, 104, 48, 48)
const LEVELS := Rect2(120, 650, 330, 48)
const START := Rect2(884, 647, 276, 52)
const MODE := Rect2(566, 647, 304, 52)
# Nombre, explicación y texto del botón de cada modo.
const MODES := {
	"race": ["Carrera", "6 corredores · Travesía · 5 min", "Correr"],
	"trial": ["Contrarreloj", "Solo, contra tu mejor marca", "Correr"],
	"practice": ["Práctica", "Aprende cada habilidad", "Entrar"],
	"lan": ["Sala LAN", "Dos jugadores en la misma red", "Entrar"],
	"replay": ["Repeticiones", "Vuelve a ver tus carreras", "Ver"],
}
const DEEP := Color("061d38")
const RIM := Color("7dc5e6")
const PAPER := Color("effaff")


static func card(id: int) -> Rect2:
	return Rect2(CARD.position + Vector2(id % COLUMNS * 264, floori(id / float(COLUMNS)) * 132), CARD.size)


static func level(index: int) -> Rect2:
	var width := LEVELS.size.x / Hud.LEVELS.size()
	return Rect2(LEVELS.position + Vector2.RIGHT * width * index, Vector2(width, LEVELS.size.y))


static func neighbor(id: int, step: Vector2i) -> int:
	var column := id % COLUMNS
	return posmod(id - column + step.y * COLUMNS, Hud.NAMES.size()) + posmod(column + step.x, COLUMNS)


static func click(game, point: Vector2) -> void:
	if START.has_point(point):
		game.begin()
	elif MODE.has_point(point):
		game.set_mode(-1 if point.x < MODE.get_center().x else 1)
	elif EXIT.has_point(point):
		game.back_from_title()
	elif MAP_BUTTON.has_point(point):
		game.show_map = not game.show_map
	elif LEVELS.has_point(point):
		for i in Hud.LEVELS.size():
			if level(i).has_point(point):
				game.set_level(i)
	elif game.show_map:
		if PREVIOUS.has_point(point):
			game.choose(Vector2i.LEFT)
		elif NEXT.has_point(point):
			game.choose(Vector2i.RIGHT)
	else:
		for id in Hud.NAMES.size():
			if card(id).has_point(point):
				game.pick(id)
				return


static func paint(ui) -> void:
	var game = ui.game
	# Las doce ilustraciones son fijas. El marco y la ficha cambian juntos.
	if not game.show_map:
		ui.cached("roster", true, func(): _roster(ui._pieces.roster.node), true)
		ui.cached("selection", game.selected, func(): _selection(ui._pieces.selection.node, game.selected))
	ui.cached("menu_bar", [game.show_pad, game.difficulty, game.show_map, game.mode, game.selected if game.mode == "trial" else -1],
		func(): _bar(ui._pieces.menu_bar.node))


static func _box(ui, rect: Rect2, color: Color, radius: int, border := Color.TRANSPARENT, width := 0) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.set_border_width_all(width)
	box.border_color = border
	ui.draw_style_box(box, rect)


static func _gradient(ui, rect: Rect2, top: Color, bottom: Color) -> void:
	ui.draw_polygon([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)],
		[top, top, bottom, bottom])


static func _bar(ui) -> void:
	var game = ui.game
	var pad: bool = game.show_pad
	for i in 3:
		ui.plate(120 + i * 3, 32 + i * 7, 31 - i * 5, 4, Hud.SUN, 3)
	ui.text_at(143, 54, "RÁFAGA", 37, Hud.WHITE, Hud.SPEED, 6)
	ui.plate(140, 59, 126, 4, Hud.SUN, 3)
	ui.plate(269, 59, 19, 4, Hud.AQUA, 3)
	ui.draw_line(Vector2(312, 19), Vector2(312, 62), RIM, 1)
	ui.text_at(334, 31, "ISLA DEL ALBA", 15, Hud.AQUA, Hud.BOLD, 3)
	ui.text_at(332, 60, "Mapa de rutas" if game.show_map else "Elige corredor", 27, Hud.WHITE, Hud.SPEED, 4)
	for i in 3:
		ui.plate(553 + i * 10, 40, 13, 20, [Hud.SUN, Hud.WHITE, RIM][i], 7)
	ui.center(727, 47, "Cruceta o stick para elegir" if pad else "Elige con flechas, WASD o clic", 15, Hud.WHITE, Hud.BOLD, 4)
	_box(ui, MAP_BUTTON, DEEP, 21, RIM, 1)
	ui.center(MAP_BUTTON.get_center().x, 47, ("Y" if pad else "TAB") + ("    Corredores" if game.show_map else "    Ver mapa"), 16)
	_box(ui, EXIT, DEEP, 21, RIM, 1)
	ui.center(EXIT.get_center().x, 47, ("B" if pad else "ESC") + ("   Volver" if game.show_map else "   Salir"), 15)
	if game.show_map:
		for arrow in [PREVIOUS, NEXT]:
			_box(ui, arrow, DEEP, 24, RIM, 1)
			ui.center(arrow.get_center().x, 138, "‹" if arrow == PREVIOUS else "›", 34, Hud.SUN)

	_box(ui, LEVELS, DEEP, 24, RIM, 1)
	for i in Hud.LEVELS.size():
		var active: bool = game.difficulty == i
		if active:
			_box(ui, level(i).grow(-4), PAPER, 20)
		ui.center(level(i).get_center().x, 680, Hud.LEVELS[i], 16, DEEP if active else Hud.WHITE)
	ui.text_at(466, 669, "LB / RB" if pad else "Q / E", 15, Hud.AQUA, Hud.BOLD, 3)
	ui.text_at(466, 690, "Dificultad", 15, Hud.WHITE, Hud.BOLD, 3)
	_box(ui, MODE, DEEP, 24, Hud.AQUA, 2)
	var about: String = MODES[game.mode][1]
	if game.mode == "trial" and game.trial.peek(game.selected) > 0.0:
		about = "Récord de %s   %s" % [Hud.NAMES[game.selected], ui.timer(game.trial.peek(game.selected))]
	ui.center(MODE.get_center().x, 670, MODES[game.mode][0], 21, Hud.SUN)
	ui.center(MODE.get_center().x, 690, about, ui.fit(about, 14, 232), PAPER, Hud.BOLD)
	ui.center(MODE.position.x + 21, 684, "‹", 32, Hud.SUN)
	ui.center(MODE.end.x - 21, 684, "›", 32, Hud.SUN)
	var help := "X  Modo        BACK  Controles        L3  Ajustes" if pad else "T  Modo        O  Controles        F2  Ajustes        M  Sonido"
	ui.center(640, 714, help, 13, PAPER, Hud.BOLD, 3)
	_box(ui, Rect2(START.position + Vector2.DOWN * 4, START.size), Color("e48226"), 26)
	_box(ui, START, Hud.SUN, 26, Color("fff7a4"), 2)
	_box(ui, Rect2(899, 657, 72, 32), DEEP, 16)
	ui.center(935, 679, "A" if pad else "ENTER", 16)
	ui.center(1044, 682, MODES[game.mode][2], 27, DEEP)
	for x in [1107, 1119]:
		ui.draw_polyline([Vector2(x, 665), Vector2(x + 8, 673), Vector2(x, 681)], DEEP, 5, true)


static func _roster(ui) -> void:
	_gradient(ui, Rect2(0, 0, 1280, 390), Color("04244ae8"), Color("064962cf"))
	_gradient(ui, Rect2(0, 390, 1280, 330), Color("064962cf"), Color("031735fa"))
	for id in Hud.NAMES.size():
		_card(ui, id)


static func _card(ui, id: int) -> void:
	var rect := card(id)
	var origin := rect.position
	var element: int = Affinity.types(Species.ELEMENTS[id], id, 1)[0]
	var tint: Color = Hud.COLORS[id]
	ui.draw_set_transform(origin)
	_landscape(ui, id, element, tint)
	var gallery = ui.game.get("gallery")
	if gallery and gallery.texture:
		# La criatura asoma un poco por encima de la tarjeta. Los textos van delante.
		ui.draw_set_transform(origin + Vector2(134, 107), 0.0, Vector2(1.0, 0.22))
		ui.disc(Vector2.ZERO, 34, Color(DEEP, 0.55))
		ui.draw_set_transform(Vector2.ZERO)
		gallery.draw_body(ui, id, 0, Rect2(origin + Vector2(78, -6), Vector2(122, 115)))
	else:
		ui.portrait({"character": id, "stage": 1}, origin + Vector2(128, 51), 0.84)
	ui.draw_set_transform(origin)
	ui.text_at(13, 29, "%02d" % (id + 1), 21, Hud.WHITE, Hud.SPEED, 4)
	_box(ui, Rect2(169, 9, 70, 24), DEEP, 12)
	ui.center(204, 26, Affinity.NAMES[element], 13, PAPER, Hud.BOLD)
	var name: String = Hud.NAMES[id]
	ui.text_at(13, 90, name, ui.fit(name, 23, 73, Hud.SPEED), Hud.WHITE, Hud.SPEED, 4)
	var routes := PackedStringArray()
	for key in Map.routes_for(id, 1):
		if key not in ["land", "leaf"]:
			routes.append(Map.ROUTES[key].name.capitalize())
	ui.text_at(14, 109, " / ".join(routes), 15, tint, Hud.BOLD, 5)
	_icon(ui, origin + Vector2(217, 88), element)
	_box(ui, rect, Color.TRANSPARENT, 15, Color("c1ecffce"), 2)


# Postales de la isla en coordenadas locales de tarjeta.
static func _landscape(ui, id: int, element: int, tint: Color) -> void:
	var sky: Color = [Color("118bbe"), Color("ab456d"), Color("1461c9"), Color("573caa")][element]
	var light: Color = [Color("afffda"), Color("ffcb69"), Color("87faff"), Color("ffce81")][element]
	sky = sky.lerp(tint, 0.38)
	light = light.lerp(tint, 0.25)
	_box(ui, Rect2(Vector2.ZERO, CARD.size), DEEP, 15)
	_box(ui, Rect2(0, 0, 248, 80), sky, 15)
	_gradient(ui, Rect2(0, 15, 248, 54), sky, light)
	var sun := Vector2(48 + id % 4 * 7, 43)
	ui.disc(sun, 27, Color(light, 0.24))
	ui.disc(sun, 20, Color(light, 0.48))
	ui.disc(sun, 14, Color("fffbcf"))
	for i in 3:
		ui.plate(4 + i * 20, 38 + i * 6, 46, 3, Color("ffffff90"), 7)
	# Dos crestas y la orilla a contraluz.
	var peak := 195 + id % 3 * 10
	ui.draw_colored_polygon([Vector2(0, 48), Vector2(27, 55), Vector2(41, 47), Vector2(78, 64),
		Vector2(157, 57), Vector2(peak, 36), Vector2(232, 53), Vector2(248, 45),
		Vector2(248, 79), Vector2(0, 79)], sky.darkened(0.35))
	if element == Affinity.FIRE:
		ui.draw_polyline([Vector2(peak, 36), Vector2(peak - 14, 46), Vector2(peak - 7, 47),
			Vector2(peak - 33, 65)], Color("ff7938"), 5, true)
		ui.draw_line(Vector2(peak - 8, 47), Vector2(peak - 33, 65), Hud.SUN, 2, true)
	else:
		ui.draw_colored_polygon([Vector2(peak, 36), Vector2(peak + 11, 51), Vector2(peak - 2, 46),
			Vector2(peak - 9, 53), Vector2(peak - 7, 46), Vector2(peak - 23, 55)], light)
	ui.draw_colored_polygon([Vector2(0, 54), Vector2(21, 64), Vector2(49, 61), Vector2(83, 72),
		Vector2(171, 71), Vector2(213, 59), Vector2(248, 56), Vector2(248, 82), Vector2(0, 82)], DEEP.lerp(sky, 0.4))
	match element:
		Affinity.WIND:
			for x in [9, 21, 232, 241]:
				var y: int = 34 + x % 14
				ui.draw_colored_polygon([Vector2(x, y), Vector2(x + 8, 65), Vector2(x - 9, 65)], Color("10605c"))
				ui.draw_colored_polygon([Vector2(x, y), Vector2(x, 58), Vector2(x - 7, 59)], Color("4cbb82"))
		Affinity.WATER:
			_gradient(ui, Rect2(0, 57, 248, 25), Color("57eeff"), Color("0764bb"))
			ui.draw_colored_polygon([Vector2(181, 38), Vector2(181, 60), Vector2(167, 60)], PAPER)
			ui.draw_colored_polygon([Vector2(183, 41), Vector2(183, 60), Vector2(193, 60)], Hud.SUN)
			ui.plate(169, 62, 24, 4, DEEP, 4)
		Affinity.ELECTRIC:
			ui.draw_polyline([Vector2(84, 5), Vector2(65, 29), Vector2(78, 26), Vector2(49, 62)], Hud.WHITE, 3, true)
	_gradient(ui, Rect2(0, 66, 248, 37), Color(DEEP, 0), DEEP)
	for i in 3:
		ui.plate(151 + i * 9, 74 + i * 6, 51 - i * 8, 2, Color(light, 0.6 - i * 0.2), 8)


# Símbolos de Ráfaga. El texto y el dibujo distinguen el tipo incluso sin color.
static func _icon(ui, at: Vector2, element: int) -> void:
	ui.draw_set_transform(at)
	var color: Color = [Hud.AQUA, Color("ff845a"), Color("58cdff"), Hud.SUN][element]
	ui.disc(Vector2.ZERO, 21, DEEP)
	ui.draw_arc(Vector2.ZERO, 19, 0, TAU, 40, Color(color, 0.65), 1.5, true)
	match element:
		Affinity.WIND:
			ui.draw_line(Vector2(-12, -3), Vector2(7, -3), color, 3, true)
			ui.draw_arc(Vector2(7, -7), 4, -PI, PI * 0.5, 16, color, 3, true)
			ui.draw_line(Vector2(-9, 3), Vector2(3, 3), color, 3, true)
			ui.draw_arc(Vector2(3, 7), 4, -PI * 0.5, PI, 16, color, 3, true)
		Affinity.FIRE:
			ui.draw_colored_polygon([Vector2(-9, 5), Vector2(-7, -6), Vector2(-4, -2), Vector2(1, -14),
				Vector2(6, -2), Vector2(9, -5), Vector2(10, 5), Vector2(4, 12), Vector2(-4, 12)], color)
			ui.draw_colored_polygon([Vector2(-4, 8), Vector2(1, -2), Vector2(5, 8), Vector2(0, 12)], Hud.SUN)
		Affinity.WATER:
			ui.draw_colored_polygon([Vector2(-8, 0), Vector2(0, -13), Vector2(8, 0)], color)
			ui.disc(Vector2(0, 3), 8.6, color)
			ui.draw_arc(Vector2(0, 3), 5, 1.7, 3.1, 10, Hud.WHITE, 2, true)
		Affinity.ELECTRIC:
			ui.draw_colored_polygon([Vector2(1, -13), Vector2(-10, 3), Vector2(-2, 3), Vector2(-5, 14),
				Vector2(11, -3), Vector2(3, -3), Vector2(9, -13)], color)
	ui.draw_set_transform(Vector2.ZERO)


static func _selection(ui, id: int) -> void:
	var rect := card(id)
	_box(ui, rect.grow(6), Color.TRANSPARENT, 21, DEEP, 6)
	_box(ui, rect.grow(4), Color.TRANSPARENT, 19, Hud.SUN, 5)
	var check := rect.position + Vector2(57, 21)
	ui.disc(check, 11, Hud.SUN)
	ui.draw_polyline([check + Vector2(-6, 0), check + Vector2(-1, 5), check + Vector2(6, -5)], DEEP, 3, true)

	_box(ui, DETAILS, Color("06213de6"), 20, RIM, 1)
	ui.plate(139, 494, 10, 21, Hud.AQUA, 5)
	ui.text_at(158, 512, Hud.NAMES[id] + "   ·   " + Combat.LABEL[Combat.STYLE[id]] + "   %.1f m" % Combat.reach({"character": id}), 22, Hud.WHITE, Hud.SPEED)
	var open := Map.routes_for(id, 1)
	var x := 1136.0
	for key in range(open.size() - 1, -1, -1):
		var route: Dictionary = Map.ROUTES[open[key]]
		var label: String = route.name.capitalize()
		x -= Hud.BOLD.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		ui.text_at(x, 511, label, 16)
		ui.disc(Vector2(x - 11, 505), 5, route.color)
		x -= 34
	ui.text_at(x - 136, 511, "Rutas de salida", 16, Hud.AQUA)
	var extra := PackedStringArray()
	for key in Map.routes_for(id, 2):
		if key not in open:
			extra.append(Map.ROUTES[key].name.capitalize())
	for stage in Hud.FORMS.size():
		_form(ui, id, stage, " + ".join(extra))


static func _form(ui, id: int, stage: int, extra: String) -> void:
	var x := 135 + stage * 342
	var adult := stage == 2
	var ink := Hud.WHITE if adult else DEEP
	_box(ui, Rect2(x, 527, 326, 89), Color("10355e") if adult else PAPER, 14,
		[Hud.WHITE, Hud.SUN, Hud.AQUA][stage], 3 if stage == 0 else 2)
	ui.portrait({"character": id, "stage": stage}, Vector2(x + 48, 571), 0.55 + stage * 0.085)
	ui.text_at(x + 96, 567, Hud.FORMS[stage].capitalize(), 23, ink, Hud.SPEED)
	ui.text_at(x + 96, 594, ui.type_label(id, stage), 16, Hud.AQUA if adult else Color("23578b"))
	if stage == 0 or (adult and extra):
		_box(ui, Rect2(x + 201, 542, 112, 31), Hud.AQUA if adult else Hud.SUN, 15)
		ui.center(x + 257, 563, "+ " + extra if adult else "SALIDA", 15, DEEP)
	if stage > 0:
		var arrow := [Vector2(x - 14, 560), Vector2(x - 3, 571), Vector2(x - 14, 582)]
		ui.draw_polyline(arrow, DEEP, 10, true)
		ui.draw_polyline(arrow, Hud.SUN, 5, true)
