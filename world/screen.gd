extends "res://hud.gd"
# HUD y menú del mundo abierto. Reutiliza las piezas de dibujo de hud.gd.
const Map = preload("res://world/map.gd")
const Sim = preload("res://world/sim.gd")
const Combat = preload("res://world/combat.gd")
const Surge = preload("res://world/surge.gd")
const Menu = preload("res://world/runner_menu.gd")
const DETOUR := 130.0
const REPLAY := Rect2(460, 604, 360, 62)
# Variantes del trazado por control: nombre y camino.
const VARIANTS := {6: ["Huerto", Map.ORCHARD], 15: ["Cresta", Map.RIDGE]}
const ORDER := ["water", "lava", "wind", "wire", "air", "dig", "leaf", "land"]


# Los corredores se guardan por especie.
func hero_node():
	return game.actors[game.race.racers[0].character]


func _draw():
	if _part.is_valid():
		_part.call()
	elif game.settings.visible:
		game.settings.paint(self)
	elif game.phase == "title":
		world_title()
		if game.controls_menu.visible:
			game.controls_menu.paint(self)
	elif game.phase == "results":
		world_results()
	elif game.phase == "paused":
		draw_rect(Rect2(0, 0, 1280, 720), Color("0c183997"))
		center(640, 310, "PAUSA", 70, SUN, SPEED, 9)
		center(640, 387, "START   Continuar       BACK   Reiniciar       B   Salir" if game.show_pad else "ESC   Continuar       R   Reiniciar       Q   Salir", 24, WHITE, BOLD, 6)
		center(640, 430, "L3   Ajustes" if game.show_pad else "F2   Ajustes", 20, AQUA, BOLD, 6)
	else:
		world_dashboard()


# De metros en el mapa a píxeles dentro del recuadro.
func spot(area: Rect2, p: Vector2) -> Vector2:
	return area.position + Vector2((p.x - Map.ORIGIN.x) / (Map.COLS * Map.CELL), 1.0 - (p.y - Map.ORIGIN.y) / (Map.ROWS * Map.CELL)) * area.size


func world_map(area: Rect2, open: Array, bold := false):
	draw_rect(area.grow(5), INK)
	draw_texture_rect(game.scenery.minimap, area, false)
	var road := PackedVector2Array()
	for p in Map.highway():
		road.append(spot(area,p))
	draw_polyline(road, INK, 7.0 if bold else 3.5, true)
	draw_polyline(road, Map.ROUTES.land.color, 4.0 if bold else 2.0, true)
	for leg in Map.LEGS:
		if leg[0] == "land" and leg[1] not in Map.TRAILS:
			continue
		var mine: bool = leg[0] in open
		if not mine and not bold:
			continue
		var line := PackedVector2Array()
		for p in leg[1]:
			line.append(spot(area, p))
		if mine:
			draw_polyline(line, INK, 6.0 if bold else 3.0, true)
		draw_polyline(line, Color(Map.ROUTES[leg[0]].color, 1.0 if mine else 0.22), 3.5 if bold else 1.5, true)
	if bold:
		for leg in Sim.Cup.legs:
			var path := PackedVector2Array()
			for node in leg:
				path.append(spot(area, node))
			draw_polyline(path, INK, 6, true)
			draw_polyline(path, SUN, 3, true)
			disc(path[-1], 4, WHITE)
	disc(spot(area, Map.START), 6 if bold else 4, AQUA)
	disc(spot(area, Map.GOAL), 9 if bold else 6, INK)
	disc(spot(area, Map.GOAL), 7 if bold else 4.5, SUN)


