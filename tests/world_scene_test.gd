extends "res://tests/harness.gd"
# Escena del mundo abierto: entrada desde el título, controles, HUD, rutas y salida.
# Con --captures guarda vistas en build/. Solo en el escritorio aislado de tests/windows.


func key(code: int, pressed := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	current_scene.focused = true
	current_scene._unhandled_key_input(event)


func capture(label: String) -> void:
	current_scene.ui.queue_redraw()
	await process_frame
	await process_frame
	if OS.get_cmdline_user_args().has("--captures"):
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png("res://build/mundo_" + label + ".png") == OK, "captura " + label)


# Coloca al jugador con una forma de moverse y dibuja el HUD.
func view(id: int, label: String, at: Vector2, heading: float, state: Dictionary) -> void:
	var game = current_scene
	game.selected = id
	game.restart("racing")
	var hero: Dictionary = game.race.racers[0]
	hero.merge({"pos": at, "heading": heading, "speed": 24.0, "y": game.Map.probe(at).y}, true)
	hero.merge(state, true)
	game.update_view(0.0)
	for i in 10:
		game.clock += 1.0 / 60
		game.update_view(1.0 / 60)
	check(game.actors[id].visible, label + ": corredor visible")
	check(game.camera.position.is_finite() and game.camera.position.distance_to(game.actors[id].position) < 12.0, label + ": cámara cerca")
	await capture(label)


# Ángulo entre la cámara y la espalda del jugador.
func _around(game) -> float:
	var hero: Dictionary = game.race.racers[0]
	var back: Vector3 = game.Map.world(hero.pos, 0.0) - game.camera.position
	return absf(wrapf(atan2(back.x, -back.z) - hero.heading, -PI, PI))


# Ajustes de movimiento, ratón durante la cuenta, tirón del impulso y rachas.
func _feedback(game) -> void:
	game.settings.values.zoom = 0
	game.restart("count")
	check(_around(game) < 0.02, "sin zoom de impulso la salida no gira")
	game.impulse_age = 0.1
	check(game.kick() == 0.0, "sin zoom no hay tirón")
	game.settings.values.zoom = 1
	check(game.kick() > 0.3, "tirón al recibir un impulso")
	game.restart("count")
	game.looking = true
	for i in 30:
		game.update_view(1.0 / 60)
	check(_around(game) < 0.02, "el ratón toma el control de la salida")
	game.looking = false
	game.restart("racing")
	check(game.kick() == 0.0 and game.chains == 0, "reiniciar limpia el tirón y las rachas")
	var hero: Dictionary = game.race.racers[0]
	var arches: Array = game.race.items.filter(func(item): return item.kind == "arch" and item.route == "land").slice(0, 3)
	for n in arches.size():
		game.race.events.clear()
		hero.merge({"pos": arches[n].at, "y": arches[n].y, "heading": arches[n].heading, "stun": 0.0}, true)
		game.advance({0: {}})
		check(hero.chain == n + 1, "racha %d" % (n + 1))
	check(game.chains == 1 and game.chain_age == 0.0 and game.message.begins_with("¡Racha"), "la tercera acción se celebra")
	check(game.impulse_age == 0.0 and hero.boost > 1.5, "la racha da impulso")
	for gate in game.Screen.VARIANTS:
		var line: Array = game.Screen.VARIANTS[gate][1]
		var leg: Array = game.Sim.Cup.legs[gate]
		check(line[0] == leg[0] and line[-1] == leg[-1], "la variante del control %d une sus extremos" % gate)


