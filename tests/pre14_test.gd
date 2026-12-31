extends SceneTree
const Sim = preload("res://world/sim.gd")
const Map = Sim.Map

func _init() -> void:
	for asset in ["CasaMolino", "Cerezo"]:
		var path := "res://private_art/escena/%s.glb" % asset
		if FileAccess.file_exists(path) or ResourceLoader.exists(path):
			var shape := preload("res://world/props.gd").local_mesh(asset)
			if not shape or absf(shape.get_aabb().size.y - 1.0) > 0.02:
				print("Modelo ausente o altura incorrecta ", asset)
				quit(9)
				return
	var sim := Sim.new()
	var r: Dictionary = sim.racers[0]
	var count := 0
	for n in sim.items.size():
		var a: Dictionary = sim.items[n]
		if a.kind != "arch":
			continue
		count += 1
		r.pos = a.at
		r.y = a.y
		r.mode = "air" if a.route == "air" else ""
		if Sim.route(r) != a.route:
			print(a, " zona ", Sim.route(r))
			quit(1)
			return
		sim._touch(0, r)
		if not r.taken.has(n):
			print("Arco inaccesible ", a)
			quit(2)
			return
		var merit: float = r.merit
		sim._touch(0, r)
		if r.merit != merit:
			quit(3)
			return
	sim._event("rescue", 0)
	r.boost = 0.0
	sim._event("turbo", 0)
	sim._event("stick", 0)
	sim._event("block", 1, "", 0)
	var snapshot: Dictionary = sim.snapshot()
	if count != 18 or r.chain != 3 or r.boost != 2.0 or not sim.restore(snapshot):
		quit(4)
		return
	sim._event("strike", 1, "", 0)
	if sim.racers[0].chain != 0:
		quit(5)
		return
	var fields := 0
	for site in Map.solids():
		if site.kind == "mill" and site.at.x < -500.0:
			fields += 1
	print("Molinos del valle ", fields)
	if fields < 3:
		quit(6)
		return
	var hero: Dictionary = sim.racers[0]
	sim._event("turbo", 0)
	hero.chain_left = 0.0
	sim._event("stick", 0)
	if hero.chain != 1:
		quit(7)
		return
	# Todas las formas disponibles, también las privadas durante la integración.
	hero.mode = ""
	hero.speed = 22.0
	hero.boost = 0.0
	var tested := 0
	for kind in 12:
		var actor := preload("res://runner.gd").new()
		root.add_child(actor)
		actor.build(kind)
		if actor._adult:
			hero.character = kind
			for stage in 3:
				hero.stage = stage
				for frame in 96:
					var t := frame / 60.0
					hero.drift = 1.0 if frame < 20 else 0.0
					hero.airborne = frame >= 24 and frame < 75
					hero.vertical = 10.0 - 23.0 * (frame - 24) / 60.0 if hero.airborne else 0.0
					hero.impact = 11.0 if frame >= 75 else 0.0
					actor.pose(t, hero.speed, hero.airborne, hero.drift, stage, false, false)
					actor.pose_travel("", t)
					actor.action(hero, t)
					var skin = actor._adult
					var foot: float = skin.position.y + skin._lowest_sole()
					if not is_finite(foot) or foot < -0.15 or not skin.transform.is_finite():
						print("Apoyo ", kind, " ", stage, " ", frame, " ", foot)
						actor.free()
						quit(8)
						return
				tested += 1
		actor.free()
	print("Formas privadas probadas ", tested)
	print("Pre14 PASS")
	quit()
