extends "res://world/screen.gd"
# La lista y las indicaciones usan el mismo lienzo y las mismas fuentes que la isla.
const ROW := Rect2(76, 118, 548, 43)
const ROW_STEP := 47
const BEGIN_BUTTON := Rect2(700, 530, 490, 65)
const EXIT_BUTTON := Rect2(1016, 34, 178, 46)
const RETRY := Rect2(910, 645, 157, 48)
const PAUSE_BUTTON := Rect2(1072, 645, 178, 48)
const LIST := Rect2(76, 604, 360, 62)
const AGAIN := Rect2(844, 604, 360, 62)
const CONTINUE_BUTTON := Rect2(844, 604, 360, 62)
const NIGHT := Color("061b39")
const BLUE := Color("13365c")
const SOFT := Color("bad9ee")
const CORAL := Color("ff896c")


static func row(index: int) -> Rect2:
	return Rect2(ROW.position + Vector2.DOWN * ROW_STEP * index, ROW.size)


func practice_click(point: Vector2) -> void:
	if EXIT_BUTTON.has_point(point):
		game.back_from_title()
	elif BEGIN_BUTTON.has_point(point):
		game.begin()
	else:
		for i in game.LESSONS.size():
			if row(i).has_point(point):
				game.pick(i)
				return


func _draw():
	super()
	if _part.is_valid() or game.settings.visible:
		return
	if game.phase == "paused":
		_button(LIST, "Lecciones", INK, WHITE)
		_button(CONTINUE_BUTTON, "Continuar", SUN, INK)


# Los nombres de las teclas pueden cambiar de longitud al reasignarlas.
func _line(x: float, y: float, value: String, px: int, width: float, tint: Color, font = BOLD):
	text_at(x, y, value, maxi(14, fit(value, px, width, font)), tint, font)


func _middle(x: float, y: float, value: String, px: int, width: float, tint: Color, font = BOLD):
	center(x, y, value, maxi(14, fit(value, px, width, font)), tint, font)


func _button(rect: Rect2, value: String, fill: Color, ink: Color):
	plate(rect.position.x, rect.position.y, rect.size.x, rect.size.y, fill, 12)
	_middle(rect.get_center().x, rect.get_center().y + 7, value, 20, rect.size.x - 30, ink, SPEED)


func _tick(at: Vector2, tint: Color):
	disc(at, 12, tint)
	draw_polyline(PackedVector2Array([at + Vector2(-6, 0), at + Vector2(-1, 5), at + Vector2(7, -5)]), NIGHT, 3.0, true)


func _instruction_lines(x: float, y: float, width: float, px: int, step: float):
	var lines: PackedStringArray = game.instructions().split("\n")
	for i in lines.size():
		_middle(x, y + step * i, lines[i], px, width, WHITE)


