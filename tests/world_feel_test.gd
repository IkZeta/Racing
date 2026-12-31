extends "res://tests/harness.gd"
# Derrape, rebufo, pirueta y paso bajo los viaductos, y su respuesta en la escena:
# música por capas, sonidos, inclinación, muelle de las caídas y parón del golpe.
const Map = preload("res://world/map.gd")
const Sim = preload("res://world/sim.gd")
const Score = preload("res://world/score.gd")


func alone(id: int, at: Vector2, heading: float, speed := 23.0) -> Sim:
	var sim := Sim.new(id)
	sim.racers = [sim.racers[0]]
	sim.racers[0].merge({"pos": at, "safe": at, "y": Map.probe(at).y, "heading": heading, "speed": speed}, true)
	return sim


func drive(sim: Sim, ticks: int, order: Dictionary) -> Array:
	var seen := []
	for i in ticks:
		sim.step({0: order})
		seen += sim.events.map(func(e): return e.kind + e.note)
	return seen


func _drift() -> void:
	var spot := Vector2(0, 30)
	var plain := alone(0, spot, 0.0)
	drive(plain, 40, {"throttle": 1.0, "steer": 1.0})
	var slid := alone(0, spot, 0.0)
	var seen := drive(slid, 40, {"throttle": 1.0, "steer": 1.0, "dive": true})
	var r: Dictionary = slid.racers[0]
	check("drift" in seen and r.drift == 1.0, "frenar girando derrapa")
	check(r.heading > plain.racers[0].heading * 1.2, "el derrape cierra más la curva: %.2f y %.2f" % [r.heading, plain.racers[0].heading])
	check(r.speed > 19.0, "sin perder la velocidad: %.1f" % r.speed)
	seen = drive(slid, 1, {"throttle": 1.0})
	check("turbo1" in seen and r.boost > 0.4 and r.drift == 0.0, "soltar a media carga da el primer miniturbo: %s" % [seen])
	# Cargar del todo dando vueltas en la playa.
	slid = alone(0, spot, 0.0)
	drive(slid, 80, {"throttle": 1.0, "steer": 1.0, "dive": true})
	seen = drive(slid, 1, {"throttle": 1.0})
	check("turbo2" in seen and slid.racers[0].boost > 1.0, "carga completa: %s" % [seen])
	# Un toque no premia, frenar en recto no derrapa y saltar lo cancela.
	slid = alone(0, spot, 0.0)
	drive(slid, 8, {"throttle": 1.0, "steer": 1.0, "dive": true})
	drive(slid, 1, {"throttle": 1.0})
	check(slid.racers[0].boost == 0.0, "un toque no da impulso")
	check("drift" not in drive(alone(0, spot, 0.0), 30, {"throttle": 1.0, "dive": true}), "en recto no hay derrape")
	check("drift" not in drive(alone(0, spot, 0.0, 6.0), 10, {"throttle": 0.3, "steer": 1.0, "dive": true}), "despacio tampoco")
	slid = alone(0, spot, 0.0)
	drive(slid, 50, {"throttle": 1.0, "steer": 1.0, "dive": true})
	drive(slid, 2, {"throttle": 1.0, "steer": 1.0, "dive": true, "jump": true})
	check(slid.racers[0].drift == 0.0 and slid.racers[0].boost == 0.0, "saltar cancela sin premio")


func _draft() -> void:
	var sim := Sim.new(0)
	sim.racers = sim.racers.slice(0, 2)
	for i in 2:
		var at := Map.START + Vector2(0, 8.0 * i)
		sim.racers[i].merge({"pos": at, "safe": at, "y": Map.probe(at).y, "speed": 23.0}, true)
	var kinds := []
	for i in 70:
		sim.step({0: {"throttle": 1.0}, 1: {"throttle": 1.0}})
		kinds += sim.events.map(func(e): return [e.kind, e.source])
	check(["draft", 0] in kinds and ["draft", 1] not in kinds, "el rebufo es del que va detrás: %s" % [kinds])
	check(sim.racers[0].speed > sim.racers[1].speed + 1.0, "a rebufo se corre más")
	sim.racers[0].pos += Vector2(6, 0)
	for i in 90:
		sim.step({0: {"throttle": 1.0}, 1: {"throttle": 1.0}})
	check(sim.racers[0].draft == 0.0, "al salir de la estela se pierde")


func _trick() -> void:
	var sim := alone(0, Vector2(0, 30), 0.0)
	var r: Dictionary = sim.racers[0]
	var seen := drive(sim, 1, {"throttle": 1.0, "jump": true})
	check("jump" in seen and r.airborne, "salto")
	drive(sim, 15, {"throttle": 1.0})
	seen = drive(sim, 1, {"throttle": 1.0, "jump": true})
	check("trick" in seen and r.trick, "segundo toque: pirueta")
	seen = drive(sim, 60, {"throttle": 1.0})
	check("land" in seen and "stick" in seen and not r.trick, "al caer bien se premia: %s" % [seen])
	drive(sim, 60, {"throttle": 1.0})
	drive(sim, 1, {"throttle": 1.0, "jump": true})
	drive(sim, 15, {"throttle": 1.0})
	check("trick" not in drive(sim, 1, {"throttle": 1.0, "jump": true}), "no se encadena sin parar")
	# Caer en agua prohibida con pirueta es un rescate sin premio.
	sim = alone(1, Vector2(-224, 400), Map.bearing(Vector2(-224, 400), Vector2(-250, 400)))
	drive(sim, 1, {"throttle": 1.0, "jump": true})
	drive(sim, 10, {"throttle": 1.0})
	drive(sim, 1, {"throttle": 1.0, "jump": true})
	seen = drive(sim, 60, {"throttle": 1.0})
	check(seen.any(func(k): return k.begins_with("rescue")) and "stick" not in seen, "sin premio en el agua: %s" % [seen])


