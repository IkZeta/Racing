extends Node3D
const Race = preload("res://race.gd")
var muted: = false
var chest_height: = 1.0
var markers: = []
var shots: = []
var sfx: = {}

func model(parent, mesh, color, loc, lit = false):
	var node: = MeshInstance3D.new()
	node.mesh = mesh
	var mat: = StandardMaterial3D.new()
	mat.albedo_color = color
	if not lit:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.material_override = mat
	parent.add_child(node)
	node.position = loc
	return node

func box(parent, size, color, loc):
	var mesh: = BoxMesh.new()
	mesh.size = size
	return model(parent, mesh, color, loc)

func build(track, race, scale_factor):
	chest_height = scale_factor
	for item in race.items:
		var root: = Node3D.new()
		add_child(root)
		markers.append(root)
		root.position = track.floor_pos(item.s, item.lane) + Vector3.UP * 0.04
		root.look_at(track.floor_pos(item.s + 1, item.lane) + Vector3.UP * 0.04)
		match item.kind:
			"orb":
				var ring: = TorusMesh.new()
				ring.inner_radius = 0.48
				ring.outer_radius = 0.55
				ring.rings = 20
				ring.ring_segments = 6
				model(root, ring, Color("ffff9a"), Vector3.ZERO).rotation.x = PI / 2
				var star = box(root, Vector3.ONE * 0.42, Color("ffb91e"), Vector3.ZERO)
				star.rotation = Vector3(0.55, 0, 0.78)
				box(root, Vector3.ONE * 0.24, Color.WHITE, Vector3(0, 0, 0.16)).rotation.z = 0.78
			"rock":
				var stone: = SphereMesh.new()
				stone.rings = 4
				stone.radial_segments = 7
				var rock = model(root, stone, Color("60546d"), Vector3(0, 0.1, 0), true)
				rock.scale = Vector3(2.35, 0.97, 1.65)
				for k in [-1, 1]:
					box(root, Vector3(0.71, 0.12, 0.14), Color("ff6548"), Vector3(0.29 * k, 0.48, 0.78)).rotation.z = - k * 0.53
			"pad":
				box(root, Vector3(3.2, 0.04, 4.0), Color("0c546d"), Vector3.ZERO)
				for k in [-1, 1]:
					box(root, Vector3(0.13, 0.06, 4.0), Color("00ffdb"), Vector3(1.48 * k, 0, 0))
					for j in 3:
						box(root, Vector3(1.4, 0.04, 0.36), Color("63ffea"), Vector3(k * 0.58, 0.04, 1.27 - j * 1.2)).rotation.y = - k * 0.46

	var presets = {"tick": [550, 470, 0.12], "go": [760, 1160, 0.34], "pickup": [740, 1550, 0.15], "jump": [200, 590, 0.14], "attack": [1040, 145, 0.23], "hit": [148, 42, 0.31], "evolve": [380, 1670, 0.75], "dash": [108, 430, 0.28], "finish": [310, 1140, 0.6]}
	presets.merge({"cast0": [330, 1750, 0.22], "cast1": [245, 42, 0.36], "cast2": [870, 240, 0.32]})
	presets.merge({"alert": [1150, 620, 0.19], "block": [280, 1370, 0.24], "dodge": [580, 110, 0.13]})
	build_wind()
	build_steps()
	build_travel()
	for key in presets:
		var preset = presets[key]
		var audio: = AudioStreamWAV.new()
		audio.format = AudioStreamWAV.FORMAT_16_BITS
		audio.mix_rate = 22050
		var bytes: = PackedByteArray()
		var n = int(preset[2] * audio.mix_rate)
		bytes.resize(n * 2)
		var phi: = 0.0
		for i in n:
			var u = float(i) / n
			phi += TAU * lerpf(preset[0], preset[1], u) / audio.mix_rate
			bytes.encode_s16(2 * i, int(4600 * sin(phi) * minf(1, u * 19) * (1 - u)))
		audio.data = bytes
		var player: = AudioStreamPlayer.new()
		player.stream = audio
		add_child(player)
		sfx[key] = player

func sound(key):
	if not muted and sfx.has(key):
		sfx[key].play()