func world_title():
	draw_rect(Rect2(0, 0, 1280, 720), Color("03152edb"))
	draw_rect(Rect2(0, 0, 1280, 94), Color("061b39ec"))
	for i in 3:
		plate(72 + i * 3, 35 + i * 7, 32 - i * 5, 4, SUN, 2)
	text_at(113, 62, "PRÁCTICA", 38, WHITE, SPEED, 4)
	text_at(350, 43, "ISLA DEL ALBA", 16, AQUA)
	_line(350, 68, "%d de %d lecciones superadas" % [game.passed.size(), game.LESSONS.size()], 18, 430, WHITE)
	_button(EXIT_BUTTON, ("B" if game.show_pad else "ESC") + "   Volver", BLUE, WHITE)
	for i in game.LESSONS.size():
		var entry: Dictionary = game.LESSONS[i]
		var rect := row(i)
		var active: bool = i == game.lesson_index
		var done: bool = game.passed.has(entry.id)
		var ink := NIGHT if active else WHITE
		plate(rect.position.x, rect.position.y, rect.size.x, rect.size.y, SUN if active else BLUE, 10)
		var baseline := rect.position.y + 29
		text_at(rect.position.x + 23, baseline, "%02d" % (i + 1), 18, ink if active else AQUA, SPEED)
		_line(rect.position.x + 75, baseline, entry.title, 20, 399, ink, SPEED)
		var mark := Vector2(rect.end.x - 36, rect.get_center().y)
		if done:
			_tick(mark, WHITE if active else AQUA)
		else:
			draw_arc(mark, 9.0, 0.0, TAU, 28, NIGHT if active else SOFT, 2.0, true)
	plate(663, 118, 557, 507, Color("071d3df2"), 21)
	var hero: Dictionary = game.race.racers[0]
	var data: Dictionary = game.lesson()
	var id: int = hero.character
	_middle(944, 159, "LECCIÓN   %02d / %02d" % [game.lesson_index + 1, game.LESSONS.size()], 18, 460, AQUA)
	portrait(hero, Vector2(944, 235), 1.1)
	_middle(944, 324, NAMES[id] + "    •    " + FORMS[hero.stage], 21, 470, COLORS[id], SPEED)
	_middle(944, 368, data.title, 29, 492, SUN, SPEED)
	_instruction_lines(944, 412, 488, 18, 30)
	if game.site.is_empty():
		_middle(944, 482, game.reason, 16, 480, CORAL)
	elif game.passed.has(data.id):
		_middle(944, 483, "SUPERADA", 18, 440, AQUA, SPEED)
	else:
		_middle(944, 483, "PENDIENTE", 17, 440, SOFT)
	_button(BEGIN_BUTTON, ("A" if game.show_pad else "INTRO") + "    Empezar", SUN if not game.site.is_empty() else SOFT, NIGHT)
	var help := "Cruceta o stick para elegir       BACK   Controles       L3   Ajustes" if game.show_pad else "Arriba / abajo o clic para elegir       O   Controles       F2   Ajustes"
	_middle(640, 673, help, 17, 1140, WHITE)
	if game._save_failed:
		_middle(640, 700, "No se ha podido guardar el progreso en el dispositivo.", 15, 1140, CORAL)


# Indicador sobre el objeto, separado del cuerpo del corredor.
func _objective_marker():
	var target: Dictionary = game.objective()
	if target.is_empty():
		return
	var point := Map.world(target.at, target.y + 3.2)
	if game.camera.is_position_behind(point):
		return
	var at: Vector2 = game.camera.unproject_position(point)
	if not Rect2(44, 219, 1192, 316).has_point(at):
		return
	var hero: Dictionary = game.race.racers[0]
	if hero.pos.distance_to(target.at) < 3.5:
		return
	var arrow := PackedVector2Array([at + Vector2(-12, -9), at, at + Vector2(12, -9)])
	draw_polyline(arrow, INK, 10.0, true)
	draw_polyline(arrow, SUN, 5.0, true)


func _lesson_header():
	var data: Dictionary = game.lesson()
	var hero: Dictionary = game.race.racers[0]
	plate(24, 21, 1232, 118, Color("081b39ef"), 14)
	plate(46, 36, 118, 86, SUN, 10)
	_middle(105, 72, "%02d" % (game.lesson_index + 1), 33, 95, INK, SPEED)
	_middle(105, 101, "DE %02d" % game.LESSONS.size(), 16, 96, INK)
	_line(185, 59, data.title, 27, 825, SUN, SPEED)
	var lines: PackedStringArray = game.instructions().split("\n")
	for i in lines.size():
		_line(186, 90 + 28 * i, lines[i], 20, 845, WHITE)
	_middle(1131, 63, NAMES[hero.character], 23, 181, COLORS[hero.character], SPEED)
	_middle(1131, 94, FORMS[hero.stage], 16, 181, WHITE)
	_middle(1131, 118, "%d km/h" % roundi(hero.speed * 3.6), 16, 181, AQUA)
	var warning: bool = data.id == "block" and not hero.incoming.is_empty()
	var fill := Color("a83238f5") if warning else GLASS
	plate(309, 151, 662, 53, fill, 11)
	_middle(640, 186, game.progress_text(), 22, 621, WHITE if warning else AQUA, SPEED)
	if warning:
		var fraction := clampf(hero.incoming.remaining / Combat.DELAY, 0.0, 1.0)
		draw_rect(Rect2(330, 198, 620.0 * fraction, 5), SUN)


func _mouse_help() -> String:
	var extra := ""
	match game.lesson().id:
		"drift": extra = "    •    Mantén el derecho para derrapar"
		"air": extra = "    •    Mantén el derecho para volar y subir"
		"jump": extra = "    •    Derecho para saltar"
		"block": extra = "    •    Derecho para bloquear"
		"attack": extra = "    •    Derecho para atacar"
		"evolve": extra = "    •    Derecho para evolucionar"
		"dig", "water", "wire": extra = "    •    Derecho para la habilidad"
	return "Ratón izquierdo para acelerar y arrastrar para girar" + extra


