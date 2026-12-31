extends "res://world/world.gd"
# Práctica de la isla. Cada intento usa la carrera normal, con los objetos del mapa.
# Los resultados de las acciones los decide la simulación.
const PracticeScreen = preload("res://world/practice_screen.gd")

const LESSONS := [
	{"id": "run", "title": "Corre y recoge dos orbes", "character": 0,
		"text": "Mantén {run} para correr y gira con {steer}.\nPasa por los dos orbes señalados.",
		"late": "Te falta algún orbe. Corrige el rumbo hacia la marca.", "limit": 9.0},
	{"id": "jump", "title": "Salta la roca", "character": 2,
		"text": "Avanza de frente hacia la roca.\nPulsa {jump} un poco antes de llegar.",
		"late": "Pasa por encima de la roca con un salto.", "limit": 5.0},
	{"id": "drift", "title": "Consigue un miniturbo", "character": 1,
		"text": "Acelera, gira con {steer} y mantén {brake}.\nCuando se cargue el derrape, suelta el freno.",
		"late": "Mantén el giro y el freno hasta cargar el miniturbo.", "limit": 7.0},
	{"id": "evolve", "title": "Evoluciona", "character": 5,
		"text": "Tienes la energía al 100 %.\nPulsa {evolve} para alcanzar la forma adulta.",
		"late": "La barra está llena. Usa la evolución.", "limit": 6.0},
	{"id": "block", "title": "Bloquea un ataque", "character": 2,
		"text": "Un rival te dispara desde atrás.\nCuando aparezca el aviso, pulsa {block}.",
		"late": "Bloquea mientras esté visible el aviso del ataque.", "limit": 8.0},
	{"id": "attack", "title": "Lanza una ráfaga", "character": 1,
		"text": "Mantén al rival delante y a menos de 30 m.\nPulsa {attack} y consigue que le alcance el disparo.",
		"late": "Acércate y dispara antes de adelantar al rival.", "limit": 7.0},
	{"id": "air", "title": "Domina el vuelo", "character": 0,
		"text": "Pulsa {dash} para despegar.\nMantén {jump} en vuelo y sube 8 m.",
		"late": "Despega y mantén la subida hasta ganar 8 m.", "limit": 7.0},
	{"id": "dig", "title": "Pasa bajo la roca", "character": 4,
		"text": "Pulsa {dash} para excavar antes de la roca.\nSigue de frente por debajo de ella.",
		"late": "Entra en el túnel antes de llegar a la roca.", "limit": 5.0},
	{"id": "water", "title": "Impúlsate en el río", "character": 2,
		"text": "Corre sobre el agua y pulsa {dash} para impulsarte.\nRecoge el orbe del río durante el impulso.",
		"late": "Usa el impulso sobre el agua antes de recoger el orbe.", "limit": 6.0},
	{"id": "wire", "title": "Viaja por el cable", "character": 11,
		"text": "Ya tienes el tipo eléctrico. Pulsa {dash} bajo el cable.\nRecorre 20 m sin saltar ni soltar el cable.",
		"late": "Engánchate al cable y deja que te lleve.", "limit": 6.0},
	{"id": "leaf", "title": "Rebota entre las copas", "character": 7,
		"text": "Apunta a la seta con {steer} y acelera sin saltar.\nDirige los rebotes hacia dos copas seguidas.",
		"late": "Pisa la seta y apunta hacia la siguiente copa.", "limit": 7.0},
]

const NOTICE_TIME := 1.45
const FIRST_SHOT := 0.95
const SHOT_EVERY := 3.8
const BEHIND := 14.0
const AHEAD := 16.0
const WIRE_METRES := 20.0
const FLIGHT_METRES := 8.0
const LEAF_HOPS := 2

# Las pruebas pueden desactivar por completo la lectura y la escritura.
static var save_path := "user://practica-isla.cfg"