func run() -> void:
	var first: String = ProjectSettings.get_setting("application/run/main_scene")
	check(first == "res://world/world.tscn", "el juego abre en la isla")
	change_scene_to_file(first)
	await scene_changed
	var game = current_scene
	game.set_physics_process(false)
	# Incluso en el escritorio inactivo Windows envía ejes del mando.
	# La prueba inyecta cada pulsación y movimiento de ratón directamente.
	game.set_process_input(false)
	game.show_pad = false
	game.effects.set_muted(true)
	var preview: Vector2 = game.camera.unproject_position(game.actors[game.selected].position+Vector3.UP)
	check(Rect2(900,90,320,460).has_point(preview),"vista del personaje a la derecha del menú")
	for i in 40:
		await process_frame
	await capture("menu")
	game.show_map = true
	await capture("travesia")
	game.show_map = false
	game.show_pad = false
	game._clear_controls()
	key(KEY_D)
	key(KEY_E)
	check(game.selected == 1 and game.difficulty == 2, "elegir corredor y nivel")
	key(KEY_ENTER)
	check(game.phase == "count", "Intro empieza la cuenta")
	check(not game.actors[game.race.racers[4].character].visible,"sin rivales delante de la cámara")
	# La salida empieza de lado, gira sin saltos y queda detrás antes de correr.
	var side: float = _around(game)
	check(side > 1.2, "salida lateral: %.2f rad" % side)
	await capture("salida")
	var jump := 0.0
	for i in 150:
		game._physics_process(1.0 / 60)
		jump = maxf(jump, absf(_around(game) - side))
		side = _around(game)
		if i == 70:
			await capture("salida_orbita")
	check(game.phase == "count" and side < 0.02, "centrada antes de correr: %.3f rad" % side)
	check(jump < 0.04, "órbita suave: %.3f rad por paso" % jump)
	await capture("salida_centrada")
	for i in 35:
		game._physics_process(1.0 / 60)
	check(game.phase == "racing", "la cuenta termina")
	key(KEY_W)
	for i in 60:
		game._physics_process(1.0 / 60)
	var hero: Dictionary = game.race.racers[0]
	check(hero.speed > 15.0 and hero.pos.y > 26.0, "W acelera hacia el norte")
	key(KEY_D)
	for i in 30:
		game._physics_process(1.0 / 60)
	key(KEY_D, false)
	check(hero.heading > 0.4, "D gira a la derecha")
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_RIGHT
	button.pressed = true
	game._input(button)
	var motion := InputEventMouseMotion.new()
	motion.screen_relative = Vector2(400, 180)
	var heading: float = hero.heading
	game._input(motion)
	game.update_view(0.016)
	check(game.looking and game.look_offset.y > 0.4 and absf(game.follow - heading) > 1.0, "órbita en dos ejes")
	check(hero.heading == heading, "mirar sin cambiar de rumbo")
	button.pressed = false
	game._input(button)
	for i in 60:
		game.update_view(1.0 / 60)
	check(not game.looking and game.look_offset.length() < 0.01, "vuelve la cámara al soltar")
	key(KEY_SHIFT)
	game._physics_process(1.0 / 60)
	check(hero.mode == "air", "Mayús despega con Brasa")
	key(KEY_SPACE)
	for i in 60:
		game._physics_process(1.0 / 60)
	check(hero.y > 9.0, "Espacio sube")
	button.pressed = true
	game._input(button)
	key(KEY_ESCAPE)
	check(game.phase == "paused" and not game.looking, "Esc pausa y devuelve el cursor")
	var before: float = game.race.elapsed
	game._physics_process(1.0 / 60)
	check(game.race.elapsed == before, "la pausa detiene la carrera")
	await capture("pausa")
	key(KEY_F2)
	check(game.settings.visible, "F2 abre ajustes")
	await capture("ajustes")
	key(KEY_ESCAPE)
	check(not game.settings.visible and game.phase == "paused", "Esc cierra ajustes")
	key(KEY_ESCAPE)
	check(game.phase == "racing", "Esc continúa")

	_feedback(game)

	# El terreno no asoma por el asfalto en ningún punto de la cinta.
	var strip: Array = game.scenery.find_child("Highway", true, false).mesh.surface_get_arrays(0)
	var corners: PackedVector3Array = strip[Mesh.ARRAY_VERTEX]
	var order: PackedInt32Array = strip[Mesh.ARRAY_INDEX]
	var gap := INF
	var worst := Vector3.ZERO
	for t in range(0, order.size(), 3):
		for i in 5:
			for j in 5 - i:
				var q := corners[order[t]] * (4 - i - j) / 4.0 + corners[order[t + 1]] * i / 4.0 + corners[order[t + 2]] * j / 4.0
				var clear: float = q.y - game.Map.probe(Vector2(q.x, -q.z), true).y
				if clear < gap:
					gap = clear
					worst = q
	check(gap > 0.0, "terreno %.3f m bajo el asfalto en %s" % [gap, worst.round()])
	print("asfalto: %.3f m sobre el terreno en el punto más justo" % gap)
	var arch: Vector2 = game.Map.CHAINS[0][1][0]
	var start: Vector2 = game.Map.START
	await view(1, "arco", arch - (arch - start).normalized() * 13.0, game.Map.bearing(start, arch), {"chain": 2, "chain_left": 3.2})
	var orchard: Array = game.Map.ORCHARD
	await view(4, "huerto", orchard[1].lerp(orchard[2], 0.2), game.Map.bearing(orchard[1], orchard[2]), {"stage": 1, "gate": 6, "chain": 3, "chain_left": 4.0})
	var ridge: Array = game.Map.RIDGE
	await view(8, "cresta", ridge[0].lerp(ridge[1], 0.3), game.Map.bearing(ridge[0], ridge[1]), {"stage": 1, "gate": 15})
	await view(1, "oeste", Vector2(-922, 233), -0.94, {"stage": 1, "gate": 7})
	await view(2, "este", Vector2(791, 660), 1.38, {"stage": 2, "gate": 15})
	await view(0, "horizonte", Vector2(-300, 420), -1.2, {"mode": "air", "y": 34.0})
	await view(0, "ensenada", Vector2(60, 60), 1.35, {"mode": "air", "y": 24.0})
	await view(2, "rio", Vector2(-230, 350), -0.45, {})
	await view(1, "lava", Vector2(152, 230), 0.7, {})
	var spark: Color = game.wakes[0].multimesh.get_instance_color(0)
	if OS.get_cmdline_user_args().has("--captures"):
		check(spark.r > spark.b, "estela de fuego en la lava")
	await view(0, "vendaval", Vector2(-38, 252), -0.7, {})
	await view(5, "cable", Vector2(150, 130), 0.1, {"mode": "wire", "wire": 0, "along": 190.0, "y": game.Map.wire_point(0, 190.0).y})
	await view(7, "cielo", Vector2(15, 300), 0.0, {"mode": "air", "y": 62.0})
	await view(8, "tunel", Vector2(-95, 322), 0.0, {"mode": "dig", "y": game.Map.tunnel(Vector2(-95, 322))})
	check(game.scenery._tunnel.visible, "galería al excavar")
	var top: Vector3 = game.Map.canopies()[2].spots[3]
	await view(6, "copas", Vector2(top.x, top.z), 0.3, {"y": top.y + 1.0, "airborne": true, "hop": 3, "perch": 3})
	await view(4, "seta", Vector2(20, 226), 0.45, {})
	await view(10, "copas_norte", Vector2(-54, 477), 0.15, {"y": game.Map.canopies()[1].spots[0].y + 1.0, "airborne": true, "hop": 1, "perch": 0})
	await view(11, "pueblo", Vector2(2, 408), -1.15, {})
	await view(7, "faro", Vector2(-240, 100), -2.7, {"mode": "air", "y": 24.0})
	await view(0, "puerto", Vector2(40, -8), 0.8, {})
	# Aviso de ataque, impulso con desvío delante y evolución a mitad de giro.
	var near: Vector2 = game.Map.along(game.Map.highway(), 60.0)
	var way: float = game.Map.bearing(near, game.Map.along(game.Map.highway(), 70.0))
	await view(1, "ataque", near, way, {"incoming": {"style": 0, "element": 1, "source": 3, "remaining": 0.5, "y": 0.0, "at": near}})
	await view(8, "adulta", Vector2(20, 223), 0.3, {"stage": 2, "gate": 1})
	await view(6, "defensa", near, way, {"stage": 1, "parry": 0.38})
	await view(5, "playa", Vector2(-169,36), 1.91, {"stage": 2, "gate": 18})
	game.impulse_age = 0.12
	game.rush_mix = 1.0
	await view(1, "impulso_fuego", near, way, {"boost": 1.0})
	await view(5, "impulso_rayo", near, way, {"boost": 1.0})
	await view(2, "impulso", near, way, {"boost": 1.0})
	for i in 24:
		if i == 0:
			game.evolution_age = 0.0
			game.race.racers[0].stage = 2
		game.clock += 1.0 / 60
		game.update_view(1.0 / 60)
	await capture("evolucion")
	check(game.surge.shell.visible and not game.surge.sparks.visible, "esfera al evolucionar")
	for i in 24:
		game.clock += 1.0 / 60
		game.update_view(1.0 / 60)
	check(game.surge.sparks.visible, "la esfera estalla")
	await capture("estallido")
	for i in 50:
		game.update_view(1.0 / 60)
	check(not game.surge.shell.visible and not game.surge.sparks.visible, "la evolución termina sola")
	await view(3, "plaza", Vector2(-62, 436), -1.0, {})
	check(not game.scenery._tunnel.visible, "sin galería fuera del túnel")
	await view(9, "meta", Vector2(48, 1460), -0.85, {"stage": 2})
	await view(1, "bahia", Vector2(-34, 1046), -0.62, {})
	await view(2, "arcos", Vector2(-24, 1060), -0.35, {"y": game.Map.SEA_Y})
	await view(4, "grieta", Vector2(50, 1050), 0.2, {})
	await view(3, "cabo", Vector2(98, 1342), 0.4, {"drift": 1.0, "slide": 1.2})

	hero = game.race.racers[0]
	hero.pos = game.Map.GOAL
	game._physics_process(1.0 / 60)
	check(hero.finish == 0.0, "el cabo no permite saltarse los controles")
	hero.gate = game.Sim.Cup.legs.size() - 1
	hero.pos = game.Map.GOAL - Vector2(0, 27)
	hero.y = game.Map.probe(hero.pos).y
	hero.heading = 0.0
	hero.stun = 0.0
	hero.mode = ""
	hero.speed = 24.0
	game.focused = true
	key(KEY_W)
	for i in 30:
		game._physics_process(1.0 / 60)
	check(game.phase == "results" and game.race.rank_of(0) == 1, "llegar a la meta termina la carrera")
	check(game.sheet.sectors.size() == 3, "los tres sectores quedan cerrados en la meta")
	await capture("resultados")
	key(KEY_ESCAPE)
	check(game.phase == "title", "Esc vuelve a elegir corredor")
	unload_current_scene()
	await create_timer(0.35).timeout
