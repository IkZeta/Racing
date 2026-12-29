extends RefCounted
# Práctica guiada sobre la simulación real. Cada lección coloca al corredor antes de un
# obstáculo de la pista y comprueba el resultado con el estado y los eventos de Race.
const Race = preload("res://race.gd")
const Trial = preload("res://trial.gd")

# character -1: el elegido en el menú. at, stage, energy y speed: estado inicial.
# limit: distancia a la que se da por fallada. text usa los nombres de las teclas.
const LESSONS := [
	{"id": "run", "title": "Corre y recoge energía", "text": "{run} acelera y {steer} gira.\nRecoge 2 orbes dorados.",
		"character": -1, "stage": 0, "at": 2.0, "speed": 0.0, "limit": 290.0, "late": "Pasa por encima de los orbes"},
	{"id": "jump", "title": "Salta la roca", "text": "Ve por el centro y pulsa {jump}\njusto antes de la roca.",
		"character": -1, "stage": 0, "at": 15.0, "speed": 12.0, "limit": 71.0, "late": "Sáltala por el centro"},
	{"id": "evolve", "title": "Evoluciona", "text": "La energía está al 100 %.\nPulsa {evolve} para ser juvenil.",
		"character": -1, "stage": 0, "energy": 100.0, "at": 205.0, "speed": 15.0, "limit": 420.0, "late": "Evoluciona con la barra llena"},
	{"id": "block", "title": "Bloquea un ataque", "text": "Cuando aparezca el aviso rojo,\npulsa {block} antes de que llegue.",
		"character": -1, "stage": 1, "at": 300.0, "speed": 15.0, "limit": 1500.0, "late": "Bloquea durante el aviso"},
	{"id": "attack", "title": "Lanza una ráfaga", "text": "Mantén al rival a menos de 30 m\ny pulsa {attack}.",
		"character": -1, "stage": 1, "at": 252.0, "speed": 20.0, "limit": 700.0, "late": "Ataca mientras lo tengas delante"},
	{"id": "air", "title": "Nilo vuela", "text": "Desde juvenil, {dash} activa la especialidad.\nVuela por encima de la roca del centro.",
		"character": 0, "stage": 1, "at": 25.0, "speed": 15.0, "limit": 71.0, "late": "Despega más cerca y por el centro"},
	{"id": "dig", "title": "Brote excava", "text": "Pulsa {dash} poco antes de la roca\ny pasa por debajo. No saltes.",
		"character": 4, "stage": 1, "at": 25.0, "speed": 15.0, "limit": 71.0, "late": "Excava más cerca y por el centro"},
	{"id": "water", "title": "Cala surfea", "text": "Salta al mar por la derecha y usa {dash}.\nSigue la curva de los 3 orbes del agua.",
		"character": 2, "stage": 1, "at": 72.0, "speed": 18.0, "limit": 192.0, "late": "Necesitas 3 orbes y un impulso"},
	{"id": "wire", "title": "Cobre sube al cable", "text": "Pulsa {evolve} para ser adulta y después {dash}\ncuando aparezca el aviso del cable.",
		"character": 11, "stage": 1, "energy": 100.0, "at": 34.0, "speed": 15.0, "limit": 166.0, "late": "Evoluciona antes de engancharte"}
]
const ROCK := 71.0
const READ_TIME := 1.5
const RETRY_TIME := 0.5
const PAUSE := 1.4
const SHOT_EVERY := 2.2

var active := false
var finished := false
var index := 0
# wait: leyendo. play: en marcha. done y fail: aviso breve antes de seguir.
var state := "wait"
var reason := ""
var left := 0.0
var _shot := 0.0
var _seen := {}


func lesson() -> Dictionary:
	return LESSONS[index]


func open() -> void:
	active = true
	finished = false


func close() -> void:
	active = false
	finished = false