func world_title():
	Menu.paint(self)
	if not game.show_map:
		return
	# Vista opcional del trazado y del modelo actual, con los mismos controles.
	var shade := Color("050f30e6")
	var clear := Color(shade, 0)
	draw_rect(Rect2(0, 0, 706, 720), shade)
	draw_polygon([Vector2(706, 0), Vector2(988, 0), Vector2(988, 720), Vector2(706, 720)],
		[shade, clear, clear, shade])
	var id: int = game.selected
	var open := Map.routes_for(id, 1)
	var later := Map.routes_for(id, 2)
	var area := Rect2(24, 132, 532, 418)
	world_map(area, open, true)
	center(spot(area, Map.GOAL).x, spot(area, Map.GOAL).y - 15, "CABO", 19, SUN, SPEED, 6)
	center(spot(area, Map.START).x + 56, spot(area, Map.START).y + 6, "SALIDA", 17, AQUA, SPEED, 6)
	text_at(581, 125, NAMES[id], 36, WHITE, SPEED, 6)
	text_at(582, 156, type_label(id, 1), 18, COLORS[id])
	for i in ORDER.size():
		var key: String = ORDER[i]
		var info: Dictionary = Map.ROUTES[key]
		var y := 180 + i * 54
		var mine := key in open
		var grows := key in later and not mine
		plate(574, y, 310, 44, GLASS)
		plate(574, y, 14, 44, info.color if mine else Color(info.color, 0.35), 4)
		text_at(596, y + 29, info.name, 17, WHITE if mine else Color("b3c2db"), SPEED)
		var note: String = "Abierta" if mine else ("Al ser adulta" if grows else "Solo " + info.who)
		text_at(720, y + 28, note, fit(note, 15, 148), AQUA if mine else (SUN if grows else Color("b3c2db")))


func world_dashboard():
	var sim = game.race
	var p: Dictionary = sim.racers[0]
	if game.settings.values.lines and (game.rush_mix > 0.02 or game.impulse_age < 0.42):
		wind_lines()
	if game.evolution_age < Surge.SECONDS and game.settings.values.lines:
		_gloom(Surge.gloom(game.evolution_age))
	if game.evolution_age > Surge.BREAK and game.evolution_age < Surge.BREAK + 0.45 and game.settings.values.lines:
		_burst((game.evolution_age - Surge.BREAK) / 0.45, p)
	if game.phase == "racing" and game.settings.values.tips:
		_detour(p)
	identity(p)
	if game.phase == "count":
		# La cuenta deja libres las siluetas y la salida lateral.
		center(640, 165, str(ceili(game.pending)), 112, SUN, SPEED, 16)
		plate(350, 566, 580, 112 if not game.show_pad else 85, GLASS, 14)
		center(640, 602, "Mantén %s para correr y sigue las flechas" % key_of("run"), 23, WHITE, BOLD, 5)
		center(640, 634, "%s al girar para derrapar     ·     %s en el aire para pirueta" % [key_of("brake"), key_of("jump")], 17, AQUA, BOLD, 4)
		if not game.show_pad:
			center(640, 661, "Mantén el botón derecho y mueve el ratón para mirar", 16, WHITE, BOLD, 4)
		return
	_flare(p)
	speedometer(p)
	plate(922, 26, 144, 82)
	if game.mode == "trial":
		_gap()
	else:
		# El puesto crece un instante al adelantar.
		center(980, 82, "%d.º" % sim.rank_of(0), 42 + roundi(16.0 * (1.0 - smoothstep(0.0, 0.5, game.pass_age))), WHITE if game.pass_age < 0.16 else SUN)
		text_at(1017, 84, "/6", 17)
	plate(1065, 26, 186, 82)
	center(1158, 58, timer(sim.elapsed), 21, AQUA)
	center(1158, 92, "PASO %d / %d" % [p.gate + 1, Sim.Cup.legs.size()], 18, SUN)
	_compass(p)
	_minimap(sim, p)
	_paths(p)
	_chain(p)
	_meter(p)
	var travel: String = game.Species.travel_kind(p.character)
	var wire: bool = Sim.can_wire(p)
	var label: String = "CABLE" if wire or p.mode == "wire" else ("BAJAR" if p.mode == "air" else ("SALIR" if p.mode == "dig" else (TRAVEL[travel] if travel in ["air", "dig"] else "IMPULSO")))
	ability(936, "block", "BLOQUEO", p.block_cd, Combat.BLOCK_COOLDOWN, AQUA)
	ability(1202, "attack", Combat.LABEL[Combat.STYLE[p.character]], p.attack_cd, Combat.cooldown(p), Color("ff885b"))
	ability(1102, "dash", label, 0.0 if wire or p.mode != "" or travel in ["air", "dig"] else p.dash_cd, Sim.DASH_COOLDOWN, SUN)
	ability(1014, "jump", "SUBIR" if p.mode == "air" else "SALTO", 0, 1, WHITE)
	if game.phase == "racing":
		_aim(p)
		_charge(p)
	if not p.incoming.is_empty():
		_warning(p)
	elif game.message_left > 0.0:
		center(640, 168, game.message, 27, WHITE, SPEED, 8)
	elif wire:
		center(640, 168, key_of("dash") + "   /   SUBIR AL CABLE", 22, SUN, SPEED, 7)


