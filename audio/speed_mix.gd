extends Node
# Capas de sonido de la velocidad: aire, espuma, rivales cercanos y arranque del impulso.
# Se suman al viento, las pisadas y los sonidos de modalidad de effects.gd.
# Uso y límites en audio/README.md.
const Race = preload("res://race.gd")
const RATE := 22050
const SECONDS := 2.0
# band: corte grave y agudo del ruido. swell: ondas por bucle y profundidad.
# loud: volumen medio en la mezcla. rise y fall: segundos para subir o bajar del todo.
const LAYERS := {
	"rush": {"band": [900.0, 5200.0], "swell": [3, 0.18], "loud": 0.0095, "rise": 0.22, "fall": 0.9, "seed": 51},
	"foam": {"band": [1500.0, 7500.0], "swell": [5, 0.45], "loud": 0.0075, "rise": 0.08, "fall": 0.3, "seed": 52},
	"pack": {"band": [250.0, 1600.0], "swell": [7, 0.35], "loud": 0.0055, "rise": 0.2, "fall": 0.4, "seed": 53},
}
const WHOOSH_SECONDS := 0.55
const WHOOSH_PEAK := 0.032
const WHOOSH_GAP := 0.4
# Metros a los que deja de oírse un rival.
const REACH := 12.0
# Cuánto aire se oye en cada modalidad. Bajo tierra casi nada, en vuelo más.
const EXPOSURE := {"": 1.0, "air": 1.25, "wire": 1.15, "water": 0.85, "dig": 0.08}
const TONE := {"coast": 1.0, "cherry": 1.05, "cave": 0.82, "volcano": 0.9}
# Si nadie llama a update en este tiempo, por ejemplo en pausa, se calla sola.
const PATIENCE := 0.2

var muted := false:
	set(value):
		muted = value
		if muted:
			stop()
var players := {}
var levels := {}
var whoosh := AudioStreamPlayer.new()
var _last_boost := -1.0
var _since_whoosh := 0.0
var _idle := 0.0


func _init() -> void:
	for layer in LAYERS:
		var player := AudioStreamPlayer.new()
		player.stream = _noise(LAYERS[layer])
		players[layer] = player
		levels[layer] = 0.0
		add_child(player)
	whoosh.stream = _whoosh()
	add_child(whoosh)


func _process(dt: float) -> void:
	_idle += dt
	if _idle > PATIENCE and _last_boost >= 0.0:
		stop()


# racers: los corredores de la carrera, con quien escucha en el puesto 0.
func update(racers: Array, zone: String, dt: float, phase: String) -> void:
	_idle = 0.0
	if muted or phase != "racing":
		stop()
		return
	var hero: Dictionary = racers[0]
	var goals := targets(racers)
	for layer in LAYERS:
		var time: float = LAYERS[layer].rise if goals[layer] > levels[layer] else LAYERS[layer].fall
		levels[layer] = move_toward(levels[layer], goals[layer], dt / time)
		var player: AudioStreamPlayer = players[layer]
		if levels[layer] < 0.004:
			levels[layer] = 0.0
			player.stop()
			continue
		player.volume_db = linear_to_db(levels[layer])
		player.pitch_scale = TONE.get(zone, 1.0) * (0.8 + 0.35 * clampf(hero.speed / 36.0, 0.0, 1.0))
		if not player.playing:
			player.play()
	# El arranque suena una vez por impulso. El primer paso solo toma nota del estado.
	_since_whoosh += dt
	if _last_boost >= 0.0 and hero.boost > _last_boost + 0.3 and _since_whoosh >= WHOOSH_GAP \
			and Race.travel_mode(hero) != "dig":
		_since_whoosh = 0.0
		whoosh.pitch_scale = TONE.get(zone, 1.0)
		whoosh.play()
	_last_boost = hero.boost


