extends "res://tests/harness.gd"
# Capas de velocidad: ondas, mezcla por velocidad, superficie y modalidad, pausa,
# silencio, saturación y doce corredores.
const Mix = preload("res://audio/speed_mix.gd")
const Race = preload("res://race.gd")
const Tools = preload("res://tests/audio_tools.gd")
const TICK := 1.0 / 60.0
var game
var mix


func pack(changes := {}, near := false) -> Array:
	var racers: Array = Race.new().racers
	for i in range(1, 12):
		racers[i].distance = 300.0 + (i * 0.8 if near else 100.0 + i * 20.0)
		racers[i].speed = 26.0
	racers[0].merge({"distance": 300.0, "speed": 26.0, "stage": 2}, true)
	racers[0].merge(changes, true)
	return racers


func ride(racers: Array, ticks: int, phase := "racing", zone := "cherry") -> Dictionary:
	for i in ticks:
		mix.update(racers, zone, TICK, phase)
	return mix.levels.duplicate()


func playing() -> int:
	return mix.players.values().filter(func(p): return p.playing).size() + int(mix.whoosh.playing)


func check_waves() -> void:
	var quietest := INF
	for cue in ["alert", "block", "dodge", "hit"]:
		quietest = minf(quietest, Tools.peak(Tools.samples(game.effects.sfx[cue].stream)))
	var total := 0.0
	var tones := []
	for layer in Mix.LAYERS:
		var stream: AudioStreamWAV = mix.players[layer].stream
		var wave := Tools.samples(stream)
		var tone := Tools.spectrum(wave.slice(0, 3000)).x
		total += Tools.peak(wave)
		tones.append(tone)
		print("%s: %.0f Hz, pico %.3f" % [layer, tone, Tools.peak(wave)])
		var jump := 0.0
		for i in range(1, wave.size()):
			jump = maxf(jump, absf(wave[i] - wave[i - 1]))
		check(absf(wave[0] - wave[-1]) <= jump and stream.loop_end == wave.size(), layer + ": bucle sin chasquido")
	var gust := Tools.samples(mix.whoosh.stream)
	total += Tools.peak(gust)
	check(absf(gust[0]) < 0.001 and absf(gust[-1]) < 0.001, "arranque sin golpe al empezar ni al acabar")
	check(total < quietest, "todo a la vez queda por debajo del aviso más bajo: %.3f y %.3f" % [total, quietest])
	check(tones[2] < tones[0] * 0.7 and tones[1] > tones[0] * 1.15, "tres timbres distintos: %s" % [tones])
	print("Pico de todas las capas %.3f, aviso más bajo %.3f" % [total, quietest])


func check_levels() -> void:
	var last := -1.0
	for speed in [0.0, 10.0, 18.0, 24.0, 30.0, 36.0]:
		var goal: float = Mix.targets(pack({"speed": speed})).rush
		check(goal >= last and goal <= 1.0, "más aire a más velocidad: %.0f m/s" % speed)
		last = goal
	check(Mix.targets(pack({"speed": 0.0})).values().max() < 0.01, "en silencio al estar parado")
	var plain: float = Mix.targets(pack()).rush
	var air: Dictionary = Mix.targets(pack({"travel_left": 0.6, "height": 2.0}))
	var dig: Dictionary = Mix.targets(pack({"character": 4, "travel_left": 0.6}))
	check(air.rush > plain * 1.1 and dig.rush < plain * 0.2, "más aire en vuelo, casi nada bajo tierra")
	# La superficie la decide la simulación, esté donde esté el agua.
	var bay := {"distance": 128.0, "lane": 14.0}
	check(Race.lagoon(pack(bay)[0]), "preparar el agua")
	var swim: float = Mix.targets(pack(bay)).foam
	var surf: float = Mix.targets(pack(bay.merged({"character": 2}))).foam
	check(swim > 0.8 and surf > 0.3 and surf < swim, "espuma en el agua, más discreta con surf")
	check(Mix.targets(pack()).foam == 0.0 and Mix.targets(pack(bay.merged({"height": 1.0}))).foam == 0.0, "sin espuma en seco ni al saltar")


func check_transition() -> void:
	mix.stop()
	var racers := pack()
	ride(racers, 1)
	check(mix.levels.rush < 0.35, "entra con un fundido")
	var cruise := ride(racers, 120)
	check(not mix.whoosh.playing, "sin arranque a velocidad constante")
	racers[0].boost = 1.0
	racers[0].speed = 34.0
	var before := ride(racers, 1)
	var biggest: float = before.rush - cruise.rush
	check(mix.whoosh.playing, "el impulso suena al empezar")
	mix.whoosh.stop()
	for i in 60:
		racers[0].boost = maxf(0.0, racers[0].boost - TICK)
		var now := ride(racers, 1)
		biggest = maxf(biggest, absf(now.rush - before.rush))
		before = now
	check(not mix.whoosh.playing, "una sola vez por impulso")
	check(before.rush > cruise.rush + 0.15 and biggest < 0.08, "sube de forma progresiva: %.3f por paso" % biggest)
	racers[0].speed = 26.0
	racers[0].boost = 0.0
	var soon := ride(racers, 12)
	var later := ride(racers, 90)
	check(soon.rush > later.rush + 0.05, "y baja más despacio de lo que subió")
	check(absf(later.rush - cruise.rush) < 0.02, "hasta el nivel de antes")
	# Impulsos encadenados no amontonan arranques.
	var gusts := 0
	mix.whoosh.stop()
	for i in 24:
		racers[0].boost = 1.0 if i % 4 == 0 else 0.0
		ride(racers, 1)
		gusts += int(mix.whoosh.playing)
		mix.whoosh.stop()
	check(gusts == 1, "un arranque en 0,4 s: %d" % gusts)