# Noche violeta que se cierra desde los bordes mientras se evoluciona.
# El elemento envuelve el velocímetro mientras dura el impulso.
func _flare(p):
	var power: float = game.rush_mix
	if power < 0.05:
		return
	var at := Vector2(110, 610)
	var kind: int = Map.Affinity.types(Map.Species.ELEMENTS[p.character], p.character, p.stage)[0]
	var time: float = game.clock
	match kind:
		Map.Affinity.ELECTRIC:
			for k in 9:
				var a := TAU * k / 9.0 + floorf(time * 14.0) * 1.7
				var bolt := PackedVector2Array()
				for j in 6:
					bolt.append(at + Vector2.from_angle(a + j * 0.13) * (86.0 + 40.0 * power * fposmod(sin(k * 78.2 + j * 37.7 + floorf(time * 14.0) * 12.9) * 4375.8, 1.0)))
				draw_polyline(bolt, Color("ffd84a", 0.55 * power), 7.0, true)
				draw_polyline(bolt, Color("fffbd6", power), 2.5, true)
		_:
			var tones: Array = {
				Map.Affinity.FIRE: [Color("ff4a1c"), Color("ff9a22"), Color("ffe474")],
				Map.Affinity.WATER: [Color("1c8fe0"), Color("49cdf5"), Color("e4ffff")],
			}.get(kind, [Color("22b8a0"), Color("7ff0d8"), Color("f2fff8")])
			# Lenguas curvas que suben por la izquierda y por encima del dial.
			for layer in 3:
				for k in 13:
					var a := lerpf(PI * 0.86, PI * 1.92, k / 12.0)
					var beat := 0.55 + 0.45 * sin(time * (11.0 + k % 3) + k * 2.1 + layer)
					var high := (54.0 - 15.0 * layer) * power * beat * (1.0 if k % 2 else 0.68)
					var lean := 0.24 if kind == Map.Affinity.FIRE else 0.42
					var base := 82.0
					# Dos triángulos: con la llama casi apagada el cuadrilátero se cruza y no se puede triangular.
					var shoulder := at + Vector2.from_angle(a + lean * 0.35) * (base + high * 0.62)
					var foot := at + Vector2.from_angle(a + 0.17) * base
					var tint := PackedColorArray([Color(tones[layer], power * 0.9)])
					tint.resize(3)
					tint.fill(tint[0])
					for third in [at + Vector2.from_angle(a - 0.17) * base, at + Vector2.from_angle(a + lean) * (base + high + 2.0)]:
						draw_primitive(PackedVector2Array([third, shoulder, foot]), tint, PackedVector2Array())


func _gloom(power: float):
	if power <= 0.01:
		return
	var middle := Vector2(640, 380)
	var dark := Color("1c0a4a")
	for k in 40:
		var a := TAU * k / 40.0
		var b := TAU * (k + 1) / 40.0
		var ring := []
		for reach in [120.0, 420.0, 860.0]:
			ring.append([middle + Vector2.from_angle(a) * reach, middle + Vector2.from_angle(b) * reach])
		for n in 2:
			var inner := Color(dark, [0.12, 0.62][n] * power)
			var outer := Color(dark, [0.62, 0.86][n] * power)
			draw_polygon([ring[n][0], ring[n][1], ring[n + 1][1], ring[n + 1][0]], [inner, inner, outer, outer])


