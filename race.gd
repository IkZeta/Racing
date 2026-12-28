extends RefCounted

const LENGTH: = 800.0
const LAPS := 3
const FINISH := LENGTH * LAPS
const EDGE: = 5.3
const ELEMENTS := [0, 1, 2, 0, 1, 2, 0, 1, 2, 0, 1, 2]
const SKILLS := [
	"Turbo largo", "Escudo al correr", "Gran salto", "Ataque lejano",
	"Impulso veloz", "Absorción", "Golpe potente", "Agilidad",
	"Recarga rápida", "Resistencia", "Afinidad orbital", "Superrampa"
]
const DASH_COOLDOWN: = 4.0
const ATTACK_COOLDOWN: = 3.5
const ATTACK_RANGE: = 30.0
const TIMERS: = ["boost", "stun", "attack_cd", "dash_cd", "guard"]

var racers: Array = []
var items: Array = []
var events: Array = []
var elapsed: = 0.0


func _init(selected: int = 0) -> void :
	for i in range(ELEMENTS.size()):
		racers.append({
			"character": posmod(selected + i, ELEMENTS.size()), "stage": 0,
			"distance": floorf(i / 3.0) * 3.0, "lane": [0.0, -3.4, 3.4][i % 3],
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


func step(dt: float, command: Dictionary, peer_commands: Dictionary = {}) -> void :
	events.clear()

	while dt > 1e-07:
		var tick: = minf(dt, 1.0 / 60.0)
		dt -= tick
		var inputs := [command]
		var lead := 0.0
		for racer in racers:
			lead = maxf(lead, racer.distance)
		for i in range(1, racers.size()):
			# Authoritative caller maps validated remote commands to racer slots.
			if peer_commands.has(i):
				inputs.append(peer_commands[i])
			else:
				inputs.append(_ai(i, lead) if racers[i].finish == 0.0 else {})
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
	if cmd.get("evolve", false) and r.stage < 2 and r.energy >= 100.0:
		r.stage += 1
		r.evolved = true
		r.energy = 0.0
		r.boost = maxf(1.0, r.boost)
		_event("evolve", i, i)
	if cmd.get("jump", false) and r.height == 0.0:
		r.vertical = 10.0 + r.stage * 1.5 + (1.5 if r.character == 2 else 0.0)
	if cmd.get("dash", false) and r.dash_cd == 0.0:
		r.boost = maxf(1.35 if r.character == 0 else 1.0, r.boost)
		if r.character == 1:
			r.guard = maxf(r.guard, 1.0)
		r.dash_cd = 3.2 if r.character == 4 else DASH_COOLDOWN
		_event("dash", i, i)
	if cmd.get("attack", false) and r.attack_cd == 0.0:
		_attack(i)


func attack_range(i: int) -> float:
	return 42.0 if racers[i].character == 3 else ATTACK_RANGE


func attack_target(i: int) -> int:
	var r: Dictionary = racers[i]
	var nearest := attack_range(i)
	var target: = -1
	for j in range(racers.size()):
		var rival: Dictionary = racers[j]
		var gap: float = rival.distance - r.distance
		if gap > 0.0 and gap <= nearest and rival.finish == 0.0 and rival.guard == 0.0:
			nearest = gap
			target = j
	return target


func _attack(i: int) -> void:
	var target := attack_target(i)
	if target == -1:
		return
	var r: Dictionary = racers[i]
	r.attack_cd = 2.8 if r.character == 8 else ATTACK_COOLDOWN
	_event("attack", i, target)
	var advantage: bool = (ELEMENTS[racers[target].character] + 1) % 3 == ELEMENTS[r.character]
	var stun := 0.65 if advantage else 0.4
	_hit(i, target, stun + (0.12 if r.character == 6 else 0.0))
	if r.character == 5:
		r.boost = maxf(r.boost, 0.45)


func _hit(source: int, target: int, duration: float) -> void :
	var r: Dictionary = racers[target]
	r.stun = duration * (0.65 if r.character == 9 else 1.0)
	r.guard = 2.2
	r.speed *= 0.65
	r.boost = 0.0
	_event("hit", source, target)


func _move(i: int, dt: float, cmd: Dictionary) -> void :
	var r: Dictionary = racers[i]
	var steer: = clampf(cmd.get("steer", 0.0), -1.0, 1.0)
	r.steer = move_toward(r.steer, steer, 10.0 * dt)
	r.lane = clampf(r.lane + r.steer * (11.0 if r.character == 7 else 9.0) * dt, - EDGE, EDGE)
	r.vertical -= 23.0 * dt
	r.height = maxf(0.0, r.height + r.vertical * dt)
	if r.height == 0.0:
		r.vertical = 0.0
	var top: float = 22.0 + r.stage * 1.5
	var goal: = top * clampf(cmd.get("throttle", 0.0), 0.0, 1.0)
	if r.boost > 0.0:
		goal += 7.0
	if r.stun > 0.0:
		goal *= 0.55
	r.speed = move_toward(r.speed, goal, dt * (33.0 if r.boost > 0.0 else 17.0))
	if r.stage < 2 and r.speed > 2.0:
		r.energy = minf(100.0, r.energy + 2.7 * dt)
	var before: float = r.distance
	var travel: float = r.speed * dt
	r.distance = minf(FINISH, before + travel)
	if floori(before / LENGTH) != floori(r.distance / LENGTH):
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
			r.boost = maxf(r.boost, 2.2 if r.character == 11 else 1.6)
		elif r.stage < 2:
			r.energy = minf(100.0, r.energy + (22.0 if r.character == 10 else 15.0))
		item.taken |= 1 << i
		_event("pickup", i, i)


func _ai(i: int, lead: float) -> Dictionary:
	var r: Dictionary = racers[i]
	var sector := floori(r.distance / 100.0)
	var offset := fmod(r.distance, 100.0)
	var side := 1.0 if sector % 2 == 0 else -1.0
	# Recover by using more throttle and spending abilities sooner.
	# AI drivers share player speed limits, item rules and cooldowns.
	var urgency := smoothstep(12.0, 80.0, lead - r.distance)
	var style: int = (r.character + sector) % 4
	var lane := side * 3.4
	if offset < 22.0 and r.stage < 2:
		if sector % 8 % 3 == 0:
			lane = 0.0
	elif offset < 48.0 and (style != 0 or urgency > 0.5):
		lane = -side * 3.4
	elif offset < 71.0 and r.evolved and style != 1:
		lane = 0.0
	# Small lateral offsets keep runners visible within each pickup lane.
	lane += (i % 3 - 1) * 0.55
	var to_rock := 71.0 - offset
	var jump: bool = to_rock > 0.0 and to_rock < r.speed * 0.36 and absf(r.lane - side * 3.4) > 1.4
	var sprint := urgency > 0.55 or fmod(elapsed + i * 1.2, 5.0 + style * 0.45) < 0.4
	var attack := urgency > 0.75 or fmod(elapsed + i * 2.2, 5.5 + style) < 0.35
	return {
		"steer": clampf((lane - r.lane) * 1.4, -1.0, 1.0),
		"throttle": lerpf(0.97 - (i % 4) * 0.012, 1.0, urgency),
		"jump": jump, "dash": sprint and r.boost == 0.0 and r.speed > 15.0,
		"evolve": true, "attack": attack
	}
