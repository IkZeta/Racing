extends Node
# Música y efectos de la isla. La música son tres pistas sincronizadas que entran y
# salen según la carrera. Las ondas se componen con audio/isla/compose.js.
const FOLDER := "res://audio/isla/"
const STEMS := ["musica_base", "musica_ritmo", "musica_melodia"]
const SILENT := -60.0
# Volumen del conjunto, por debajo de los avisos.
const LEVEL := -17.0
const DUCK := -8.0
const BUS := "Rafaga_music"
# Clave de effects.gd y archivo que la sustituye o la añade.
const SOUNDS := {
	"pickup": "orbe", "dash": "impulso", "evolve": "evolucion", "hit": "golpe", "jump": "salto",
	"attack": "ataque", "alert": "aviso", "block": "bloqueo", "dodge": "esquiva", "finish": "meta",
	"tick": "cuenta", "go": "ya", "land": "caida", "trick": "pirueta", "stick": "clavada",
	"turbo1": "turbo1", "turbo2": "turbo2", "draft": "rebufo", "pass": "puesto", "sector": "sector",
}

var player := AudioStreamPlayer.new()
var skid := AudioStreamPlayer.new()
var mix := AudioStreamSynchronized.new()
var levels := [0.0, 0.0, 0.0]
var ready_to_play := false
var _filter := AudioEffectLowPassFilter.new()


static func wave(name: String, loops := false) -> AudioStreamWAV:
	var file := FOLDER + name + ".wav"
	if not ResourceLoader.exists(file):
		return null
	var stream: AudioStreamWAV = load(file)
	if loops:
		stream = stream.duplicate()
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
	return stream


func _init() -> void:
	mix.stream_count = STEMS.size()
	ready_to_play = true
	for i in STEMS.size():
		var stream := wave(STEMS[i], true)
		ready_to_play = ready_to_play and stream != null
		mix.set_sync_stream(i, stream)
		mix.set_sync_stream_volume(i, SILENT)
	player.stream = mix
	player.volume_db = LEVEL
	add_child(player)
	skid.stream = wave("derrape", true)
	add_child(skid)


# Cambia los tonos sencillos de effects.gd por los de la isla. Antes de settings.setup().
func dress(effects: Node) -> void:
	for key in SOUNDS:
		var stream := wave(SOUNDS[key])
		if stream == null:
			continue
		if not effects.sfx.has(key):
			var added := AudioStreamPlayer.new()
			effects.add_child(added)
			effects.sfx[key] = added
		effects.sfx[key].stream = stream


# Después de settings.setup(), que crea los buses. El filtro apaga los agudos bajo tierra.
func plug() -> void:
	var bus := AudioServer.get_bus_index(BUS)
	if bus < 0:
		return
	player.bus = BUS
	skid.bus = "Rafaga_steps"
	while AudioServer.get_bus_effect_count(bus) > 0:
		AudioServer.remove_bus_effect(bus, 0)
	_filter.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(bus, _filter)


# Volumen de cada pista, de 0 a 1. heat resume la tensión de la carrera.
static func blend(phase: String, heat: float) -> Array:
	match phase:
		"title": return [0.75, 0.0, 0.0]
		"count": return [0.8, 0.25, 0.0]
		"results": return [0.9, 0.35, 0.55]
		"racing": return [1.0, lerpf(0.75, 1.0, heat), smoothstep(0.3, 0.75, heat)]
	return [0.6, 0.0, 0.0]


# Tensión: forma adulta, puestos de cabeza, impulso y tramo final.
static func tension(hero: Dictionary, rank: int, left: float) -> float:
	var heat: float = 0.2 + 0.15 * hero.stage
	heat += (0.2 if rank <= 3 else 0.0) + (0.2 if hero.boost > 0.0 else 0.0) + (0.45 if left < 380.0 else 0.0)
	return clampf(heat, 0.0, 1.0)


func update(phase: String, heat: float, buried: bool, sliding: float, muted: bool, dt: float) -> void:
	if muted or not ready_to_play:
		stop()
		return
	if not player.playing:
		player.play()
	player.volume_db = move_toward(player.volume_db, LEVEL + (DUCK if phase == "paused" else 0.0), dt * 30.0)
	_filter.cutoff_hz = lerpf(_filter.cutoff_hz, 620.0 if buried else 20000.0, minf(1.0, dt * 5.0))
	var goal := blend(phase, heat)
	for i in STEMS.size():
		# Entra en medio segundo y se retira en algo más de uno.
		levels[i] = move_toward(levels[i], goal[i], dt * (2.0 if goal[i] > levels[i] else 0.8))
		mix.set_sync_stream_volume(i, SILENT if levels[i] < 0.01 else linear_to_db(levels[i]))
	if sliding <= 0.0 or phase != "racing":
		skid.stop()
	elif skid.stream:
		skid.pitch_scale = 0.85 + 0.45 * sliding
		if not skid.playing:
			skid.play()


func stop() -> void:
	player.stop()
	skid.stop()
