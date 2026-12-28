extends "res://hud.gd"
# Menú, marcador y resultado del circuito de práctica con el estilo del juego.
const RUNNER := Rect2(790, 590, 446, 74)
const METAL := [Color("8ba3ba"), Color("e0915a"), Color("d6e4f2"), SUN]


static func card(i: int) -> Rect2:
	return Rect2(62, 206 + i * 98, 560, 88)


func medal(pos: Vector2, rank: int, radius := 20.0):
	draw_circle(pos, radius, INK, true, -1, true)
	draw_circle(pos, radius - 4, METAL[rank] if rank else Color("33466c"), true, -1, true)
	if rank:
		draw_circle(pos, radius * 0.45, INK.lerp(METAL[rank], 0.55), true, -1, true)


func title():
	for x in range(0, 780, 4):
		var a = 0.84 * (1.0 - smoothstep(310.0, 775.0, float(x)))
		draw_rect(Rect2(x, 0, 4, 720), Color(0.018, 0.06, 0.19, a))
	text_at(62, 104, "PRÁCTICA", 78, WHITE, SPEED, 10)
	plate(62, 124, 300, 6, SUN, 7)
	text_at(66, 168, "Cuatro retos, uno por modalidad. Repite hasta el oro.", 19)
	for i in game.Challenges.LIST.size():
		var item = game.Challenges.LIST[i]
		var box := card(i)
		var active: bool = i == game.index
		plate(box.position.x, box.position.y, box.size.x, box.size.y, SUN if active else GLASS, 14)
		var ink := INK if active else WHITE
		text_at(box.position.x + 30, box.position.y + 40, "%d   %s" % [i + 1, item.title], 27, ink, SPEED)
		text_at(box.position.x + 30, box.position.y + 68, item.place, 16, ink)
		var record: Dictionary = game.best.get(item.id, {})
		text_at(box.position.x + 330, box.position.y + 40, timer(record.time) if record else "Sin marca", 19, ink)
		text_at(box.position.x + 330, box.position.y + 68, "Oro   %s" % timer(item.gold), 15, ink)
		medal(box.position + Vector2(505, 44), record.get("medal", 0))
	text_at(66, 636, "A   Empezar       LB / RB   Reto       BACK   Controles       B   Inicio" if game.show_pad \
		else "ENTER   Empezar       Q / E   Reto       O   Controles       ESC   Inicio", 18)
	plate(RUNNER.position.x, RUNNER.position.y, RUNNER.size.x, RUNNER.size.y)
	center(836, 640, "‹", 44, SUN)
	center(1189, 640, "›", 44, SUN)
	center(1013, 622, NAMES[game.selected].to_upper(), 25, COLORS[game.selected])
	center(1013, 650, "Stick   Corredor" if game.show_pad else "A / D   Corredor", 16, WHITE, BOLD)


func dashboard():
	var p = game.race.racers[0]
	var item = game.challenge()
	if p.boost > 0:
		wind_lines()
	identity(p)
	speedometer(p)
	plate(985, 26, 267, 118)
	text_at(1010, 58, item.title, 23, SUN, SPEED)
	text_at(1130, 58, timer(maxf(0.0, game.race.elapsed)), 21, AQUA)
	text_at(1010, 88, "Oro   %s" % timer(item.gold), 17)
	var status := "Choques   %d" % game.hits
	if item.orbs:
		status = "Orbes   %d / %d       " % [game.orbs, item.orbs] + status
	text_at(1010, 120, status, fit(status, 17, 225), WHITE if game.hits == 0 else Color("ff8b73"))
	var share := clampf((p.distance - item.start) / (item.end - item.start), 0, 1)
	draw_line(Vector2(443, 48), Vector2(837, 48), GLASS, 10)
	draw_line(Vector2(443, 48), Vector2(443 + 394 * share, 48), SUN, 6)
	draw_circle(Vector2(443 + 394 * share, 48), 8, WHITE)
	ability(1002, "jump", "SALTO", 0, 1, WHITE)
	ability(1102, "dash", "IMPULSO" if item.id == "water" else item.title, p.dash_cd, 3.2 if p.character == 4 else game.Race.DASH_COOLDOWN, SUN)
	if item.id == "wire" and game.Race.can_wire(p) and p.dash_cd <= 0 and game.phase == "racing":
		center(640, 238, key_of("dash") + "   /   SUBIR AL CABLE", 22, SUN, SPEED, 6)
	if game.message_left > 0:
		center(640, 200, game.message, 28, WHITE, SPEED, 8)
	if game.phase == "count" or game.race.elapsed < 2.5:
		plate(330, 74, 620, 84, GLASS, 13)
		var lines: PackedStringArray = item.text.replace("{dash}", key_of("dash")).split("\n")
		for i in lines.size():
			center(640, 107 + i * 30, lines[i], fit(lines[i], 20, 570), WHITE, BOLD)
	if game.phase == "count":
		center(640, 329, str(ceili(game.pending)), 114, SUN, SPEED, 18)


func results():
	draw_rect(Rect2(0, 0, 1280, 720), Color("0c18396b"))
	plate(332, 130, 616, 440, GLASS, 40)
	var item = game.challenge()
	var outcome: Dictionary = game.outcome
	if not outcome.passed:
		center(640, 225, "CASI", 64, SUN, SPEED)
		center(640, 300, item.miss, 22, WHITE, BOLD)
		if item.orbs:
			center(640, 340, "Orbes   %d / %d" % [game.orbs, item.orbs], 20, AQUA, BOLD)
	else:
		center(640, 215, game.Challenges.MEDALS[outcome.medal], 60, METAL[outcome.medal], SPEED)
		medal(Vector2(640, 275), outcome.medal, 36.0)
		center(640, 372, timer(outcome.time), 50, AQUA, SPEED)
		var note := "¡Nueva marca!" if outcome.record else "Tu marca   %s" % timer(game.best[item.id].time)
		center(640, 412, note, 20, WHITE, BOLD)
		var advice := "Oro conseguido" if outcome.medal == 3 else "Oro   sin choques y en %s" % timer(item.gold)
		center(640, 446, "Choques   %d       %s" % [game.hits, advice], 18, WHITE, BOLD)
	center(640, 530, "A   Repetir       X   Siguiente       B   Retos" if game.show_pad \
		else "ENTER   Repetir       N   Siguiente       ESC   Retos", 21, AQUA, BOLD)
