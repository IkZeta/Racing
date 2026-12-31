extends SceneTree
const Sim = preload("res://world/sim.gd")
const Map = Sim.Map

func _init() -> void:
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
	print("Pre14 PASS")
	quit()
