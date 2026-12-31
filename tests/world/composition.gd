extends "res://tests/harness.gd"
# Mide qué rodea al recorrido sugerido, sector a sector. No cambia el juego:
# godot --headless --audio-driver Dummy --script tests/world/composition.gd
# Los modelos privados no hacen falta. Los árboles no cuentan como obstáculo de la vista.
const Map = preload("res://world/map.gd")
const Cup = preload("res://world/cup.gd")
const STEP := 5.0
const EYE := 2.2
const TALL := 4.0


# Metros hasta el mar en una dirección, o INF si el relieve lo tapa antes de 400 m.
func _sea(p: Vector2, y: float, way: Vector2) -> float:
	var horizon := -INF
	for d in range(8, 401, 8):
		var q := p + way * d
		var spot := Map.probe(q)
		var rise: float = (spot.y - y) / d
		if int(spot.x) == Map.WATER and spot.y <= Map.SEA_Y + 0.3 and rise >= horizon:
			return d
		horizon = maxf(horizon, rise)
	return INF


# Árboles y construcciones altos de los grupos repetidos, sin duplicar los niveles de detalle.
func _tall(game) -> Dictionary:
	var cells := {}
	var seen := {}
	for node in game.scenery.landscape.find_children("*", "MultiMeshInstance3D", true, false):
		var mesh: Mesh = node.multimesh.mesh
		var data: PackedFloat32Array = node.multimesh.buffer
		for i in range(0, data.size() - 11, 12):
			var up := Vector3(data[i + 1], data[i + 5], data[i + 9]).length()
			if mesh.get_aabb().end.y * up < TALL:
				continue
			var at := Vector2(data[i + 3], -data[i + 11])
			var key := Vector2i(at.round())
			if seen.has(key):
				continue
			seen[key] = true
			cells.get_or_add(Vector2i((at / 40.0).floor()), []).append(at)
	return cells


func _flank(cells: Dictionary, p: Vector2, right: Vector2, side: float) -> bool:
	var home := Vector2i((p / 40.0).floor())
	for x in range(-1, 2):
		for y in range(-1, 2):
			for at: Vector2 in cells.get(home + Vector2i(x, y), []):
				var gap: float = (at - p).dot(right) * side
				if gap > 4.0 and gap < 18.0 and absf((at - p).cross(right)) < 10.0:
					return true
	return false


func run() -> void:
	time_limit = 60.0
	var game = load("res://world/world.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	Cup.prepare()
	var cells := _tall(game)
	var roads := [Map._road] + Map.PAVED.map(func(line): return Map.rounded(line))
	var sum := PackedFloat32Array()
	sum.resize(10)
	print("sector | m | asfalto % | mar cerca % | mar a la vista % | pared % | túnel arbolado % | sin flanco % | desnivel m | recta máx m")
	var longest := 0.0
	var straight := 0.0
	var last := Vector2.ZERO
	for g in Cup.legs.size():
		var row := PackedFloat32Array()
		row.resize(10)
		var line: Array = Cup.legs[g]
		var low := INF
		var high := -INF
		var best := 0.0
		for k in int(Cup.lengths[g] / STEP):
			var s := k * STEP
			var p := Map.along(line, s)
			var way := (Map.along(line, minf(s + 2.0, Cup.lengths[g])) - Map.along(line, maxf(s - 2.0, 0.0))).normalized()
			var right := Vector2(way.y, -way.x)
			var y := Map.probe(p).y
			low = minf(low, y)
			high = maxf(high, y)
			straight = straight + STEP if last.dot(way) > 0.9986 else 0.0
			last = way
			best = maxf(best, straight)
			row[0] += 1
			row[1] += float(roads.any(func(road): return Map.line_distance(road, p) < Map.PAVED_HALF))
			row[2] += float([-1, 1].any(func(n): return range(8, 41, 8).any(func(d): var q := Map.probe(p + right * n * d); return int(q.x) == Map.WATER and q.y <= Map.SEA_Y + 0.3)))
			row[3] += float([-35, -18, 0, 18, 35].any(func(a): return _sea(p, y + EYE, way.rotated(deg_to_rad(a))) < INF))
			row[4] += float([-1, 1].any(func(n): return range(8, 33, 4).any(func(d): return Map.probe(p + right * n * d).y - y > 8.0)))
			var left := _flank(cells, p, right, -1.0)
			var other := _flank(cells, p, right, 1.0)
			row[5] += float(left and other)
			row[6] += float(not left and not other)
		longest = maxf(longest, best)
		for i in 7:
			sum[i] += row[i]
		print("%s | %d | %d | %d | %d | %d | %d | %d | %.0f | %d" % ([Cup.NAMES[g], Cup.lengths[g]] + range(1, 7).map(func(i): return roundi(100.0 * row[i] / row[0])) + [high - low, best]))
	print("TOTAL | %d | %d | %d | %d | %d | %d | %d | - | %d" % ([Cup.total] + range(1, 7).map(func(i): return roundi(100.0 * sum[i] / sum[0])) + [longest]))
	check(sum[0] > 1000, "se midió todo el recorrido")