func event(e, actors, colors):
	var origin = actors[e.source].position + Vector3.UP * chest_height
	var dest = actors[e.target].position + Vector3.UP * chest_height
	if e.kind == "attack" and origin.distance_to(dest) > 0.01:
		var bolt = box(self, Vector3(0.19, 0.19, origin.distance_to(dest)), colors[e.source], (origin + dest) / 2)
		bolt.look_at(dest)
		shots.append({"node": bolt, "remaining": 0.16, "beam": true})
	elif e.kind in ["evolve", "hit", "dash", "pickup", "block", "dodge"]:
		var ring: = TorusMesh.new()
		ring.inner_radius = 0.72
		ring.outer_radius = 0.82
		ring.rings = 24
		ring.ring_segments = 6
		var color = Color("ffce32") if e.kind in ["pickup", "evolve"] else colors[e.source]
		if e.kind in ["block", "dodge"]:
			color = Color("55ffe2")
		var shock = model(self, ring, color, dest)
		if e.kind in ["dash", "block"]:
			shock.basis = actors[e.source].basis
			shock.rotate_object_local(Vector3.RIGHT, PI / 2)
		shots.append({"node": shock, "remaining": 0.38, "beam": false})

func clear_fx():
	for fx in shots:
		fx.node.queue_free()
	shots.clear()

func sync(race, clock, dt, phase):
	for i in markers.size():
		var marker = markers[i]
		var item = race.items[i]
		var gap = fposmod(item.s - race.racers[0].distance + 8, 800) - 8
		marker.visible = phase != "title" and gap < 130 and not (item.taken & 1)
		if marker.visible and item.kind == "orb":
			marker.get_child(1).rotation.y = clock * 2
			for c in marker.get_children():
				c.position.y = 0.93 + sin(clock * 3 + i) * 0.15
	for j in range(shots.size() - 1, -1, -1):
		var fx = shots[j]
		fx.remaining -= dt
		if fx.remaining <= 0:
			fx.node.queue_free()
			shots.remove_at(j)
		elif fx.beam:
			fx.node.scale = Vector3(fx.remaining * 6, fx.remaining * 6, 1)
		else:
			fx.node.scale = Vector3.ONE * (0.6 + (0.38 - fx.remaining) * 6)

var wind := AudioStreamPlayer.new()
var stride := 0.0
var step_side := false

# Una pisada por zona de Track.zone_at. tone: golpe de frecuencia inicial a final.
# band: corte grave y agudo del ruido. grit: granos sueltos. echo: rebote en la cueva.
const STEP_RATE := 22050
const STEP_LOUDNESS := 0.018
const STEP_DB := -9.0
const SURFACES := {
	# Asfalto: golpe seco y corto.
	"coast": {"length": 0.08, "decay": 9.0, "tone": [190.0, 70.0, 0.6], "band": [400.0, 1500.0, 1.0], "grit": 0.0, "echo": 0.0},
	# Pétalos: roce suave, sin apenas golpe.
	"cherry": {"length": 0.13, "decay": 4.5, "tone": [110.0, 70.0, 0.15], "band": [900.0, 4200.0, 1.0], "grit": 0.0, "echo": 0.0},
	# Roca pulida: chasquido con timbre y eco.
	"cave": {"length": 0.24, "decay": 16.0, "tone": [920.0, 860.0, 1.0], "band": [1500.0, 6000.0, 0.25], "grit": 0.0, "echo": 0.45},
	# Ceniza y grava: crujido de granos sobre un golpe grave.
	"volcano": {"length": 0.15, "decay": 5.0, "tone": [80.0, 36.0, 0.5], "band": [220.0, 1300.0, 1.0], "grit": 0.9, "echo": 0.0},
	# Laguna: chapoteo para quien la cruza corriendo.
	"lagoon": {"length": 0.19, "decay": 5.0, "tone": [520.0, 210.0, 0.35], "band": [700.0, 3000.0, 1.0], "grit": 0.5, "echo": 0.0},
}

# Sonido continuo de cada modalidad, según Race.travel_mode. Todo se repite un número
# entero de veces en el bucle para que no haya salto al volver a empezar.
# band: ruido filtrado. pulses: golpes por bucle y profundidad. hum: tono y armónicos.
# drops: burbujas o chispas sueltas, con cantidad, frecuencia y nivel.
const LOOP_SECONDS := 1.2
const LOOP_LOUDNESS := 0.03
const LOOP_DB := -10.0
const LOOP_FADE := 0.12
const TRAVEL_SOUNDS := {
	# Aleteo: aire grave a golpes.
	"air": {"band": [180.0, 1100.0, 1.0], "pulses": [4, 0.8], "hum": [0.0, 1, 0.0], "drops": [0, 0.0, 0.0]},
	# Tierra: retumbo y arañazos rápidos.
	"dig": {"band": [40.0, 420.0, 1.0], "pulses": [9, 0.65], "hum": [50.0, 2, 0.25], "drops": [14, 170.0, 0.5]},
	# Ola: espuma continua y burbujas.
	"water": {"band": [900.0, 4500.0, 0.8], "pulses": [2, 0.35], "hum": [0.0, 1, 0.0], "drops": [18, 700.0, 0.3]},
	# Cable: zumbido eléctrico con chispas.
	"wire": {"band": [3000.0, 7000.0, 0.12], "pulses": [24, 0.3], "hum": [225.0, 12, 0.4], "drops": [22, 3200.0, 0.5]},
}
var travel_loops := {}
var travel_levels := {}