var lesson_index := 0
var passed := {}
# wait: leyendo. play: intento. done y fail: aviso con la simulación detenida.
var status := "wait"
var reason := ""
var notice_left := 0.0
var site := {}
var _sites := {}
var _next_shot := FIRST_SHOT
var _jumped := false
var _cleared := false
var _water_dash := false
var _took_off := false
var _takeoff_y := 0.0
var _climbed := false
var _wire_start := 0.0
var _wire_index := -1
var _sprung := false
var _hops := 0
var _save_failed := false
var _mouse_run := false
var _mouse_aux := false
var _mouse_origin := 0.0
var _mouse_steer := 0.0


func _init() -> void:
	ui.free()
	ui = PracticeScreen.new()
	mode = "practice"
	_load_progress()


func lesson() -> Dictionary:
	return LESSONS[lesson_index]


func instructions() -> String:
	var value: String = lesson().text
	value = value.replace("{steer}", controls.steer_label(show_pad))
	for action in Controls.ACTIONS:
		value = value.replace("{" + action + "}", controls.label(action, show_pad))
	return value


func _load_progress() -> void:
	passed.clear()
	if save_path == "" or not FileAccess.file_exists(save_path):
		return
	var cfg := ConfigFile.new()
	if cfg.load(save_path) != OK:
		return
	for entry in LESSONS:
		var value: Variant = cfg.get_value("lecciones", entry.id, false)
		if value is bool and value:
			passed[entry.id] = true
	# Al volver, proponer la primera pendiente. Se puede elegir cualquiera.
	for i in LESSONS.size():
		if not passed.has(LESSONS[i].id):
			lesson_index = i
			break


func _save_progress() -> void:
	if save_path == "":
		return
	var cfg := ConfigFile.new()
	for entry in LESSONS:
		if passed.has(entry.id):
			cfg.set_value("lecciones", entry.id, true)
	_save_failed = cfg.save(save_path) != OK


func begin() -> void:
	if not site.is_empty():
		restart("racing")


func leave() -> void:
	get_tree().change_scene_to_file("res://world/world.tscn")


func back_from_title() -> void:
	leave()


func set_mode(_step: int) -> void:
	# La práctica conserva la elección del menú de la isla.
	mode = "practice"


func set_level(_level: int) -> void:
	pass


func choose(step: Vector2i) -> void:
	var change := step.y if step.y != 0 else step.x
	pick(posmod(lesson_index + change, LESSONS.size()))


func pick(id: int) -> void:
	if id < 0 or id >= LESSONS.size() or id == lesson_index:
		return
	lesson_index = id
	restart("title")
	effects.sound("tick")


func restart(state: String) -> void:
	mode = "practice"
	show_map = false
	status = "wait"
	reason = ""
	notice_left = 0.0
	_next_shot = FIRST_SHOT
	_jumped = false
	_cleared = false
	_water_dash = false
	_took_off = false
	_climbed = false
	_wire_index = -1
	_wire_start = 0.0
	_sprung = false
	_hops = 0
	# R, BACK y los botones de repetir del mundo piden una cuenta atrás.
	# Aquí basta con soltar los mandos y esperar al acelerador.
	super("racing" if state == "count" else state)
	_takeoff_y = race.racers[0].y
	if site.is_empty():
		phase = "title"
		reason = "No se ha encontrado una salida adecuada en el mapa."


func _new_race(_state: String):
	trial.stop()
	tape = null
	var data := lesson()
	selected = data.character
	var stage := 1
	if data.id == "wire":
		stage = 2
		if "wire" not in Map.routes_for(selected, stage):
			for id in Species.ELEMENTS.size():
				if "wire" in Map.routes_for(id, stage):
					selected = id
					break
	var sim = Sim.solo(selected)
	sim.training = true
	if not _sites.has(data.id):
		_sites[data.id] = _find_site(data.id, sim.items)
	site = _sites[data.id]
	if site.is_empty():
		return sim
	var hero: Dictionary = sim.racers[0]
	hero.stage = stage
	_place(hero, site.at, site.heading)
	match data.id:
		"run":
			hero.speed = 0.0
		"jump", "dig":
			hero.speed = 15.0
		"drift":
			hero.speed = 16.0
		"evolve":
			hero.energy = 100.0
			hero.speed = 14.0
		"block", "attack":
			var rival: Dictionary = sim.racers[1]
			rival.finish = 0.0
			if data.id == "block":
				rival.character = 1
			var distance := -BEHIND if data.id == "block" else AHEAD
			_place(rival, hero.pos + Map.direction(hero.heading) * distance, hero.heading)
			hero.speed = 18.0
			rival.speed = 0.0 if data.id == "block" else 17.625
		"leaf":
			hero.speed = 18.0
		_:
			hero.speed = 12.0
	return sim


