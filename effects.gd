extends Node3D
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
		root.position = track.pos(item.s, item.lane) + Vector3.UP * 0.04
		root.look_at(track.pos(item.s + 1, item.lane) + Vector3.UP * 0.04)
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
	elif e.kind in ["evolve", "hit", "dash", "pickup"]:
		var ring: = TorusMesh.new()
		ring.inner_radius = 0.72
		ring.outer_radius = 0.82
		ring.rings = 24
		ring.ring_segments = 6
		var color = Color("ffce32") if e.kind in ["pickup", "evolve"] else colors[e.source]
		var shock = model(self, ring, color, dest)
		if e.kind == "dash":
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