func build_travel():
	for mode in TRAVEL_SOUNDS:
		var audio := AudioStreamWAV.new()
		audio.format = AudioStreamWAV.FORMAT_16_BITS
		audio.mix_rate = STEP_RATE
		audio.data = travel_wave(TRAVEL_SOUNDS[mode])
		audio.loop_mode = AudioStreamWAV.LOOP_FORWARD
		audio.loop_end = int(audio.data.size() / 2.0)
		var player := AudioStreamPlayer.new()
		player.stream = audio
		add_child(player)
		travel_loops[mode] = player
		travel_levels[mode] = 0.0

func travel_wave(recipe: Dictionary) -> PackedByteArray:
	var rng := RandomNumberGenerator.new()
	rng.seed = 583
	var count := int(LOOP_SECONDS * STEP_RATE)
	var overlap := int(0.1 * STEP_RATE)
	var band: Array = recipe.band
	var low_mix := 1.0 - exp(-TAU * band[0] / STEP_RATE)
	var high_mix := 1.0 - exp(-TAU * band[1] / STEP_RATE)
	var low := 0.0
	var high := 0.0
	var noise := PackedFloat32Array()
	noise.resize(count + overlap)
	for i in noise.size():
		high += (rng.randf_range(-1, 1) - high) * high_mix
		low += (high - low) * low_mix
		noise[i] = (high - low) * band[2] * 2.0
	# El final sobrante se funde con el principio.
	for i in overlap:
		var t := float(i) / overlap
		noise[i] = noise[i] * sqrt(t) + noise[count + i] * sqrt(1.0 - t)
	var wave := noise.slice(0, count)
	var pulses: Array = recipe.pulses
	var hum: Array = recipe.hum
	for i in count:
		var turn := float(i) / count
		var beat := 0.5 - 0.5 * cos(TAU * pulses[0] * turn)
		wave[i] *= 1.0 - pulses[1] + pulses[1] * beat * beat
		for k in range(1, hum[1] + 1):
			if hum[2] > 0.0:
				wave[i] += sin(TAU * hum[0] * LOOP_SECONDS * k * turn) * hum[2] / k
	var drops: Array = recipe.drops
	for k in drops[0]:
		var start := rng.randi_range(0, count - 1)
		var length := int(rng.randf_range(0.02, 0.05) * STEP_RATE)
		var pitch: float = drops[1] * rng.randf_range(0.7, 1.6)
		var level: float = drops[2] * rng.randf_range(0.4, 1.0)
		for i in length:
			var u := float(i) / length
			wave[(start + i) % count] += sin(TAU * pitch * (1.0 + 0.6 * u) * i / STEP_RATE) * level * sin(PI * u)
	return _to_pcm(wave, LOOP_LOUDNESS, count)

# Entra y sale con un fundido breve. El viento baja bajo tierra.
func travel_sound(hero, dt):
	var active := Race.travel_mode(hero)
	for mode in travel_loops:
		var player: AudioStreamPlayer = travel_loops[mode]
		travel_levels[mode] = move_toward(travel_levels[mode], float(mode == active), dt / LOOP_FADE)
		if travel_levels[mode] <= 0.0:
			player.stop()
			continue
		player.volume_db = LOOP_DB + linear_to_db(travel_levels[mode])
		player.pitch_scale = clampf(0.75 + hero.speed * 0.01, 0.75, 1.15)
		if not player.playing:
			player.play()
	wind.volume_db -= 10.0 * travel_levels.dig

func stop_travel():
	for mode in travel_loops:
		travel_loops[mode].stop()
		travel_levels[mode] = 0.0

func build_steps():
	for zone in SURFACES:
		var audio := AudioStreamWAV.new()
		audio.format = AudioStreamWAV.FORMAT_16_BITS
		audio.mix_rate = STEP_RATE
		audio.data = step_wave(SURFACES[zone])
		var player := AudioStreamPlayer.new()
		player.stream = audio
		player.volume_db = STEP_DB
		# A toda velocidad la siguiente pisada llega antes de que acabe el eco.
		player.max_polyphony = 2
		add_child(player)
		sfx["step_" + zone] = player