# Onda que sale del corredor al romperse la esfera.
func _burst(u: float, p):
	var at: Vector2 = game.camera.unproject_position(hero_node().position + Vector3.UP)
	var tint: Color = COLORS[p.character].lerp(WHITE, 0.35)
	var radius := 90.0 + 560.0 * sqrt(u)
	draw_arc(at, radius, 0.0, TAU, 80, Color(tint, 0.4 * (1.0 - u)), 34.0 * (1.0 - u) + 2.0, true)
	draw_arc(at, radius, 0.0, TAU, 80, Color(WHITE, 0.85 * (1.0 - u)), 3.0, true)
	for k in 26:
		var ray := Vector2.from_angle(k * 2.4)
		draw_line(at + ray * radius * 0.45, at + ray * radius * (0.75 + 0.12 * sin(k * 5.0)), Color(tint, 0.6 * (1.0 - u)), 3.0, true)


# Carga del derrape junto al corredor y rebufo de quien va delante.
func _charge(p):
	if p.drift != 0.0:
		var level := int(p.slide >= Sim.DRIFT_LEVELS[0]) + int(p.slide >= Sim.DRIFT_LEVELS[1])
		var tint: Color = [WHITE, Color("4fd8ff"), Color("ff8a2a")][level]
		var at: Vector2 = game.camera.unproject_position(hero_node().position + Vector3.UP * 0.9) + Vector2(-96.0 * p.drift, 0)
		draw_arc(at, 23, 0, TAU, 40, INK, 9, true)
		draw_arc(at, 23, -PI / 2, -PI / 2 + TAU * clampf(p.slide / Sim.DRIFT_LEVELS[1], 0.02, 1.0), 40, tint, 5, true)
	if p.draft > 0.2:
		var full: bool = p.draft >= Sim.DRAFT_TIME
		center(640, 600, "¡REBUFO!" if full else "REBUFO", 18, SUN if full else WHITE, SPEED, 6)
		draw_rect(Rect2(580, 608, 120, 5), INK)
		draw_rect(Rect2(580, 608, 120.0 * clampf(p.draft / Sim.DRAFT_TIME, 0.0, 1.0), 5), SUN if full else AQUA)


# Rival al que apunta Ráfaga.
func _aim(p):
	var index := Combat.target(game.race.racers, 0) if p.attack_cd == 0.0 and p.stun == 0.0 else -1
	if index < 0:
		return
	var rival: Dictionary = game.race.racers[index]
	var actor = game.actors[rival.character]
	var point: Vector3 = actor.position + Vector3.UP * 2.6
	if rival.mode == "wire" and Combat.STYLE[p.character] == Combat.SHOT:
		center(640, 284, "%s   DISPARAR AL CABLE" % key_of("attack"), 18, SUN, SPEED, 5)
	if not actor.visible or not game.camera.is_position_in_frustum(point):
		return
	var tip: Vector2 = game.camera.unproject_position(point)
	if tip.y < 150 or tip.y > 560:
		return
	var chevron := PackedVector2Array([tip + Vector2(-9, -6), tip, tip + Vector2(9, -6)])
	draw_polyline(chevron, INK, 8, true)
	draw_polyline(chevron, Color("ff885b"), 4, true)
	center(tip.x, tip.y - 14, key_of("attack"), 15, WHITE, BOLD, 5)


