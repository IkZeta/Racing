extends SceneTree
const Sim = preload("res://world/sim.gd")

func _initialize():
	var bad := false
	for level in [1, 0, 2]:
		var race := Sim.new(4 * level, level, 130 + level)
		print("Vuelta ", Sim.Cup.total)
		var fails := {}
		var forms := []
		for step in 54000:
			race.step()
			for e in race.events:
				var r: Dictionary = race.racers[e.source]
				if e.kind == "recover":
					var key = [r.gate, r.brain.next]
					fails[key] = fails.get(key, 0) + 1
				if e.kind == "evolve":
					forms.append(roundi(race.elapsed))
			if step % 120 == 0 and race.racers.all(func(r): return r.finish > 0.0):
				break
		print(level, " ", race.racers.map(func(r):return [r.character, roundi(r.finish), r.stage, r.gate]), " evol ", forms," rescates ", fails)
		for r in race.racers:
			bad = bad or r.finish < 480 or r.finish > 740 or r.stage != 2
	quit(int(bad))
