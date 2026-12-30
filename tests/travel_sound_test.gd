extends "res://tests/harness.gd"
const Map = preload("res://world/map.gd")
const Tools = preload("res://tests/audio_tools.gd")
const TICK := 1.0 / 60.0
const MODES := ["air", "dig", "water", "wire"]
var game
var fx


func run() -> void:
	game = load("res://world/world.tscn").instantiate()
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
	return {"stage": 2, "speed": 28.0, "stun": 0.0, "mode": mode, "wet": mode == "water", "height": 2.0 if mode in ["air", "wire"] else 0.0}


func ride(racer: Dictionary, ticks := 30, phase := "racing") -> Array:
	for i in ticks:
		fx.ambience("cherry", racer, TICK, phase)
	return MODES.filter(func(mode): return fx.travel_loops[mode].playing)


func steps() -> bool:
	return fx.sfx.keys().any(func(key): return key.begins_with("step_") and fx.sfx[key].playing)


func check_modes() -> void:
	for mode in MODES:
		fx.stop_audio()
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
	fx.stop_audio()
	check(ride(surfer) == ["water"] and not steps(), "surf en el río")
	surfer.mode = ""
	fx.stop_audio()
	check(ride(surfer).is_empty() and fx.sfx.step_lagoon.playing, "los demás chapotean al cruzarla")
	var stunned := hero("dig")
	stunned.stun = 0.5
	stunned.mode = ""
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


# En la isla, cada especialidad oye la suya al usarla.
func check_race() -> void:
	game.phase = "racing"
	for sample in [["air", 0, "air"], ["dig", 4, "dig"], ["", 2, "water"], ["wire", 5, "wire"]]:
		fx.stop_audio()
		var r: Dictionary = game.race.racers[0]
		r.merge({"character": sample[1], "stage": 1, "speed": 25.0, "mode": sample[0], "airborne": false, "stun": 0.0}, true)
		var route := "water" if sample[2] == "water" else "land"
		for i in 20:
			game._sounds(r, game.travel_style(r, route), route, TICK)
		check(fx.travel_loops[sample[2]].playing, "suena %s en la isla" % sample[2])