# Prepara la carrera de la lección actual.
func start(selected: int) -> RefCounted:
	var data := lesson()
	var race = Trial.solo_race(selected if data.character < 0 else data.character)
	var me: Dictionary = race.racers[0]
	me.merge({"distance": data.at, "lane": 0.0, "speed": data.speed, "stage": data.stage,
		"evolved": data.stage > 0, "energy": data.get("energy", 0.0)}, true)
	if data.id == "attack":
		race.racers[1].merge({"finish": 0.0, "distance": data.at + 14.0, "lane": -3.4, "speed": 20.0}, true)
	left = RETRY_TIME if state == "fail" else READ_TIME
	state = "wait"
	_shot = 1.2
	_seen = {}
	return race


# Un paso de la práctica. Devuelve "hold" si la carrera no avanza, "load" si hay que
# preparar otra vez la carrera, "end" al completar la última lección o "" si ha avanzado.
func advance(race, dt: float, command: Dictionary) -> String:
	left -= dt
	if state == "wait":
		if left > 0.0 or command.get("throttle", 0.0) <= 0.0:
			return "hold"
		state = "play"
	elif state != "play" and left <= 0.0:
		if state == "done":
			if index == LESSONS.size() - 1:
				active = false
				finished = true
				index = 0
				state = "wait"
				return "end"
			index += 1
		return "load"
	var me: Dictionary = race.racers[0]
	var before: float = me.distance
	race.step(dt, command, {1: {"throttle": 0.85}})
	if lesson().id == "block":
		_shoot(race, dt)
	for event in race.events:
		if event.source == event.target and event.kind == "hit":
			_seen["rock"] = true
		elif event.source == 0:
			_seen[event.kind] = true
		elif event.target == 0 and event.kind == "block":
			_seen["blocked"] = true
	_seen[Race.travel_mode(me)] = true
	if state == "play":
		_judge(race, me, before)
	return ""


# El atacante va detrás, fuera de cámara, y dispara cada pocos segundos.
func _shoot(race, dt: float) -> void:
	var me: Dictionary = race.racers[0]
	race.racers[1].distance = me.distance - 9.0
	race.racers[1].lane = me.lane
	_shot -= dt
	if state == "play" and _shot <= 0.0 and me.incoming.is_empty() and me.guard == 0.0 and me.block_cd == 0.0:
		_shot = SHOT_EVERY
		race.racers[1].attack_cd = 0.0
		race._attack(1)


func _judge(race, me: Dictionary, before: float) -> void:
	var data := lesson()
	match data.id:
		"run":
			if _orbs(race) >= 2:
				return _end("done")
		"evolve":
			if me.stage > 0:
				return _end("done")
		"block":
			if _seen.has("blocked"):
				return _end("done")
		"attack":
			if _seen.has("hit"):
				return _end("done")
			var gap: float = race.racers[1].distance - me.distance
			if race.racers[1].incoming.is_empty() and (gap <= 0.0 or gap > 40.0):
				return _end("fail", "El rival se queda atrás. Frena un poco" if gap <= 0.0 else "Se escapa. Acércate más")
		"water":
			if race.items.filter(func(item): return item.kind == "orb" and item.lane > Race.SHORE and item.taken & 1).size() >= 3 and _seen.has("dash"):
				return _end("done")
		"wire":
			if _seen.has("charge"):
				return _end("done")
			if me.distance > 125.0 and me.wire.is_empty() and not _seen.has("wire"):
				return _end("fail", "El cable se acaba. Pulsa antes")
		"jump", "air", "dig":
			if before < ROCK and me.distance >= ROCK:
				var used: bool = data.id == "jump" or _seen.has(data.id)
				if not _seen.has("rock") and used and absf(me.lane) < 1.25:
					return _end("done")
	if _seen.has("rock") and data.id in ["jump", "air", "dig"]:
		return _end("fail", "Has chocado con la roca" if data.id == "jump" else data.late)
	if me.distance >= data.limit:
		_end("fail", data.late)


func _end(result: String, why := "") -> void:
	state = result
	reason = why
	left = PAUSE


# Orbes recogidos en la vuelta.
func _orbs(race) -> int:
	return race.items.filter(func(item): return item.kind == "orb" and item.taken & 1).size()
