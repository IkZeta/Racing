extends RefCounted

const LENGTH: = 800.0
const FINISH: = LENGTH * 2.0
const EDGE: = 5.3
const ELEMENTS: = [0, 1, 2, 0]
const DASH_COOLDOWN: = 4.0
const ATTACK_COOLDOWN: = 3.5
const ATTACK_RANGE: = 30.0
const TIMERS: = ["boost", "stun", "attack_cd", "dash_cd", "guard"]

var racers: Array = []
var items: Array = []
var events: Array = []
var elapsed: = 0.0


func _init() -> void :
	for i in range(4):
		racers.append({
			"distance": i * 2.0, "lane": [0.0, -3.4, 3.4, 0.0][i], 
			"speed": 0.0, "height": 0.0, "vertical": 0.0, "steer": 0.0, 
			"energy": 0.0, "evolved": false, "boost": 0.0, "stun": 0.0, 
			"attack_cd": 0.0, "dash_cd": 0.0, "guard": 0.0, "finish": 0.0
		})


	for sector in range(8):
		var base: = 100.0 * sector
		var side: = 1.0 if sector % 2 == 0 else -1.0
		_place(base + 22.0, 0.0 if sector % 3 == 0 else side * 3.4, "orb")
		_place(base + 48.0, - side * 3.4, "pad")
		_place(base + 71.0, 0.0, "rock")
		if sector % 2 == 1:
			_place(base + 71.0, - side * 3.4, "rock")
		_place(base + 87.0, side * 3.4, "orb")


func _place(s: float, lane: float, kind: String) -> void :
	items.append({"s": s, "lane": lane, "kind": kind, "taken": 0})


func _event(kind: String, source: int, target: int) -> void :
	events.append({"kind": kind, "source": source, "target": target})


func rank_of(index: int) -> int:
	var rank: = 1
	var me: Dictionary = racers[index]
	for i in range(racers.size()):
		var rival: Dictionary = racers[i]
		if rival.distance > me.distance:
			rank += 1
		elif rival.distance == me.distance:
			if rival.finish < me.finish or (rival.finish == me.finish and i < index):
				rank += 1
	return rank


func step(dt: float, command: Dictionary) -> void :
	events.clear()

	while dt > 1e-07:
		var tick: = minf(dt, 1.0 / 60.0)
		dt -= tick
		var inputs: = [command, _ai(1), _ai(2), _ai(3)]
		for i in range(racers.size()):
			if racers[i].finish == 0.0:
				_act(i, tick, inputs[i])
		for i in range(racers.size()):
			if racers[i].finish == 0.0:
				_move(i, tick, inputs[i])
		elapsed += tick


func _act(i: int, dt: float, cmd: Dictionary) -> void :
	var r: Dictionary = racers[i]
	for key in TIMERS:
		r[key] = maxf(r[key] - dt, 0.0)
	if r.stun > 0.0:
		return
	if cmd.get("evolve", false) and not r.evolved and r.energy >= 100.0:
		r.evolved = true
		r.energy = 0.0
		r.boost = maxf(1.0, r.boost)
		_event("evolve", i, i)
	if cmd.get("jump", false) and r.height == 0.0:
		r.vertical = 13.0 if r.evolved else 10.0
	if cmd.get("dash", false) and r.dash_cd == 0.0:
		r.boost = maxf(1.0, r.boost)
		r.dash_cd = DASH_COOLDOWN
		_event("dash", i, i)
	if cmd.get("attack", false) and r.attack_cd == 0.0:
		_attack(i)


func _attack(i: int) -> void :
	var r: Dictionary = racers[i]
	var nearest: = ATTACK_RANGE
	var target: = -1
	for j in range(racers.size()):
		var rival: Dictionary = racers[j]
		var gap: float = rival.distance - r.distance
		if gap > 0.0 and gap <= nearest and rival.finish == 0.0:
			nearest = gap
			target = j
	if target == -1 or racers[target].guard > 0.0:
		return
	r.attack_cd = ATTACK_COOLDOWN
	_event("attack", i, target)
	var advantage: bool = (ELEMENTS[target] + 1) % 3 == ELEMENTS[i]
	_hit(i, target, 0.65 if advantage else 0.4)


