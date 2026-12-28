extends "res://tests/harness.gd"
const Track = preload("res://track.gd")
const ZONES := ["coast", "cherry", "cave", "volcano"]
const CUES := ["alert", "block", "dodge", "hit", "attack", "evolve", "finish"]
const TICK := 1.0 / 60.0
var game
var capture := AudioEffectCapture.new()


func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	check_waves()
	check_steps()
	check_controls()
	await check_mix()
	if "--wav" in OS.get_cmdline_user_args():
		save_waves()
	game.effects.set_muted(true)
	game.queue_free()
	await create_timer(0.25).timeout


func samples(key: String) -> PackedFloat32Array:
	var data: PackedByteArray = game.effects.sfx[key].stream.data
	var wave := PackedFloat32Array()
	for i in range(0, data.size(), 2):
		wave.append(data.decode_s16(i) / 32768.0)
	return wave


func peak(wave: PackedFloat32Array) -> float:
	var top := 0.0
	for value in wave:
		top = maxf(top, absf(value))
	return top


# Con una DFT de bandas logarítmicas: x es la frecuencia media ponderada por energía
# e y el volumen en decibelios con ponderación A, relativo entre pisadas.
func spectrum(wave: PackedFloat32Array) -> Vector2:
	var total := 0.0
	var sum := 0.0
	var heard := 0.0
	for band in 320:
		var hz := 50.0 * pow(160.0, band / 319.0)
		var bin := Vector2.ZERO
		for i in wave.size():
			bin += Vector2.from_angle(TAU * hz * i / 22050.0) * wave[i]
		# El ancho de cada banda crece con su frecuencia.
		var power := bin.length_squared() * hz
		total += power
		sum += power * log(hz)
		var f := hz * hz
		var weight := 12194.0 ** 2 * f * f / ((f + 20.6 ** 2) * (f + 12194.0 ** 2)
			* sqrt((f + 107.7 ** 2) * (f + 737.9 ** 2))) * 1.2589
		heard += power * weight * weight
	return Vector2(exp(sum / total), 10.0 * log(heard) / log(10.0))


func check_waves() -> void:
	var tones := {}
	var levels := []
	var quietest := INF
	for cue in CUES:
		quietest = minf(quietest, peak(samples(cue)))
	for zone in ZONES:
		var wave := samples("step_" + zone)
		var top := peak(wave)
		var measured := spectrum(wave)
		tones[zone] = measured.x
		levels.append(measured.y)
		print("%s: %.0f ms, %.0f Hz, %.1f dBA relativos, pico %.3f" %
			[zone, wave.size() / 22.05, measured.x, measured.y, top])
		check(top < 0.95, zone + ": sin recorte")
		check(top * db_to_linear(game.effects.STEP_DB) < quietest, zone + ": por debajo de los avisos")
		check(absf(wave[0]) < 0.001 and absf(wave[-1]) < 0.001, zone + ": sin chasquido en los extremos")
	check(levels.max() - levels.min() < 3.0, "volumen percibido parecido, %.1f dB de diferencia" % (levels.max() - levels.min()))
	for i in 4:
		for j in i:
			var ratio: float = tones[ZONES[i]] / tones[ZONES[j]]
			check(maxf(ratio, 1.0 / ratio) > 1.25, "timbre distinto en %s y %s" % [ZONES[i], ZONES[j]])


func playing() -> Array:
	return ZONES.filter(func(zone): return game.effects.sfx["step_" + zone].playing)


func hero(changes := {}) -> Dictionary:
	return {"speed": 30.0, "height": 0.0, "stun": 0.0, "stage": 0}.merged(changes, true)


# Medio segundo de carrera en una zona.
func walk(zone: String, runner := hero(), phase := "racing") -> Array:
	game.effects.stop_audio()
	for i in 30:
		game.effects.ambience(zone, runner, TICK, phase)
	return playing()


func check_steps() -> void:
	var seen := {}
	for s in range(0, 800, 10):
		seen[Track.zone_at(s)] = true
	check(seen.size() == 4 and seen.has_all(ZONES), "cada zona del circuito tiene su pisada")
	for zone in ZONES:
		check(walk(zone) == [zone], zone + ": solo suena su superficie")
	var pitches := []
	for stage in 3:
		walk("cave", hero({"stage": stage}))
		pitches.append(game.effects.sfx.step_cave.pitch_scale)
	check(pitches[0] > pitches[2], "las formas grandes pisan más grave")
	check(walk("coast", hero({"height": 1.0})).is_empty(), "sin pisadas en el aire")
	check(walk("coast", hero({"stun": 0.3})).is_empty(), "sin pisadas durante el aturdimiento")
	check(walk("coast", hero({"speed": 0.0})).is_empty(), "sin pisadas en parado")
	for phase in ["title", "count", "paused", "results"]:
		check(walk("coast", hero(), phase).is_empty(), "sin pisadas en " + phase)


func check_controls() -> void:
	for zone in ZONES:
		game.phase = "racing"
		check(walk(zone) == [zone], zone + ": suena antes de pausar")
		game._pause()
		check(playing().is_empty() and not game.effects.wind.playing, zone + ": la pausa detiene la pisada")
		game.phase = game.resume_phase
		check(walk(zone) == [zone], zone + ": vuelve al continuar")
		game.effects.set_muted(true)
		check(playing().is_empty(), zone + ": silenciar corta la pisada")
		check(walk(zone).is_empty() and not game.effects.wind.playing, zone + ": en silencio no suena")
		game.effects.set_muted(false)
		check(walk(zone) == [zone], zone + ": vuelve al activar el sonido")


func listen(seconds: float, zone := "") -> float:
	capture.clear_buffer()
	var end := Time.get_ticks_msec() + seconds * 1000.0
	var last := Time.get_ticks_msec()
	while Time.get_ticks_msec() < end:
		await process_frame
		var now := Time.get_ticks_msec()
		if zone:
			game.effects.ambience(zone, hero(), (now - last) / 1000.0, "racing")
		last = now
	var top := 0.0
	for sample in capture.get_buffer(capture.get_frames_available()):
		top = maxf(top, maxf(absf(sample.x), absf(sample.y)))
	return top


# Mide la salida real del bus con viento, pisadas y dos avisos simultáneos.
func check_mix() -> void:
	capture.buffer_length = 1.0
	AudioServer.add_bus_effect(0, capture)
	for zone in ZONES:
		game.effects.stop_audio()
		game.effects.sound("alert")
		game.effects.sound("hit")
		var top := await listen(0.5, zone)
		print("%s: pico de la mezcla %.3f" % [zone, top])
		check(top > 0.02 and top < 0.9, zone + ": mezcla audible y sin saturar")
	game.effects.set_muted(true)
	await listen(0.2)
	check(await listen(0.2, "coast") < 0.0001, "silencio en el bus")
	game.effects.set_muted(false)


func save_waves() -> void:
	for zone in ZONES:
		var step := samples("step_" + zone)
		var bytes := PackedByteArray()
		bytes.resize(22050 * 3 * 2)
		for start in range(0, 22050 * 3 - step.size(), 3087):
			for i in step.size():
				var at := (start + i) * 2
				bytes.encode_s16(at, clampi(bytes.decode_s16(at) + int(step[i] * 32767), -32768, 32767))
		var audio := AudioStreamWAV.new()
		audio.format = AudioStreamWAV.FORMAT_16_BITS
		audio.mix_rate = 22050
		audio.data = bytes
		check(audio.save_to_wav("res://build/pisadas_%s.wav" % zone) == OK, "guardar " + zone)
