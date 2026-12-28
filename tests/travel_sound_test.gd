extends "res://tests/harness.gd"
const Race = preload("res://race.gd")
const Tools = preload("res://tests/audio_tools.gd")
const TICK := 1.0 / 60.0
const MODES := ["air", "dig", "water", "wire"]
var game
var fx


func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	fx = game.effects
	check_waves()
	check_modes()
	check_controls()
	await check_mix()
	check_race()
	if "--wav" in OS.get_cmdline_user_args():
		for mode in MODES:
			check(fx.travel_loops[mode].stream.save_to_wav("res://build/viaje_%s.wav" % mode) == OK, "guardar " + mode)
	fx.set_muted(true)
	game.queue_free()
	await create_timer(0.25).timeout


func check_waves() -> void:
	var tones := []
	var levels := []
	var quietest := INF
	for cue in ["alert", "block", "dodge", "hit"]:
		quietest = minf(quietest, Tools.peak(Tools.samples(fx.sfx[cue].stream)))
	for mode in MODES:
		var stream: AudioStreamWAV = fx.travel_loops[mode].stream
		var wave := Tools.samples(stream)
		var measured := Tools.spectrum(wave.slice(0, 6000))
		var top := Tools.peak(wave) * db_to_linear(fx.LOOP_DB)
		tones.append(measured.x)
		levels.append(measured.y)
		print("%s: %.0f Hz, %.1f dBA relativos, pico en la mezcla %.3f" % [mode, measured.x, measured.y, top])
		check(stream.loop_mode == AudioStreamWAV.LOOP_FORWARD and stream.loop_end == wave.size(), mode + ": bucle completo")
		check(top < quietest, mode + ": por debajo de los avisos")
		var jump := 0.0
		for i in range(1, wave.size()):
			jump = maxf(jump, absf(wave[i] - wave[i - 1]))
		check(absf(wave[0] - wave[-1]) <= jump, mode + ": sin chasquido al repetir")
	for i in 4:
		for j in i:
			check(maxf(tones[i] / tones[j], tones[j] / tones[i]) > 1.25, "timbre distinto en %s y %s" % [MODES[i], MODES[j]])
	check(levels.max() - levels.min() < 6.0, "volumen parecido, %.1f dB de diferencia" % (levels.max() - levels.min()))


# Un corredor en plena modalidad.
func hero(mode: String) -> Dictionary:
	var racer: Dictionary = game.race.racers[0].duplicate(true)
	racer.merge({"character": {"air": 0, "dig": 4, "water": 2, "wire": 5}.get(mode, 0), "stage": 2,
		"speed": 28.0, "distance": 300.0, "travel_left": 1.0 if mode else 0.0}, true)
	if mode == "wire":
		racer.wire = {"lane": 0.0, "height": 0.0, "duration": 1.25}
	if mode in ["air", "wire"]:
		racer.height = 2.0
	return racer


func ride(racer: Dictionary, ticks := 30, phase := "racing") -> Array:
	for i in ticks:
		fx.ambience("cherry", racer, TICK, phase)
	return MODES.filter(func(mode): return fx.travel_loops[mode].playing)


func steps() -> bool:
	return fx.sfx.keys().any(func(key): return key.begins_with("step_") and fx.sfx[key].playing)


func check_modes() -> void:
	for mode in MODES:
		fx.stop_audio()
		check(Race.travel_mode(hero(mode)) == mode, "preparar " + mode)
		check(ride(hero(mode), 1) == [mode] and fx.travel_levels[mode] < 0.5, mode + ": empieza con un fundido")
		check(ride(hero(mode)) == [mode] and fx.travel_levels[mode] == 1.0, mode + ": solo suena su modalidad")
		check(not steps(), mode + ": sin pisadas")
		check(ride(hero(""), 30).is_empty(), mode + ": se apaga al terminar")
	ride(hero("air"))
	check(ride(hero("water"), 2).size() == 2, "dos modalidades se funden al cambiar")
	check(ride(hero("water")) == ["water"], "queda la nueva")
	ride(hero(""))
	var open: float = fx.wind.volume_db
	ride(hero("dig"))
	check(fx.wind.volume_db < open - 6.0, "el viento se amortigua bajo tierra")
	var surfer := hero("water")
	surfer.travel_left = 0.0
	surfer.distance = 100.0
	surfer.lane = 10.0
	fx.stop_audio()
	check(ride(surfer) == ["water"] and not steps(), "surf libre en la laguna")
	surfer.character = 0
	fx.stop_audio()
	check(ride(surfer).is_empty() and fx.sfx.step_lagoon.playing, "los demás chapotean al cruzarla")
	var stunned := hero("dig")
	stunned.stun = 0.5
	stunned.travel_left = 0.0
	check(ride(stunned).is_empty(), "un golpe corta el sonido")


func check_controls() -> void:
	for mode in MODES:
		game.phase = "racing"
		ride(hero(mode))
		game._pause()
		check(not fx.travel_loops[mode].playing, mode + ": la pausa lo detiene")
		game.phase = game.resume_phase
		check(ride(hero(mode)) == [mode], mode + ": vuelve al continuar")
		fx.set_muted(true)
		check(not fx.travel_loops[mode].playing and ride(hero(mode)).is_empty(), mode + ": respeta el silencio")
		fx.set_muted(false)
		check(ride(hero(mode)) == [mode], mode + ": vuelve al activar el sonido")
		for phase in ["title", "count", "paused", "results"]:
			check(ride(hero(mode), 2, phase).is_empty(), mode + ": callado en " + phase)


# Salida real del bus con viento, modalidad y dos avisos a la vez.
func check_mix() -> void:
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 1.0
	AudioServer.add_bus_effect(0, capture)
	for mode in MODES:
		fx.stop_audio()
		capture.clear_buffer()
		ride(hero(mode))
		fx.sound("alert")
		fx.sound("hit")
		await create_timer(0.4).timeout
		var top := 0.0
		for frame in capture.get_buffer(capture.get_frames_available()):
			top = maxf(top, maxf(absf(frame.x), absf(frame.y)))
		check(top > 0.02 and top < 0.9, "%s: mezcla sin saturar, pico %.3f" % [mode, top])


# Una vuelta de cada tipo de corredor oye su modalidad.
func check_race() -> void:
	for id in [0, 4, 2, 5]:
		var race = Race.new(id)
		var me: Dictionary = race.racers[0]
		me.stage = 2
		var heard := {}
		for i in 1800:
			race.advance_tick({0: race._ai(0, me.distance)})
			fx.ambience(game.Track.zone_at(me.distance), me, TICK, "racing")
			var mode := Race.travel_mode(me)
			if mode:
				heard[mode] = true
				check(fx.travel_loops[mode].playing, "suena %s en carrera" % mode)
		check(heard.has(Race.travel_kind(id)), "el corredor %d usa su modalidad" % id)
