extends SceneTree
const Race = preload("res://race.gd")
func _init():
	for i in range(12):
		var r = Race.new(i)
		assert(r.racers[0].character == i)
		assert(r.racers.size() == 12)
		r.racers[1].distance = 1.0
		r._attack(0)
		assert(r.racers[1].stun > 0.0)
		assert(r._ai(1,100.0).throttle == 1.0)
	var race = Race.new(7)
	race.step(1.0/60.0, {}, {1: {"throttle": 0.0}})
	assert(race.racers[1].speed == 0 and race.racers[2].speed > 0)
	race = Race.new(7)
	for tick in range(8000):
		race.step(1.0/60.0, race._ai(0, race.racers[0].distance))
	for r in race.racers:
		print(r.character, " ",r.finish, " ",r.stage)
		assert(r.stage == 2 and r.finish > 0 and r.distance == 2400)
	quit()