func check_crowd() -> void:
	var alone: float = Mix.targets(pack()).pack
	var racers := pack({}, true)
	var all: float = Mix.targets(racers).pack
	var one := pack()
	one[1].distance = 300.8
	var single: float = Mix.targets(one).pack
	check(alone == 0.0 and single > 0.3 and all > single and all <= 1.0, "rivales: %.2f, %.2f y %.2f" % [alone, single, all])
	one[1].lane = 14.0
	check(Mix.targets(one).pack == 0.0, "un rival en la otra ruta no se oye")
	racers[0].boost = 1.0
	racers[0].merge({"distance": 128.0, "lane": 14.0, "speed": 40.0}, true)
	for i in range(1, 12):
		racers[i].merge({"distance": 128.0 + i * 0.2, "lane": 14.0, "boost": 1.0}, true)
	mix.stop()
	var top := ride(racers, 240)
	check(top.values().all(func(v): return v <= 1.0) and top.values().min() > 0.9, "doce juntos en el agua: %s" % top)
	check(playing() <= 4 and mix.get_child_count() == 4, "cuatro voces como máximo")
	for player in mix.players.values():
		check(player.volume_db <= 0.001 and player.pitch_scale > 0.5 and player.pitch_scale < 1.3, "volumen y tono acotados")


func check_silence() -> void:
	for phase in ["title", "count", "paused", "results"]:
		ride(pack({}, true), 30)
		check(playing() > 0, "sonando antes de " + phase)
		ride(pack(), 1, phase)
		check(playing() == 0, "en silencio en " + phase)
	ride(pack({}, true), 30)
	mix.muted = true
	check(playing() == 0, "silencio inmediato")
	ride(pack({"boost": 1.0}), 30)
	check(playing() == 0, "sigue en silencio")
	mix.muted = false
	# En pausa main.gd deja de llamar a la vista. La mezcla se calla sola.
	ride(pack({}, true), 30)
	mix._process(Mix.PATIENCE * 0.5)
	check(playing() > 0, "un tirón corto no la corta")
	mix._process(Mix.PATIENCE)
	check(playing() == 0, "se calla si nadie la actualiza")
	ride(pack({"boost": 1.0}), 1)
	check(not mix.whoosh.playing, "volver de la pausa no dispara el arranque")


# Carrera de doce en la escena principal.
func check_main() -> void:
	mix = game.speed_mix
	game.selected = 1
	game.restart("racing")
	game.focused = true
	var heard := {}
	var spent := 0
	for i in 60 * 25:
		game.phase = "racing"
		var player: Dictionary = game.race.racers[0]
		var jump: bool = player.distance >= 68.0 and player.distance < 110.0 and player.lane <= 6.0
		game.advance(TICK, {"throttle": 1.0, "dash": i % 90 == 0, "jump": jump, "steer": 1.0 if i < 400 else 0.0})
		game.update_view(TICK)
		var from := Time.get_ticks_usec()
		mix.update(game.race.racers, "coast", 0.0, "racing")
		spent += Time.get_ticks_usec() - from
		for layer in mix.levels:
			heard[layer] = maxf(heard.get(layer, 0.0), mix.levels[layer])
		heard.whoosh = maxf(heard.get("whoosh", 0.0), float(mix.whoosh.playing))
	check(heard.rush > 0.4 and heard.pack > 0.3 and heard.foam > 0.3 and heard.whoosh == 1.0, "todo se oye en una carrera: %s" % heard)
	print("update: %.1f us de media" % (spent / 1500.0))
	game._toggle_mute()
	check(playing() == 0, "el silencio detiene la mezcla de inmediato")
	game._toggle_mute()
	for i in 10:
		game.update_view(TICK)
	check(playing() > 0, "suena antes de pausar")
	game._pause()
	check(playing() == 0, "la pausa corta la mezcla sin esperar al próximo cuadro")
	game.phase = game.resume_phase
	for i in 10:
		game.update_view(TICK)
	game.restart("title")
	check(playing() == 0, "en silencio en el menú")


# Una carrera de ejemplo por capas, para escucharlas: -- --wav
func save_waves() -> void:
	for layer in mix.players:
		check(mix.players[layer].stream.save_to_wav("res://build/velocidad_%s.wav" % layer) == OK, "guardar " + layer)
	check(mix.whoosh.stream.save_to_wav("res://build/velocidad_arranque.wav") == OK, "guardar arranque")


func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var from := Time.get_ticks_msec()
	mix = Mix.new()
	print("Preparar las ondas: %d ms" % (Time.get_ticks_msec() - from))
	root.add_child(mix)
	mix.set_process(false)
	check_waves()
	check_levels()
	check_transition()
	check_crowd()
	check_silence()
	if "--wav" in OS.get_cmdline_user_args():
		save_waves()
	var own = mix
	own.stop()
	check_main()
	own.queue_free()
	game.effects.set_muted(true)
	game.queue_free()
	await create_timer(0.25).timeout