func _warning(p):
	var shot: Dictionary = p.incoming
	var clear := Combat.miss(p, game.race.racers[shot.source]) >= Combat.DODGE
	var tint := AQUA if clear else Color("ff715b")
	var tip: String = "Sigue así" if clear else game.controls.steer_label(game.show_pad) + "    Esquivar"
	if not clear and p.block_cd <= 0.0:
		tip += "       " + key_of("block") + "    Bloquear"
	if shot.has("cable") and not clear:
		tip = key_of("jump") + "   Soltar cable" + ("     " + key_of("block") + "   Bloquear" if p.block_cd <= 0.0 else "")
	var f := clampf(shot.remaining / Combat.WINDUP[shot.style], 0.0, 1.0)
	var pulse := 0.5 + 0.5 * sin(f * 20.0)
	var bearing := wrapf(Map.bearing(p.pos, game.race.racers[shot.source].pos) - game.follow, -PI, PI)
	var pivot := Vector2(640, 377)
	var side := Vector2.UP.rotated(bearing)
	var radius := 104.0 + 34.0 * f
	var tip_at := pivot + side * radius
	draw_arc(pivot, radius, bearing - 2.02, bearing - 1.12, 24, INK, 11, true)
	draw_arc(pivot, radius, bearing - 2.02, bearing - 1.12, 24, tint, 5 + pulse * 3, true)
	draw_colored_polygon([tip_at - side * 13, tip_at + side.orthogonal() * 12, tip_at - side.orthogonal() * 12], tint)
	center(640, 245, "%.2f s" % shot.remaining, 20, tint, SPEED, 6)
	plate(441, 142, 398, 77, GLASS, 13)
	plate(441, 142, 19, 77, tint, 13)
	center(640, 173, "FUERA DE ALCANCE" if clear else Combat.LABEL[shot.style] + " DE " + NAMES[game.race.racers[shot.source].character].to_upper(), 23, tint)
	center(640, 201, tip, fit(tip, 17, 370), WHITE, BOLD)
	draw_rect(Rect2(465, 215, 350.0 * clampf(shot.remaining / Combat.WINDUP[shot.style], 0.0, 1.0), 4), tint)


# Desvíos que salen de los nudos de delante: metros, y qué hace falta para entrar.
static func detours(p: Dictionary, heading: float) -> Array:
	var found := {}
	var open := Sim.routes(p)
	var later := Map.routes_for(p.character, 2)
	for leg in Map.LEGS:
		var kind: String = leg[0]
		if kind == "land" or kind == Sim.route(p):
			continue
		var door: Vector2 = leg[1][1] if kind == "leaf" else leg[1][0]
		var gap: float = p.pos.distance_to(door)
		if gap > DETOUR or gap < 4.0 or absf(wrapf(Map.bearing(p.pos, door) - heading, -PI, PI)) > 0.9:
			continue
		var state := "open" if kind in open else ("grow" if kind in later else "shut")
		if state != "shut" and (not found.has(kind) or gap < found[kind].gap):
			found[kind] = {"kind": kind, "gap": gap, "at": door, "state": state}
	var list := found.values()
	list.sort_custom(func(a, b): return a.gap < b.gap)
	return list.slice(0, 2)


# Tarjetas bajo el minimapa y una marca pequeña sobre la entrada.
func _detour(p):
	var y := 366.0
	for sign in detours(p, game.follow):
		var info: Dictionary = Map.ROUTES[sign.kind]
		var ready: bool = sign.state == "open"
		var close: bool = sign.gap < 45.0 and ready
		plate(1072, y, 180, 50, SUN if close else GLASS, 9)
		plate(1072, y, 12, 50, info.color, 5)
		text_at(1096, y + 22, info.name.to_upper(), 17, INK if close else WHITE, SPEED)
		text_at(1096, y + 41, "%d m" % roundi(sign.gap) if ready else "%s  Evoluciona" % key_of("evolve"), 15, INK if close else AQUA, BOLD)
		y += 58.0
		var point: Vector3 = Map.world(sign.at, Map.probe(sign.at).y + 5.5)
		if not game.camera.is_position_in_frustum(point):
			continue
		var tip: Vector2 = game.camera.unproject_position(point)
		if not Rect2(250, 130, 800, 420).has_point(tip):
			continue
		var size := lerpf(13.0, 8.0, clampf(sign.gap / DETOUR, 0.0, 1.0))
		for k in 2:
			var r := size + 3.0 - 3.0 * k
			draw_colored_polygon(PackedVector2Array([tip + Vector2(-r, -r), tip + Vector2(r, -r), tip + Vector2(0, r)]), INK if k == 0 else info.color)