# Un rescate también debe devolver al corredor al tramo de la lección.
static func _place(r: Dictionary, at: Vector2, heading: float) -> void:
	r.pos = at
	r.heading = heading
	r.y = Map.probe(at).y
	r.safe = at
	r.safe_heading = heading


static func _start(at: Vector2, heading: float, first := -1, second := -1) -> Dictionary:
	return {"at": at, "heading": heading, "first": first, "second": second}


# Comprobar el suelo entre dos objetos evita escoger un atajo que cruce un barranco.
static func _clear_line(a: Vector2, b: Vector2, zone: int) -> bool:
	var steps := maxi(1, ceili(a.distance_to(b) / 1.5))
	for i in steps + 1:
		var at := a.lerp(b, float(i) / steps)
		var floor_at := Map.probe(at)
		if int(floor_at.x) != zone or Map.built_at(at, floor_at.y):
			return false
	return true


static func _obstacle_between(items: Array, a: Vector2, b: Vector2, skip := -1) -> bool:
	for i in items.size():
		var item: Dictionary = items[i]
		if i == skip or item.kind not in ["rock", "spring"]:
			continue
		var near := Geometry2D.get_closest_point_to_segment(item.at, a, b)
		if near.distance_to(item.at) < 3.6:
			return true
	return false


# Los orbes de las copas no tienen rumbo y están por encima del suelo.
# Buscar una pareja accesible y dejar una pequeña corrección de giro al salir.
static func _orb_pair(items: Array) -> Dictionary:
	var candidates := []
	for i in items.size():
		var item: Dictionary = items[i]
		if item.kind == "orb" and item.has("heading") and item.at.y < Map.MIRADOR.y \
				and Map.zone(item.at) == Map.LAND:
			candidates.append(i)
	var best := {}
	var best_cost := INF
	for i in candidates:
		var first: Dictionary = items[i]
		for j in candidates:
			var second: Dictionary = items[j]
			var gap: float = first.at.distance_to(second.at)
			if gap < 18.0 or gap > 110.0:
				continue
			var heading := Map.bearing(first.at, second.at)
			var bend := absf(wrapf(heading - first.heading, -PI, PI))
			if bend > 1.1:
				continue
			var cost := gap + 20.0 * bend
			if cost >= best_cost:
				continue
			var at: Vector2 = first.at - Map.direction(heading) * 13.0
			if not _clear_line(at, second.at, Map.LAND) or _obstacle_between(items, at, second.at):
				continue
			best = _start(at, heading + 0.16, i, j)
			best_cost = cost
	return best


static func _rock_site(items: Array) -> Dictionary:
	for distance in [24.0, 20.0, 16.0]:
		for i in items.size():
			var item: Dictionary = items[i]
			if item.kind != "rock" or item.at.y >= Map.MIRADOR.y:
				continue
			var forward := Map.direction(item.heading)
			var at: Vector2 = item.at - forward * distance
			var end: Vector2 = item.at + forward * 5.0
			if _clear_line(at, end, Map.LAND) and not _obstacle_between(items, at, end, i):
				return _start(at, item.heading, i)
	return {}


static func _water_site(items: Array) -> Dictionary:
	for distance in [20.0, 16.0, 12.0]:
		for i in items.size():
			var item: Dictionary = items[i]
			if item.kind != "orb" or not item.has("heading") or item.at.y >= Map.MIRADOR.y:
				continue
			if Map.zone(item.at) != Map.WATER:
				continue
			var at: Vector2 = item.at - Map.direction(item.heading) * distance
			if _clear_line(at, item.at, Map.WATER) and not _obstacle_between(items, at, item.at):
				return _start(at, item.heading, i)
	return {}