func _lesson_footer():
	plate(25, 645, 875, 48, GLASS, 10)
	var help: String = "%s   Acelerar       %s   Girar" % [key_of("run"), game.controls.steer_label(true)] if game.show_pad else _mouse_help()
	_middle(462, 676, help, 16, 830, WHITE)
	_button(RETRY, ("BACK" if game.show_pad else "R") + "   Repetir", GLASS, WHITE)
	_button(PAUSE_BUTTON, ("START" if game.show_pad else "ESC") + "   Pausa", GLASS, WHITE)
	if game.status == "wait":
		plate(292, 557, 696, 62, SUN, 14)
		_middle(640, 597, "Mantén %s para empezar" % key_of("run"), 25, 650, INK, SPEED)
	elif game.status in ["done", "fail"]:
		var success: bool = game.status == "done"
		var tint := AQUA if success else CORAL
		plate(176, 529, 928, 98, Color("081b39f5"), 15)
		var heading := "¡LECCIÓN SUPERADA!" if success else "OTRO INTENTO"
		_middle(640, 567, heading, 28, 870, tint, SPEED)
		var detail: String = game.reason
		if success:
			if game.lesson_index + 1 < game.LESSONS.size():
				detail = "Siguiente    •    " + game.LESSONS[game.lesson_index + 1].title
			else:
				detail = "Has completado la última lección."
		_middle(640, 598, detail, 19, 865, WHITE)
		var fraction := clampf(game.notice_left / game.NOTICE_TIME, 0.0, 1.0)
		draw_rect(Rect2(206, 616, 868.0 * fraction, 4), tint)


func world_dashboard():
	var hero: Dictionary = game.race.racers[0]
	if game.settings.values.lines:
		if game.rush_mix > 0.02 or game.impulse_age < 0.42:
			wind_lines()
		if game.evolution_age < Surge.SECONDS:
			_gloom(Surge.gloom(game.evolution_age))
		if game.evolution_age > Surge.BREAK and game.evolution_age < Surge.BREAK + 0.45:
			_burst((game.evolution_age - Surge.BREAK) / 0.45, hero)
	if game.status in ["wait", "play"]:
		_objective_marker()
		if game.lesson().id == "drift":
			_charge(hero)
		if game.lesson().id == "attack":
			_aim(hero)
	_lesson_header()
	_lesson_footer()


func world_results():
	draw_rect(Rect2(0, 0, 1280, 720), Color("041632df"))
	plate(210, 94, 860, 444, Color("0a2548f5"), 26)
	_middle(640, 159, "ISLA DEL ALBA    /    PRÁCTICA", 23, 780, AQUA, SPEED)
	var complete: bool = game.passed.size() == game.LESSONS.size()
	var heading := "¡DOMINAS LA ISLA!" if complete else "¡ÚLTIMA LECCIÓN SUPERADA!"
	_middle(640, 239, heading, 48, 780, SUN, SPEED)
	_middle(640, 311, "%d / %d" % [game.passed.size(), game.LESSONS.size()], 52, 740, WHITE, SPEED)
	_middle(640, 352, "LECCIONES SUPERADAS", 20, 740, SOFT)
	var spacing := 61.0
	var left: float = 640.0 - (game.LESSONS.size() - 1) * spacing * 0.5
	for i in game.LESSONS.size():
		var at := Vector2(left + i * spacing, 405)
		var done: bool = game.passed.has(game.LESSONS[i].id)
		disc(at, 22, AQUA if done else BLUE)
		_middle(at.x, at.y + 7, str(i + 1), 18, 37, INK if done else SOFT, SPEED)
	var detail := "Ya puedes ponerlo en práctica en una carrera." if complete else "Vuelve a la lista para practicar las lecciones pendientes."
	_middle(640, 476, detail, 20, 770, WHITE)
	if game._save_failed:
		_middle(640, 510, "No se ha podido guardar el progreso en el dispositivo.", 16, 770, CORAL)
	_button(LIST, ("B" if game.show_pad else "ESC") + "    Lecciones", INK, WHITE)
	_button(AGAIN, ("A" if game.show_pad else "INTRO") + "    Repetir la última", SUN, INK)
