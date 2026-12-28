extends RefCounted
# Escenas fijas para comparar versiones. Cada una coloca a los doce corredores en los
# mismos puntos y reproduce los últimos TICKS pasos, para que la cámara y las estelas
# lleguen a su estado normal. No usa la simulación: un cambio de reglas no mueve a nadie.
const TICKS := 60
const DT := 1.0 / 60.0
# at: metros del protagonista en la captura. boost: segundos desde que empezó el impulso.
# lanes: carriles donde buscar la modalidad. El agua cruzaba la pista hasta Pre5 y ahora
# queda a la derecha.
const SHOTS := {
	"carrera": {"character": 1, "stage": 1, "at": 232.0, "speed": 27.0},
	"curva": {"character": 3, "stage": 1, "at": 597.0, "speed": 27.0, "steer": -0.8, "lane": -1.8},
	"impulso": {"character": 1, "stage": 1, "at": 62.0, "speed": 36.0, "boost": 0.2},
	"vuelo": {"character": 0, "stage": 2, "at": 700.0, "speed": 30.0, "height": 2.0, "travel": 0.6},
	"surf": {"character": 2, "stage": 2, "at": 128.0, "speed": 30.0, "lanes": [0.0, 14.0]},
	"tunel": {"character": 4, "stage": 2, "at": 460.0, "speed": 30.0, "travel": 0.6},
	"cable": {"character": 5, "stage": 2, "at": 100.0, "speed": 30.0, "height": 3.2, "travel": 0.6, "wire": true},
}
const MODES := {"vuelo": "air", "surf": "water", "tunel": "dig", "cable": "wire"}
# Metros y carril de cada rival respecto al protagonista.
const RIVALS := [[5.5, -3.0], [8.0, 2.6], [13.0, 0.0], [19.0, -3.2], [24.0, 3.2], [33.0, -1.0],
	[45.0, 1.5], [60.0, -2.5], [-6.0, 2.0], [-9.0, -2.0], [-15.0, 0.0]]


static func prepare(game, label: String) -> void:
	var shot: Dictionary = SHOTS[label]
	game.selected = shot.character
	game.restart("racing")
	game.clock = 20.0
	for actor in game.actors:
		actor.set("_phase", 0.0) # La zancada continúa entre escenas si no se reinicia.
		actor.set("_previous_time", -1.0)
	_place(game, shot, 0)
	game.update_view(0.0)


# Un paso hacia la captura. El último es el número TICKS.
static func advance(game, label: String, tick: int) -> void:
	game.phase = "racing" # Perder el foco pausa el juego y cambiaría la imagen.
	game.message_left = 0.0
	game.clock = 20.0 + tick * DT
	_place(game, SHOTS[label], tick)
	game.update_view(DT)


static func _place(game, shot: Dictionary, tick: int) -> void:
	var left := (TICKS - tick) * DT
	var racers: Array = game.race.racers
	game.race.elapsed = 30.0 - left
	var hero: Dictionary = racers[0]
	hero.stage = shot.stage
	hero.energy = 60.0
	hero.speed = shot.speed
	hero.distance = shot.at + 800.0 - shot.speed * left
	hero.lane = shot.get("lane", 0.0)
	hero.steer = shot.get("steer", 0.0)
	for lane in shot.get("lanes", []):
		hero.lane = lane
		if game.Race.travel_mode(hero) == "water":
			break
	hero.height = shot.get("height", 0.0)
	hero.boost = maxf(0.0, 1.0 - shot.boost + left) if shot.has("boost") and left <= shot.boost else 0.0
	if shot.has("travel"):
		hero.travel_left = minf(shot.travel + left, 1.25)
	if shot.has("wire"):
		hero.wire = {"lane": 0.0, "height": 0.0, "duration": 1.25}
	for i in RIVALS.size():
		var rival: Dictionary = racers[i + 1]
		rival.stage = i % 3
		rival.speed = shot.speed
		rival.distance = hero.distance + RIVALS[i][0]
		rival.lane = RIVALS[i][1] + (hero.lane if shot.has("lanes") else 0.0)


# Lo que se ve, en números: cámara, posiciones y tamaño del protagonista en píxeles.
static func measure(game, label: String) -> Dictionary:
	var camera: Camera3D = game.camera
	var size := camera.get_viewport().get_visible_rect().size
	var hero = game.actors[0]
	var box := silhouette(camera, hero)
	var inside := box.intersection(Rect2(Vector2.ZERO, size))
	var rivals := 0
	for i in range(1, game.actors.size()):
		var spot: Vector3 = game.actors[i].global_position
		if game.actors[i].visible and not camera.is_position_behind(spot) \
				and Rect2(Vector2.ZERO, size).has_point(camera.unproject_position(spot)):
			rivals += 1
	return {
		"escena": label, "personaje": game.race.racers[0].character, "etapa": game.race.racers[0].stage,
		"modalidad": game.Race.travel_mode(game.race.racers[0]), "carril": game.race.racers[0].lane,
		"metros": snappedf(fposmod(game.race.racers[0].distance, 800.0), 0.001), "semilla": game.race.rng_seed,
		"ancho": int(size.x), "alto": int(size.y), "fov": snappedf(camera.fov, 0.01),
		"camara": _list(camera.global_position), "giro": _list(camera.global_rotation_degrees),
		"corredor": _list(hero.global_position), "distancia": snappedf(camera.global_position.distance_to(hero.global_position), 0.001),
		"pantalla": [roundi(box.position.x), roundi(box.position.y), roundi(box.size.x), roundi(box.size.y)],
		"visible": snappedf(inside.get_area() / box.get_area(), 0.001) if box.has_area() else 0.0,
		"rivales": rivals,
	}


# Rectángulo que ocupan en pantalla los vértices visibles de un corredor.
static func silhouette(camera: Camera3D, actor: Node3D) -> Rect2:
	var low := Vector2.INF
	var high := -Vector2.INF
	for node in actor.find_children("*", "MeshInstance3D", true, false):
		if not node.is_visible_in_tree() or node.mesh == null:
			continue
		var place: Transform3D = node.global_transform
		for point in node.mesh.get_faces():
			var spot: Vector3 = place * point
			if not camera.is_position_behind(spot):
				var pixel := camera.unproject_position(spot)
				low = low.min(pixel)
				high = high.max(pixel)
	return Rect2(low, high - low) if low.is_finite() else Rect2()


static func _list(v: Vector3) -> Array:
	return [snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)]