static func _cable_site(items: Array) -> Dictionary:
	for index in Map.wires().size():
		var length := Map.wire_length(index)
		var s := 2.0
		while s + WIRE_METRES + 12.0 < length:
			var point := Map.wire_point(index, s)
			var next := Map.wire_point(index, s + 5.0)
			var at := Vector2(point.x, point.z)
			var ahead := Vector2(next.x, next.z)
			if at.y < Map.MIRADOR.y and _clear_line(at, ahead, Map.LAND) \
					and not _obstacle_between(items, at, ahead):
				return _start(at, Map.bearing(at, ahead))
			s += 5.0
	return {}


static func _grove_site(items: Array) -> Dictionary:
	for distance in [19.0, 16.0, 13.0]:
		for i in items.size():
			var item: Dictionary = items[i]
			if item.kind != "spring":
				continue
			var grove: Dictionary = Map.canopies()[item.grove]
			if grove.spots.size() < LEAF_HOPS or item.at.y >= Map.MIRADOR.y:
				continue
			var top: Vector3 = grove.spots[0]
			var heading := Map.bearing(item.at, Vector2(top.x, top.z))
			var at: Vector2 = item.at - Map.direction(heading) * distance
			if not _clear_line(at, item.at, Map.LAND) or _obstacle_between(items, at, item.at, i):
				continue
			# Quien acelere sin mirar pasará junto a la seta.
			return _start(at, heading + asin(5.0 / distance), i)
	return {}


func _find_site(id: String, items: Array) -> Dictionary:
	match id:
		"run":
			return _orb_pair(items)
		"jump", "dig":
			return _rock_site(items)
		"water":
			return _water_site(items)
		"wire":
			return _cable_site(items)
		"leaf":
			return _grove_site(items)
	# La primera recta deja espacio detrás para el atacante y delante para el blanco.
	var kind := "air" if id == "air" else "land"
	for leg in Map.LEGS:
		if leg[0] != kind:
			continue
		var line: Array = leg[1]
		var heading := Map.bearing(line[0], line[1])
		if id == "air":
			return _start(line[0], heading)
		var distance := 18.0
		if id == "drift":
			distance = 12.0
		elif id == "evolve":
			distance = 28.0
		return _start(Map.along(line, distance), heading)
	return {}


func _clear_controls() -> void:
	super()
	_mouse_run = false
	_mouse_aux = false
	_mouse_steer = 0.0


func _input(ev: InputEvent) -> void:
	if not focused or settings.visible or controls_menu.visible:
		super(ev)
		return
	if ev is InputEventMouseMotion and _mouse_run:
		_mouse_steer = clampf((ev.position.x - _mouse_origin) / 105.0, -1.0, 1.0)
		return
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed:
			_mouse_run = false
			_mouse_steer = 0.0
			return
		if ev.button_index == MOUSE_BUTTON_RIGHT and not ev.pressed:
			_mouse_aux = false
			return
		if ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			show_pad = false
			match phase:
				"title":
					ui.practice_click(ev.position)
					return
				"results":
					if PracticeScreen.AGAIN.has_point(ev.position):
						restart("racing")
					elif PracticeScreen.LIST.has_point(ev.position):
						restart("title")
					return
				"paused":
					if PracticeScreen.CONTINUE_BUTTON.has_point(ev.position):
						phase = resume_phase
						return
					if PracticeScreen.LIST.has_point(ev.position):
						restart("title")
						return
				"racing":
					if PracticeScreen.RETRY.has_point(ev.position):
						restart("racing")
					elif PracticeScreen.PAUSE_BUTTON.has_point(ev.position):
						_pause()
					else:
						_mouse_run = true
						_mouse_origin = ev.position.x
						_mouse_steer = 0.0
					return
		if phase == "racing" and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
			show_pad = false
			_mouse_aux = true
			match lesson().id:
				"jump": _queue_action("jump")
				"evolve": _queue_action("evolve")
				"block": _queue_action("block")
				"attack": _queue_action("attack")
				"air":
					if race.racers[0].mode != "air":
						_queue_action("dash")
				"dig", "water", "wire": _queue_action("dash")
			return
	super(ev)