# Volumen de 0 a 1 que corresponde a cada capa en este instante.
static func targets(racers: Array) -> Dictionary:
	var hero: Dictionary = racers[0]
	var mode := Race.travel_mode(hero)
	var pace := smoothstep(14.0, 36.0, hero.speed)
	if hero.boost > 0.0:
		pace += 0.25
	var foam := 0.0
	if Race.lagoon(hero):
		# Con surf ya suena la ola de effects.gd y la espuma solo la acompaña.
		foam = smoothstep(2.0, 26.0, hero.speed) * (0.55 if mode == "water" else 1.0)
	var crowd := 0.0
	for i in range(1, racers.size()):
		var rival: Dictionary = racers[i]
		if rival.finish > 0.0:
			continue
		var away := Vector2(rival.distance - hero.distance, rival.lane - hero.lane).length()
		crowd += maxf(0.0, 1.0 - away / REACH) * clampf(rival.speed / 24.0, 0.0, 1.0)
	return {
		"rush": minf(pace * EXPOSURE.get(mode, 1.0), 1.0),
		"foam": foam,
		# Doce corredores juntos no suenan doce veces más: se acerca a 1 sin pasarse.
		"pack": (1.0 - exp(-crowd)) * (0.25 if mode == "dig" else 1.0),
	}


# Silencio inmediato: pausa, fin de carrera, cambio de escena o salto de repetición.
func stop() -> void:
	for layer in players:
		players[layer].stop()
		levels[layer] = 0.0
	whoosh.stop()
	_last_boost = -1.0
	_since_whoosh = WHOOSH_GAP


# Ruido filtrado que empalma consigo mismo: la primera vuelta solo prepara los filtros.
static func _noise(layer: Dictionary) -> AudioStreamWAV:
	var count := int(RATE * SECONDS)
	var rng := RandomNumberGenerator.new()
	rng.seed = layer.seed
	var raw := PackedFloat32Array()
	raw.resize(count)
	for i in count:
		raw[i] = rng.randf_range(-1.0, 1.0)
	var low_mix := 1.0 - exp(-TAU * float(layer.band[0]) / RATE)
	var high_mix := 1.0 - exp(-TAU * float(layer.band[1]) / RATE)
	var low := 0.0
	var high := 0.0
	for i in range(count - 2000, count):
		high += (raw[i] - high) * high_mix
		low += (high - low) * low_mix
	var energy := 0.0
	for i in count:
		high += (raw[i] - high) * high_mix
		low += (high - low) * low_mix
		raw[i] = (high - low) * (1.0 + layer.swell[1] * sin(TAU * layer.swell[0] * i / count))
		energy += raw[i] * raw[i]
	var stream := _wav(raw, layer.loud / sqrt(energy / count))
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = count
	return stream


# Soplo que sube de tono y se abre, sin golpe al empezar ni al acabar.
static func _whoosh() -> AudioStreamWAV:
	var count := int(RATE * WHOOSH_SECONDS)
	var rng := RandomNumberGenerator.new()
	rng.seed = 54
	var wave := PackedFloat32Array()
	wave.resize(count)
	var low := 0.0
	var high := 0.0
	var top := 0.0
	for i in count:
		var u := float(i) / (count - 1)
		var center := 350.0 * pow(9.0, sin(PI * pow(u, 0.6)))
		high += (rng.randf_range(-1.0, 1.0) - high) * (1.0 - exp(-TAU * center * 1.5 / RATE))
		low += (high - low) * (1.0 - exp(-TAU * center * 0.6 / RATE))
		wave[i] = (high - low) * smoothstep(0.0, 0.12, u) * pow(1.0 - u, 1.4)
		top = maxf(top, absf(wave[i]))
	return _wav(wave, WHOOSH_PEAK / top)


static func _wav(wave: PackedFloat32Array, gain: float) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(wave.size() * 2)
	for i in wave.size():
		data.encode_s16(i * 2, clampi(roundi(wave[i] * gain * 32768.0), -32768, 32767))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	return stream