# Flecha hacia la meta respecto al rumbo del corredor.
func _compass(p):
	var angle := wrapf(Map.bearing(p.pos, Sim.Cup.goal(p)) - game.follow, -PI, PI)
	var pivot := Vector2(640, 74)
	disc(pivot, 40, GLASS)
	draw_arc(pivot, 38, 0, TAU, 48, SUN, 2.5, true)
	draw_set_transform(pivot, angle)
	draw_colored_polygon([Vector2(0, -29), Vector2(15, 16), Vector2(0, 7), Vector2(-15, 16)], SUN)
	draw_set_transform(Vector2.ZERO)
	var name: String = Sim.Cup.NAMES[p.gate]
	if p.gate == Sim.Cup.legs.size() - 1:
		name = "META"
	center(640, 132, "%s  ·  %d m" % [name.to_upper(), roundi(p.pos.distance_to(Sim.Cup.goal(p)))], 16, SUN, SPEED, 5)
	if p.spark > 0.0 and p.stage < 2:
		center(440, 83, "+%.0f  EXP" % p.earned, 17, AQUA, SPEED, 5)
	if p.gate in Sim.BEACH and p.mode == "" and Map.shore(p.pos) < 33.0:
		center(640, 233, "ARENA FIRME   +27 %", 20, AQUA, SPEED, 6)


func _minimap(sim, p):
	var area := Rect2(1055, 122, 210, 165)
	world_map(area, Sim.routes(p))
	var route := PackedVector2Array()
	for node in Sim.Cup.legs[p.gate]:
		route.append(spot(area, node))
	draw_polyline(route, INK, 5, true)
	draw_polyline(route, SUN, 2.8, true)
	if VARIANTS.has(p.gate):
		var other := PackedVector2Array()
		for node in VARIANTS[p.gate][1]:
			other.append(spot(area, node))
		draw_polyline(other, INK, 5, true)
		draw_polyline(other, AQUA, 2.8, true)
		plate(1055, 297, 210, 26, GLASS, 6)
		draw_line(Vector2(1070, 310), Vector2(1088, 310), AQUA, 3.0, true)
		text_at(1096, 315, "%s: ruta alternativa" % VARIANTS[p.gate][0], 14, AQUA)
	disc(route[-1], 6, INK)
	disc(route[-1], 4, SUN)
	for i in range(sim.racers.size()-1, -1, -1):
		var r: Dictionary = sim.racers[i]
		if i > 0 and r.finish > 0.0:
			continue
		var at := spot(area, r.pos)
		if i == 0:
			draw_set_transform(at, p.heading)
			draw_colored_polygon([Vector2(0, -10), Vector2(7, 7), Vector2(-7, 7)], INK)
			draw_colored_polygon([Vector2(0, -7), Vector2(4.5, 5), Vector2(-4.5, 5)], WHITE)
			draw_set_transform(Vector2.ZERO)
		else:
			disc(at, 3.6, INK)
			disc(at, 2.6, game.colors[i])


# Diferencia con el fantasma. Sin récord previo se indica que esta carrera marcará el primero.
func _gap():
	if game.trial.record.is_empty():
		center(994, 60, "SIN", 17, AQUA)
		center(994, 88, "RÉCORD", 20, SUN)
		return
	var gap: float = game.trial.gap(game.race)
	center(994, 52, "RÉCORD", 14, AQUA)
	center(994, 88, "%+.2f" % gap, 29, SUN if gap <= 0.0 else Color("ff8f7a"))


# Rutas que admite este corredor. La que está usando queda resaltada.
func _paths(p):
	var open := Sim.routes(p)
	var now := Sim.route(p)
	for i in open.size():
		var info: Dictionary = Map.ROUTES[open[i]]
		var active: bool = open[i] == now
		plate(62, 122 + i * 30, 158, 26, info.color if active else GLASS, 6)
		plate(62, 122 + i * 30, 10, 26, info.color, 3)
		text_at(82, 141 + i * 30, info.name, 15, INK if active else WHITE, SPEED)