func command() -> Dictionary:
	var order := super()
	if _mouse_run:
		order.throttle = 1.0
		order.steer = _mouse_steer
	if _mouse_aux and lesson().id == "drift" and order.throttle > 0.2:
		order.dive = true
	if race.racers[0].mode == "air" and (_mouse_aux or controls.analog("jump", axes) > 0.1):
		order.rise = true
	return order


func _physics_process(dt: float) -> void:
	# En los resultados de una carrera siguen llegando los demás puestos.
	# La pantalla final de práctica conserva el último rebote tal como quedó.
	if phase == "results" and not settings.visible:
		ui.queue_redraw()
		clock += dt
		score.update(phase, 0.0, false, 0.0, effects.muted, dt)
		update_view(dt)
		return
	super(dt)


func advance(orders: Dictionary) -> void:
	if phase != "racing" or site.is_empty():
		return
	if status in ["done", "fail"]:
		notice_left -= Sim.TICK
		if notice_left <= 0.0:
			_after_notice()
		return
	var order := Species.clean_order(orders.get(0, {}))
	if status == "wait":
		if order.throttle <= 0.0:
			return
		status = "play"
	var data := lesson()
	var hero: Dictionary = race.racers[0]
	# Evitar que una salida del recorrido llegue a convertirse en una carrera.
	if race.remaining(hero) < 10.0:
		_end_attempt(false, "Te has alejado de la zona de práctica.")
		return
	var commands := {0: order}
	match data.id:
		"block":
			var rival: Dictionary = race.racers[1]
			_place(rival, hero.pos - Map.direction(hero.heading) * BEHIND, hero.heading)
			rival.speed = 0.0
			var shoot: bool = race.elapsed >= _next_shot and hero.incoming.is_empty() \
					and hero.guard == 0.0 and rival.attack_cd == 0.0
			# Sim._advance llama a Combat.attack con esta orden. El aviso, el
			# tiempo de vuelo y el bloqueo son los mismos que contra un rival.
			commands[1] = {"throttle": 0.0, "steer": 0.0, "attack": shoot}
		"attack":
			commands[1] = {"throttle": 0.75, "steer": 0.0}
	var before: Vector2 = hero.pos
	var old_mode: String = hero.mode
	var old_y: float = hero.y
	# Conserva los sonidos, las reacciones y los efectos del mundo.
	super(commands)
	_judge(hero, order, before, old_mode, old_y)