func step_wave(surface: Dictionary) -> PackedByteArray:
	var rng := RandomNumberGenerator.new()
	rng.seed = 417
	var count := int(surface.length * STEP_RATE)
	var wave := PackedFloat32Array()
	wave.resize(count)
	var tone: Array = surface.tone
	var band: Array = surface.band
	var low_mix := 1.0 - exp(-TAU * band[0] / STEP_RATE)
	var high_mix := 1.0 - exp(-TAU * band[1] / STEP_RATE)
	var low := 0.0
	var high := 0.0
	var grain := 1.0
	var phi := 0.0
	var delay := int(0.085 * STEP_RATE)
	for i in count:
		var u := float(i) / count
		var noise := rng.randf_range(-1, 1)
		high += (noise - high) * high_mix
		low += (high - low) * low_mix
		if i % 90 == 0:
			grain = lerpf(1.0, rng.randf() ** 3 * 2.0, surface.grit)
		phi += TAU * lerpf(tone[0], tone[1], u) / STEP_RATE
		wave[i] = (sin(phi) * tone[2] + (high - low) * band[2] * 2.0 * grain) * exp(-surface.decay * u)
	# Al sumar hacia delante, cada rebote incluye el anterior.
	for i in range(delay, count):
		wave[i] += wave[i - delay] * surface.echo
	for i in count:
		wave[i] *= minf(1, i / 40.0) * minf(1, (count - 1 - i) / 120.0)
	return _to_pcm(wave, STEP_LOUDNESS, 0.1 * STEP_RATE)

# Mismo volumen percibido: la energía se mide sin los graves, que se oyen menos,
# y se reparte en una ventana fija.
func _to_pcm(wave: PackedFloat32Array, loudness: float, window: float) -> PackedByteArray:
	var count := wave.size()
	var energy := 0.0
	var bass := 0.0
	var bass_mix := 1.0 - exp(-TAU * 700.0 / STEP_RATE)
	for i in count:
		bass += (wave[i] - bass) * bass_mix
		energy += (wave[i] - bass) ** 2
	var gain := loudness / sqrt(energy / window)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in count:
		bytes.encode_s16(i * 2, int(clampf(wave[i] * gain, -1, 1) * 32767))
	return bytes

func build_wind():
	var audio := AudioStreamWAV.new()
	audio.mix_rate = 22050
	audio.format = AudioStreamWAV.FORMAT_16_BITS
	audio.loop_mode = AudioStreamWAV.LOOP_FORWARD
	audio.loop_end = audio.mix_rate * 4
	var data := PackedByteArray()
	data.resize(audio.loop_end * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 832
	var low := 0.0
	for i in audio.loop_end:
		var t := TAU * i / audio.loop_end
		low = lerpf(low, rng.randf_range(-1, 1), 0.09)
		var swell := (0.72 + 0.18 * sin(t) + 0.1 * sin(3 * t))
		data.encode_s16(i * 2, int(low * 12000 * swell * minf(1, mini(i, audio.loop_end - i) / 300.0)))
	audio.data = data
	wind.stream = audio
	wind.volume_db = -25
	add_child(wind)

func stop_audio():
	wind.stop()
	stop_travel()
	for player in sfx.values():
		player.stop()

func set_muted(value):
	muted = value
	if muted:
		stop_audio()

func ambience(zone, hero, dt, phase):
	if muted or phase != "racing":
		wind.stop()
		stop_travel()
		stride = 0
		return
	if not wind.playing:
		wind.play()
	var pitch = {"coast": 0.88, "cherry": 1.4, "cave": 0.54, "volcano": 0.28}[zone]
	wind.pitch_scale = lerpf(wind.pitch_scale, pitch, minf(dt * 3, 1))
	wind.volume_db = -16 + minf(hero.speed * 0.3, 10)
	travel_sound(hero, dt)
	if hero.height > 0 or hero.stun > 0 or Race.travel_mode(hero):
		return
	stride += dt * hero.speed
	if stride >= 4.2:
		stride = fmod(stride, 4.2)
		step_side = not step_side
		var key = "step_" + ("lagoon" if Race.lagoon(hero) else zone)
		sfx[key].pitch_scale = (1.07 if step_side else 0.96) * (1.0 - hero.stage * 0.08)
		sound(key)