func _hit(source: int, target: int, duration: float) -> void :
	var r: Dictionary = racers[target]
	r.stun = duration
	r.guard = 2.2
	r.speed *= 0.65
	r.boost = 0.0
	_event("hit", source, target)


func _move(i: int, dt: float, cmd: Dictionary) -> void :
	var r: Dictionary = racers[i]
	var steer: = clampf(cmd.get("steer", 0.0), -1.0, 1.0)
	r.steer = move_toward(r.steer, steer, 10.0 * dt)
	r.lane = clampf(r.lane + r.steer * 9.0 * dt, - EDGE, EDGE)
	r.vertical -= 23.0 * dt
	r.height = maxf(0.0, r.height + r.vertical * dt)
	if r.height == 0.0:
		r.vertical = 0.0
	var top: = 24.0 if r.evolved else 22.0
	var goal: = top * clampf(cmd.get("throttle", 0.0), 0.0, 1.0)
	if r.boost > 0.0:
		goal += 7.0
	if r.stun > 0.0:
		goal *= 0.55
	r.speed = move_toward(r.speed, goal, dt * (33.0 if r.boost > 0.0 else 17.0))
	if not r.evolved and r.speed > 2.0:
		r.energy = minf(100.0, r.energy + 2.0 * dt)
	var before: float = r.distance
	var travel: float = r.speed * dt
	r.distance = minf(FINISH, before + travel)
	if before < LENGTH and r.distance >= LENGTH:
		for item in items:
			item.taken &= ~ (1 << i)
	_cross_items(i, before)
	if r.distance >= FINISH:
		r.finish = elapsed + dt * (FINISH - before) / travel
		r.speed = 0.0
		_event("finish", i, i)


func _cross_items(i: int, before: float) -> void :
	var r: Dictionary = racers[i]
	var lap_start: = floorf(before / LENGTH) * LENGTH
	for item in items:
		var mark: float = lap_start + item.s
		if mark <= before or mark > r.distance or item.taken & (1 << i):
			continue
		var width: = 1.6 if item.kind == "pad" else 1.25
		if absf(item.lane - r.lane) > width:
			continue
		if item.kind == "rock":
			if r.height < 0.8:
				_hit(i, i, 0.55)
			elif r.evolved:
				r.boost = maxf(r.boost, 1.0)
				_event("dash", i, i)
			continue
		if item.kind == "pad":
			if r.height > 0.25:
				continue
			r.boost = maxf(r.boost, 1.6)
		elif not r.evolved:
			r.energy = minf(100.0, r.energy + 15.0)
		item.taken |= 1 << i
		_event("pickup", i, i)


func _ai(i: int) -> Dictionary:
	var r: Dictionary = racers[i]
	var sector: = floori(r.distance / 100.0)
	var offset: = fmod(r.distance, 100.0)
	var side: = 1.0 if sector % 2 == 0 else -1.0
	var lane: = side * 3.4

	if i == 1 and offset < 56.0:
		lane *= -1.0
	elif i == 2 and sector % 8 % 3 == 0 and offset < 25.0:
		lane = 0.0
	elif i == 3:
		lane = 0.0 if sector % 3 != 1 else - side * 3.4
	if r.evolved and offset > 29.0 and offset < 75.0:
		lane = 0.0
	var to_rock: = 71.0 - offset
	var jump: bool = to_rock > 0.0 and to_rock < r.speed * 0.43 and absf(r.lane - side * 3.4) > 1.4
	var sprint: = fmod(elapsed + i * 1.2, 6.0 + i) < 0.4
	return {
		"steer": clampf((lane - r.lane) * 0.95, -1.0, 1.0), 
		"throttle": [1.0, 0.9, 0.94, 0.92][i], 
		"jump": jump, "dash": sprint and r.boost == 0.0 and r.speed > 15.0, 
		"evolve": true, "attack": fmod(elapsed + i * 2.2, 5.5 + i) < 0.5
	}