func _judge(hero: Dictionary, order: Dictionary, before: Vector2, old_mode: String, old_y: float) -> void:
	var data := lesson()
	var id: String = data.id
	for event in race.events:
		if event.kind == "attack" and event.source == 1 and event.target == 0:
			_next_shot = race.elapsed + SHOT_EVERY
		if id == "block" and event.target == 0:
			if event.kind == "block" and hero.block_cd > 0.0:
				_end_attempt(true)
				return
			if event.kind in ["strike", "dodge"]:
				notify("Espera el próximo aviso y pulsa " + controls.label("block", show_pad))
		if id == "attack" and event.kind == "strike" and event.source == 0 and event.target == 1:
			_end_attempt(true)
			return
		if event.source != 0:
			continue
		match event.kind:
			"rescue":
				_end_attempt(false, event.note)
				return
			"hit":
				if id in ["jump", "dig"]:
					_end_attempt(false, "Has chocado con la roca. Actúa un poco antes.")
					return
			"jump":
				_jumped = true
			"turbo":
				if id == "drift":
					_end_attempt(true)
					return
			"evolve":
				if id == "evolve":
					_end_attempt(true)
					return
			"dash":
				if id == "water" and Map.zone(before, old_y) == Map.WATER and hero.boost > 0.0:
					_water_dash = true
			"spring":
				if id == "leaf" and hero.pos.distance_to(race.items[site.first].at) < 3.4:
					_sprung = true
			"canopy":
				if id == "leaf" and _sprung:
					_hops = hero.hop
					if _hops >= LEAF_HOPS:
						_end_attempt(true)
						return
	match id:
		"run":
			if hero.taken.has(site.first) and hero.taken.has(site.second):
				_end_attempt(true)
				return
			var last: Vector2 = race.items[site.second].at
			var course: Vector2 = (last - site.at).normalized()
			if (hero.pos - last).dot(course) > 7.0:
				_end_attempt(false, data.late)
				return
		"jump", "dig":
			var rock: Dictionary = race.items[site.first]
			var forward := Map.direction(site.heading)
			var from: float = (before - rock.at).dot(forward)
			var to: float = (hero.pos - rock.at).dot(forward)
			if from < 0.0 and to >= 0.0:
				var across: float = absf((hero.pos - rock.at).cross(forward))
				var valid_jump: bool = _jumped and hero.airborne and hero.mode == "" and hero.y >= rock.y + 0.8
				var valid_dig: bool = hero.mode == "dig" and hero.y < rock.y
				_cleared = across < 1.8 and (valid_jump if id == "jump" else valid_dig)
				if not _cleared:
					_end_attempt(false, "Cruza por el centro de la roca con la habilidad indicada.")
					return
			if _cleared and to > 2.0:
				_end_attempt(true)
				return
			if not hero.airborne:
				_jumped = false
		"attack":
			var rival: Dictionary = race.racers[1]
			if rival.incoming.is_empty():
				var gap: Vector2 = rival.pos - hero.pos
				if gap.dot(Map.direction(hero.heading)) <= 0.0:
					_end_attempt(false, "Has dejado atrás al rival. Dispara antes de adelantarlo.")
					return
				if gap.length() > Combat.reach(hero) + 8.0:
					_end_attempt(false, "El rival se ha escapado. Mantén el acelerador.")
					return
		"air":
			if hero.mode == "air":
				if old_mode != "air":
					_took_off = true
					_takeoff_y = old_y
					_climbed = false
				if order.get("rise", false):
					_climbed = true
				if _climbed and hero.y - _takeoff_y >= FLIGHT_METRES:
					_end_attempt(true)
					return
			elif _took_off:
				_end_attempt(false, "Has aterrizado antes de subir 8 m.")
				return
		"water":
			var orb: Dictionary = race.items[site.first]
			if hero.taken.has(site.first):
				if _water_dash and hero.boost > 0.0 and Sim.route(hero) == "water" and not hero.airborne:
					_end_attempt(true)
				else:
					_end_attempt(false, "Recogiste el orbe sin impulso sobre el agua.")
				return
			if (hero.pos - orb.at).dot(Map.direction(site.heading)) > 4.0:
				_end_attempt(false, "Has pasado de largo. Apunta al orbe del río.")
				return
		"wire":
			if hero.mode == "wire":
				if _wire_index < 0:
					_wire_index = hero.wire
					_wire_start = hero.along
				if hero.wire == _wire_index and absf(hero.along - _wire_start) >= WIRE_METRES:
					_end_attempt(true)
					return
			elif _wire_index >= 0:
				_end_attempt(false, "Has soltado el cable antes de recorrer 20 m.")
				return
			elif not Sim.can_wire(hero) and hero.pos.distance_to(site.at) > 12.0:
				_end_attempt(false, "Has dejado atrás el cable. Engánchate al salir.")
				return
		"leaf":
			var spring: Dictionary = race.items[site.first]
			if _sprung and not hero.airborne:
				_end_attempt(false, "Has tocado el suelo. Gira hacia la siguiente copa.")
				return
			if not _sprung and (hero.pos - spring.at).dot((spring.at - site.at).normalized()) > 4.0:
				_end_attempt(false, "Has pasado junto a la seta. Pisa el centro sin saltar.")
				return
	if race.elapsed >= data.limit:
		_end_attempt(false, data.late)