func _under() -> void:
	# Cala cruza la bahía por debajo del viaducto y Nilo por encima, en el mismo punto.
	var middle := Vector2(-80, 1110).lerp(Vector2(-30, 1040), 0.5)
	var across := Map.bearing(Vector2(-30, 1040), Vector2(-80, 1110)) + PI / 2.0
	var from := middle - Map.direction(across) * 24.0
	check(Map.zone(middle) == Map.LAND and Map.zone(middle, Map.SEA_Y) == Map.WATER, "tablero arriba y agua debajo")
	var swim := alone(2, from, across)
	var r: Dictionary = swim.racers[0]
	var high := -INF
	for i in 130:
		swim.step({0: {"throttle": 1.0}})
		high = maxf(high, r.y)
	check((r.pos - middle).dot(Map.direction(across)) > 12.0 and high < 1.0, "pasa por debajo sin saltar al tablero: %.1f m" % high)
	var walk := alone(0, Vector2(-30, 1040), Map.bearing(Vector2(-30, 1040), Vector2(-80, 1110)))
	drive(walk, 90, {"throttle": 1.0})
	check(walk.racers[0].y > 6.0 and Map.zone(walk.racers[0].pos) == Map.LAND, "por encima se sigue corriendo")


func _music() -> void:
	var lengths := {}
	for name in Score.STEMS:
		var stream := Score.wave(name, true)
		check(stream != null and stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, name + " se repite")
		if stream:
			lengths[roundi(stream.get_length() * stream.mix_rate)] = true
	check(lengths.size() == 1, "las pistas duran lo mismo: %s" % [lengths.keys()])
	for key in Score.SOUNDS:
		check(Score.wave(Score.SOUNDS[key]) != null, "sonido " + key)
	var calm := Score.tension({"stage": 1, "boost": 0.0}, 9, 1300.0)
	var last := Score.tension({"stage": 2, "boost": 0.5}, 1, 200.0)
	check(calm < 0.4 and last > 0.95, "tensión de %.2f a %.2f" % [calm, last])
	check(Score.blend("title", 0.0)[1] == 0.0 and Score.blend("racing", last)[2] > Score.blend("racing", calm)[2], "la melodía entra con la tensión")


func _scene() -> void:
	var game = load("res://world/world.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.settings.values = game.settings.DEFAULTS.duplicate()
	game.focused = true
	check(game.score.player.bus == "Rafaga_music" and game.effects.sfx.turbo1.bus == "Rafaga_effects", "buses de la música y los efectos")
	game.restart("racing")
	game._physics_process(1.0 / 60)
	check(game.score.player.playing, "suena la música")
	var hero: Dictionary = game.race.racers[0]
	hero.merge({"pos": Vector2(0, 40), "y": Map.probe(Vector2(0, 40)).y, "speed": 23.0}, true)
	game.held = {KEY_W: true, KEY_D: true, KEY_S: true}
	for i in 40:
		game._physics_process(1.0 / 60)
	check(hero.drift == 1.0 and game.surge.grit.visible and game.score.skid.playing, "derrape con chispas y roce")
	check(game.feel[0].yaw > 0.3, "el cuerpo se cruza")
	game.held = {KEY_W: true}
	for i in 3:
		game._physics_process(1.0 / 60)
	check(not game.surge.grit.visible and not game.score.skid.playing and hero.boost > 0.0, "al soltar, miniturbo")
	# Caída con muelle y polvo.
	hero.merge({"airborne": true, "y": hero.y + 9.0, "vertical": -8.0}, true)
	var low := 0.0
	for i in 60:
		game._physics_process(1.0 / 60)
		low = minf(low, game.feel[0].squash)
	check(low < -0.05 and absf(game.feel[0].squash) < 0.03, "aplasta %.2f y se recupera" % low)
	# Cuesta: el cuerpo sigue la pendiente de la bajada al istmo.
	hero.merge({"pos": Vector2(11, 935), "heading": 0.2, "airborne": false, "mode": "", "speed": 24.0, "y": Map.probe(Vector2(11, 935)).y}, true)
	for i in 12:
		game._physics_process(1.0 / 60)
	check(game.feel[0].pitch < -0.06, "se inclina cuesta abajo: %.2f" % game.feel[0].pitch)
	# El golpe detiene la imagen tres fotogramas.
	game.hold = 0.05
	var before: float = game.race.elapsed
	game._physics_process(1.0 / 60)
	check(game.race.elapsed == before, "parón del golpe")
	for i in 5:
		game._physics_process(1.0 / 60)
	check(game.race.elapsed > before, "y continúa")
	# Los orbes seguidos suben de tono.
	game.race.training = true
	game.chime_age = 9.0
	var pitches := []
	for i in 3:
		game.race.events.clear()
		var orb: Dictionary = game.race.items.filter(func(item): return item.kind == "orb")[i + 3]
		hero.merge({"pos": orb.at, "y": orb.y, "airborne": false, "mode": ""}, true)
		game.advance({0: {"throttle": 0.0}})
		pitches.append(game.effects.sfx.pickup.pitch_scale)
	check(pitches[0] == 1.0 and pitches[1] > 1.0 and pitches[2] > pitches[1], "cadena de orbes: %s" % [pitches])
	game.effects.set_muted(true)
	game._physics_process(1.0 / 60)
	check(not game.score.player.playing, "M calla también la música")
	game.queue_free()
	await create_timer(0.3).timeout


func run() -> void:
	_drift()
	_draft()
	_trick()
	_under()
	_music()
	await _scene()