# Racha en curso: tres marcas y el tiempo para la siguiente acción.
# Hasta lograr la primera, los consejos explican cómo se encadena.
func _chain(p):
	var live: bool = p.chain_left > 0.0
	var won: bool = live and p.chain == 3
	var teach: bool = game.settings.values.tips and game.chains == 0 and game.race.elapsed < 25.0
	if not live and not teach:
		return
	var flash := 1.0 - smoothstep(0.0, 0.6, game.chain_age)
	var tint := SUN if won else AQUA
	plate(62, 392, 226, 60, GLASS.lerp(SUN, 0.35 * flash), 9)
	text_at(82, 415, "¡RACHA!" if won else "RACHA", 17, SUN if live else WHITE, SPEED)
	for k in 3:
		var at := Vector2(204 + k * 26, 409)
		disc(at, 9.0 + 3.0 * flash, INK)
		disc(at, 6.5 + 3.0 * flash, tint if live and k < p.chain else Color("425579"))
	var tip := "Une 3: arcos, orbes, piruetas"
	if won:
		tip = "Impulso y aliento extra"
	elif live and p.chain == 2:
		tip = "¡Una más y hay impulso!"
	text_at(80, 436, tip, fit(tip, 14, 196), WHITE)
	if live:
		draw_rect(Rect2(80, 443, 192, 4), INK)
		draw_rect(Rect2(80, 443, 192.0 * clampf(p.chain_left / Sim.CHAIN_TIME, 0.0, 1.0), 4), tint)


func _meter(p):
	if p.mode == "wire":
		center(640, 642, "CORRIENTE    ·    %s  SOLTAR" % key_of("jump"), 17, SUN, SPEED, 5)
		return
	if game.Species.travel_kind(p.character) not in ["air", "dig"]:
		return
	var tint := SUN if p.breath > 0.3 else Color("ff715b")
	plate(520, 652, 240, 30, GLASS, 8)
	draw_rect(Rect2(534, 663, 212, 8), INK)
	draw_rect(Rect2(534, 663, 212 * p.breath, 8), tint if p.mode in ["air", "dig"] else AQUA)
	var title_text := "VUELO" if game.Species.travel_kind(p.character) == "air" else "AIRE BAJO TIERRA"
	if p.mode == "air":
		title_text = "%s  ↑    %s  ↓     %d m" % [key_of("jump"), key_of("brake"), roundi(p.y)]
	center(640, 644, title_text, 16, WHITE, SPEED, 5)


func world_results():
	if game.mode == "trial":
		trial_results()
		return
	for y in range(0, 720, 6):
		draw_rect(Rect2(0, y, 1280, 6), Color(0.02, 0.09, 0.22, 0.62 + 0.26 * y / 720.0))
	var sim = game.race
	var hero: Dictionary = sim.racers[0]
	var sheet = game.sheet
	var rank: int = sim.rank_of(0)
	text_at(92, 82, "ISLA DEL ALBA", 30, WHITE, SPEED, 6)
	text_at(1010, 78, LEVELS[game.difficulty] + "   /   TRAVESÍA", 17, AQUA)
	# Ficha propia: puesto, tiempo, sectores y cifras de la carrera.
	plate(76, 104, 520, 470, GLASS, 26)
	portrait(hero, Vector2(516, 184), 1.15)
	text_at(120, 196, "%d.º" % rank, 82, SUN, SPEED, 8)
	text_at(262, 160, "¡VICTORIA!" if rank == 1 else ("¡PODIO!" if rank <= 3 else "¡META!"), 32, SUN if rank <= 3 else WHITE, SPEED)
	text_at(264, 192, "de 6   •   " + NAMES[hero.character], 18)
	text_at(110, 268, timer(hero.finish), 54, WHITE, SPEED, 6)
	var best: int = sheet.fastest()
	for i in sheet.sectors.size():
		var split: Dictionary = sheet.sectors[i]
		var info: Dictionary = Map.ROUTES[split.route]
		var y: int = 294 + i * 52
		plate(100, y, 466, 44, Color("235172") if i == best else Color("14294d"), 8)
		plate(100, y, 12, 44, info.color, 4)
		text_at(130, y + 30, str(i + 1), 24, info.color, SPEED)
		text_at(166, y + 29, info.name, 20, WHITE, SPEED)
		if i == best and sheet.sectors.size() == sheet.SECTORS:
			text_at(330, y + 29, "MEJOR", 15, SUN)
		text_at(462, y + 30, "%.2f s" % split.time, 21, SUN if i == best else WHITE)
	var facts := [["%d" % roundi(sheet.top * 3.6), "km/h máx."], [str(sheet.strikes), "aciertos"], [str(sheet.chain), "copas seguidas"], [str(sheet.passes), "adelantamientos"]]
	for i in facts.size():
		center(148 + i * 122, 500, facts[i][0], 32, AQUA, SPEED)
		center(148 + i * 122, 528, facts[i][1], fit(facts[i][1], 15, 116), WHITE, BOLD)
	# Clasificación en directo: los rivales siguen corriendo.
	plate(628, 104, 576, 470, GLASS, 26)
	text_at(664, 142, "CLASIFICACIÓN", 22, WHITE, SPEED)
	text_at(1030, 141, "Tiempo o distancia", 15, AQUA)
	for i in sim.racers.size():
		var r: Dictionary = sim.racers[i]
		var place: int = sim.rank_of(i)
		var y: int = 112 + place * 64
		if i == 0:
			plate(646, y, 536, 32, SUN, 9)
		var ink := INK if i == 0 else WHITE
		center(676, y + 24, str(place), 21, ink)
		portrait(r, Vector2(716, y + 17), 0.31)
		text_at(744, y + 23, NAMES[r.character], 18, ink)
		var x := 850.0
		for key in ORDER:
			if r.used.has(key):
				plate(x, y + 10, 20, 13, Map.ROUTES[key].color, 4)
				x += 23
		text_at(1080, y + 23, timer(r.finish) if r.finish > 0 else "%d m" % ceili(sim.remaining(r)), 18, ink)
	plate(76, 604, 360, 62, INK, 14)
	center(256, 643, ("B" if game.show_pad else "ESC") + "    ELEGIR CORREDOR", 20)
	plate(844, 604, 360, 62, SUN, 14)
	center(1024, 644, ("A" if game.show_pad else "ENTER") + "    REPETIR  ›", 23, INK)
	if game.saved_path:
		plate(REPLAY.position.x, REPLAY.position.y, REPLAY.size.x, REPLAY.size.y, INK, 14)
		center(640, 643, ("Y" if game.show_pad else "V") + "    VER REPETICIÓN", 20)