func _end_attempt(success: bool, why := "") -> void:
	if status != "play":
		return
	status = "done" if success else "fail"
	notice_left = NOTICE_TIME
	reason = why
	if success:
		passed[lesson().id] = true
		_save_progress()
		effects.sound("pass")
	else:
		effects.sound("alert")


func _after_notice() -> void:
	if status == "done":
		if lesson_index == LESSONS.size() - 1:
			phase = "results"
			_clear_controls()
			speed_mix.stop()
			effects.stop_audio()
			effects.sound("finish")
			return
		lesson_index += 1
	restart("racing")


# Punto real al que dirigir la mirada. En las copas cambia en cada rebote.
func objective() -> Dictionary:
	if site.is_empty():
		return {}
	var hero: Dictionary = race.racers[0]
	match lesson().id:
		"run":
			var index: int = site.second if hero.taken.has(site.first) else site.first
			return race.items[index]
		"jump", "dig", "water":
			return race.items[site.first]
		"leaf":
			var spring: Dictionary = race.items[site.first]
			if not _sprung:
				return spring
			var grove: Dictionary = Map.canopies()[spring.grove]
			if _hops < grove.spots.size():
				var top: Vector3 = grove.spots[_hops]
				return {"at": Vector2(top.x, top.z), "y": top.y}
	return {}


func progress_text() -> String:
	if site.is_empty():
		return reason
	var hero: Dictionary = race.racers[0]
	match lesson().id:
		"run":
			var count := int(hero.taken.has(site.first)) + int(hero.taken.has(site.second))
			return "ORBES    %d / 2" % count
		"jump", "dig":
			var distance: float = (race.items[site.first].at - hero.pos).dot(Map.direction(site.heading))
			if lesson().id == "jump" and distance <= 13.0 and distance > 3.0 and not hero.airborne:
				return "¡SALTA AHORA!    " + controls.label("jump", show_pad)
			if hero.mode == "dig":
				return "BAJO TIERRA    •    Sigue de frente"
			return "ROCA    %d m" % maxi(0, ceili(distance))
		"drift":
			if hero.slide >= Sim.DRIFT_LEVELS[0]:
				return "¡SUELTA EL FRENO!    " + controls.label("brake", show_pad)
			if hero.drift != 0.0:
				return "DERRAPE    %d %%" % floori(100.0 * hero.slide / Sim.DRIFT_LEVELS[0])
			return "Gira y mantén " + controls.label("brake", show_pad) + " sin dejar de acelerar"
		"evolve":
			return "ENERGÍA    %d %%" % roundi(hero.energy)
		"block":
			if not hero.incoming.is_empty():
				return "¡BLOQUEA AHORA!    " + controls.label("block", show_pad)
			if message_left > 0.0 and status == "play":
				return message
			return "Espera el aviso de ataque"
		"attack":
			var rival: Dictionary = race.racers[1]
			if not rival.incoming.is_empty():
				return "RÁFAGA EN CAMINO"
			var gap: float = hero.pos.distance_to(rival.pos)
			return "RIVAL    %d m    •    %s" % [roundi(gap), "A tiro" if Combat.target(race.racers, 0) == 1 else "Apunta hacia él"]
		"air":
			var height := maxf(0.0, hero.y - _takeoff_y) if _took_off else 0.0
			return "ALTURA GANADA    %.1f / 8 m" % height
		"water":
			return "¡IMPULSO ACTIVO!" if _water_dash and hero.boost > 0.0 else "Usa el impulso antes del orbe"
		"wire":
			if hero.mode == "wire":
				return "CABLE    %d / 20 m" % mini(20, floori(absf(hero.along - _wire_start)))
			return "CABLE AL ALCANCE    " + controls.label("dash", show_pad) if Sim.can_wire(hero) else "Acércate al cable"
		"leaf":
			return "COPAS    %d / %d" % [_hops, LEAF_HOPS] if _sprung else "Pisa la seta sin saltar"
	return ""
