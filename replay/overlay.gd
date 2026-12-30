extends "res://world/screen.gd"
# Panel del reproductor. Usa solo el estilo y las funciones de dibujo de hud.gd.
const BAR := Rect2(150, 672, 800, 8)
const BAR_AREA := Rect2(140, 658, 820, 36)
const PLAY := Rect2(40, 646, 86, 56)
const ROWS := Rect2(24, 60, 216, 24)


static func speed_rect(i: int) -> Rect2:
	return Rect2(980 + i * 88, 652, 84, 44)


static func row_rect(row: int) -> Rect2:
	return Rect2(ROWS.position + Vector2(0, row * ROWS.size.y), ROWS.size)


# Puestos originales ordenados por clasificación.
func standings() -> Array:
	var sim = game.playback.race
	var slots := range(sim.racers.size())
	slots.sort_custom(func(a, b): return sim.rank_of(a) < sim.rank_of(b))
	return slots


func _draw():
	if _part.is_valid():
		_part.call()
		return
	if game.playback == null:
		return
	if not game.playback.ready:
		draw_rect(Rect2(0, 0, 1280, 720), Color("0c183997"))
		center(640, 340, "PREPARANDO REPETICIÓN", 38, SUN, SPEED, 9)
		plate(440, 372, 400, 12, INK, 4)
		plate(440, 372, maxf(12.0, 400.0 * game.playback.progress()), 12, AQUA, 4)
		return
	var sim = game.playback.race
	var p = sim.racers[game.hero]
	plate(24, 24, 216, 32)
	text_at(44, 47, "REPETICIÓN", 18, SUN, SPEED)
	var order := standings()
	for row in order.size():
		var slot: int = order[row]
		var r = sim.racers[slot]
		var box := row_rect(row)
		plate(box.position.x, box.position.y, box.size.x, box.size.y - 2, Color("235172") if slot == game.hero else GLASS, 5)
		text_at(box.position.x + 14, box.position.y + 17, "%d.º" % (row + 1), 15, COLORS[r.character], SPEED)
		text_at(box.position.x + 58, box.position.y + 17, NAMES[r.character], 15)
		text_at(box.position.x + 138, box.position.y + 17, timer(r.finish) if r.finish > 0.0 else FORMS[r.stage], 13, WHITE)
	plate(960, 24, 296, 108)
	text_at(982, 56, NAMES[p.character].to_upper(), 25, COLORS[p.character], SPEED)
	text_at(1130, 56, "%d km/h" % roundi(p.speed * 3.6), 21, WHITE, SPEED)
	text_at(982, 84, "Meta a %d m     %s" % [ceili(sim.remaining(p)), FORMS[p.stage]], 17)
	text_at(982, 114, state(p), 17, AQUA)
	_island(sim)
	if game.message_left > 0:
		center(640, 147, game.message, 28, WHITE, SPEED, 8)
	if game.notice:
		center(640, 40, game.notice, 17, SUN, BOLD, 6)
	if game.phase != "racing":
		center(640, 330, "FIN" if game.playback.position() >= game.playback.total else "PAUSA", 54, SUN, SPEED, 9)
	_timeline()


func state(p) -> String:
	if p.finish > 0.0:
		return "En meta"
	if p.stun > 0.0:
		return "Aturdido"
	var route := Sim.route(p)
	if route != "land":
		return Map.ROUTES[route].name
	if not p.incoming.is_empty():
		return "Le atacan"
	return "Turbo" if p.boost > 0.0 else "Energía %d %%" % int(p.energy) if p.stage < 2 else "Corriendo"


# Los doce en la isla. El elegido, más grande y con borde blanco.
func _island(sim):
	var area := Rect2(1132, 156, 110, 220)
	world_map(area, Map.ROUTES.keys())
	for slot in sim.racers.size():
		var r: Dictionary = sim.racers[slot]
		if slot != game.hero:
			disc(spot(area, r.pos), 4, INK)
			disc(spot(area, r.pos), 3, COLORS[r.character])
	var me := spot(area, sim.racers[game.hero].pos)
	disc(me, 7, WHITE)
	disc(me, 5, COLORS[sim.racers[game.hero].character])


func _timeline():
	var playback = game.playback
	plate(24, 640, 1232, 68)
	var middle := PLAY.get_center()
	plate(PLAY.position.x, PLAY.position.y + 4, PLAY.size.x, PLAY.size.y - 8, SUN)
	if game.phase == "racing":
		draw_rect(Rect2(middle - Vector2(11, 12), Vector2(8, 24)), INK)
		draw_rect(Rect2(middle + Vector2(3, -12), Vector2(8, 24)), INK)
	else:
		draw_colored_polygon(PackedVector2Array([middle + Vector2(-9, -13), middle + Vector2(14, 0), middle + Vector2(-9, 13)]), INK)
	var share: float = playback.position() / float(playback.total)
	draw_rect(BAR, Color("3c5279"))
	draw_rect(Rect2(BAR.position, Vector2(BAR.size.x * share, BAR.size.y)), AQUA)
	for slot in playback.finishes:
		var x: float = BAR.position.x + BAR.size.x * playback.finishes[slot] / playback.total
		draw_rect(Rect2(x - 1, BAR.position.y - 5, 2, 18), COLORS[playback.race.racers[slot].character])
	draw_circle(BAR.position + Vector2(BAR.size.x * share, BAR.size.y * 0.5), 9, WHITE)
	text_at(150, 662, "%s  /  %s" % [timer(playback.position() * Sim.TICK), timer(playback.total * Sim.TICK)], 14)
	var help := "A  Pausa     Cruceta  ±5 s y corredor     LB / RB  Velocidad     B  Inicio" if game.show_pad \
		else "ESPACIO  Pausa     ← →  ±5 s     , .  Paso     A / D  Corredor     1 2 3  Velocidad     ESC  Inicio"
	text_at(330, 662, help, 13, Color("b4c6d9"))
	text_at(150, 699, game.file.get_file() if game.file else "Carrera de muestra", 13, Color("b4c6d9"))
	for i in game.SPEEDS.size():
		var box := speed_rect(i)
		var active: bool = game.SPEEDS[i] == game.speed
		plate(box.position.x, box.position.y, box.size.x, box.size.y, AQUA if active else INK)
		center(box.get_center().x, box.get_center().y + 7, ["0,5×", "1×", "2×"][i], 19, INK if active else WHITE)