func trial_results():
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.02, 0.09, 0.22, 0.72))
	var hero: Dictionary = game.race.racers[0]
	var trial = game.trial
	plate(330, 90, 620, 484, GLASS, 26)
	center(640, 146, "¡NUEVO RÉCORD!" if trial.new_record else "CONTRARRELOJ", 40, SUN, SPEED, 6)
	center(640, 182, NAMES[hero.character], 20, COLORS[hero.character])
	center(640, 262, timer(hero.finish), 64, WHITE, SPEED, 7)
	if trial.unsaved:
		center(640, 302, "No se ha podido guardar la marca en el disco.", 18, Color("ff8f7a"), BOLD)
	elif trial.previous > 0.0:
		var gap: float = hero.finish - trial.previous
		center(640, 302, "%+.2f s sobre tu marca de %s" % [gap, timer(trial.previous)], 19, AQUA if gap < 0.0 else Color("ff8f7a"), BOLD)
	else:
		center(640, 302, "Primera marca guardada. La próxima vez correrá tu fantasma.", 17, AQUA, BOLD)
	var old: Array = trial.record.get("sectors", [])
	for i in game.sheet.sectors.size():
		var split: Dictionary = game.sheet.sectors[i]
		var info: Dictionary = Map.ROUTES[split.route]
		var y: int = 334 + i * 58
		plate(372, y, 536, 48, Color("14294d"), 8)
		plate(372, y, 12, 48, info.color, 4)
		text_at(404, y + 32, "%d   %s" % [i + 1, info.name], 20, WHITE, SPEED)
		text_at(664, y + 32, "%.2f s" % split.time, 21, SUN)
		if i < old.size():
			var gap: float = split.time - old[i]
			text_at(790, y + 32, "%+.2f" % gap, 20, AQUA if gap <= 0.0 else Color("ff8f7a"))
	plate(76, 604, 360, 62, INK, 14)
	center(256, 643, ("B" if game.show_pad else "ESC") + "    ELEGIR CORREDOR", 20)
	plate(844, 604, 360, 62, SUN, 14)
	center(1024, 644, ("A" if game.show_pad else "ENTER") + "    REPETIR  ›", 23, INK)
