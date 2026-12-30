extends Node3D
# Escena del mundo abierto: entrada, cámara, corredores y sonido. Reglas en sim.gd.
const Race = preload("res://race.gd")
const Map = preload("res://world/map.gd")
const Sim = preload("res://world/sim.gd")
const Scenery = preload("res://world/scenery.gd")
const Surge = preload("res://world/surge.gd")
const Screen = preload("res://world/screen.gd")
const Runner = preload("res://runner.gd")
const Wake = preload("res://travel_wake.gd")
const Effects = preload("res://effects.gd")
const Controls = preload("res://controls.gd")
const Combat = preload("res://world/combat.gd")
const RUNNER_SCALE := 0.9
# Cámara por medio: distancia, altura y punto de mira.
const SHOTS := {"": [0.0, 0.0, 0.0], "water": [0.5, -0.45, 0.1], "air": [1.5, 0.35, -0.5], "wire": [1.0, 0.2, -0.3], "dig": [0.0, 0.1, 0.55]}
const VIEW := 190.0

var race := Sim.new()
var sheet := preload("res://world/sheet.gd").new()
var scenery := Scenery.new()
var surge := Surge.new()
var drifting := 0.0
var ui = Screen.new()
var effects = Effects.new()
var controls = Controls.new()
var settings := preload("res://settings.gd").new()
var sun := DirectionalLight3D.new()
var camera := Camera3D.new()
# settings.gd espera estos nodos en la escena que configura.
var track = self
var _clouds := Node3D.new()
var speed_mix := Node.new()
var actors := []
var wakes := []
var foams := []
var shadows := []
var colors := []
var selected := 0
var difficulty := 1
var phase := "title"
var resume_phase := "racing"
var pending := 3.0
var clock := 0.0
var follow := 0.0
var message := ""
var message_left := 0.0
var denied_left := 0.0
var focused := true
# Estado visual que leen las piezas compartidas de hud.gd.
var rush_mix := 0.0
var impulse_age := 1.0
var evolution_age := 9.0
var camera_bank := 0.0
var shot := Vector3.ZERO
var shake := 0.0
var show_pad := false
var show_map := false
var stick_latched := false
var presses := {}
var held := {}
var pad_buttons := {}
var axes := {}


func _ready() -> void:
	controls.load_saved()
	show_pad = not Input.get_connected_joypads().is_empty()
	_light()
	add_child(_clouds)
	add_child(speed_mix)
	add_child(scenery)
	scenery.build(race.items)
	scenery.landscape.light(scenery,_clouds)
	for i in 12:
		var actor = Runner.new()
		add_child(actor)
		actor.build(i)
		actor.scale = Vector3.ONE * RUNNER_SCALE
		actors.append(actor)
		var wake = Wake.new()
		add_child(wake)
		wakes.append(wake)
		foams.append(Surge.wake())
		add_child(foams[i])
		shadows.append(_shadow())
	add_child(surge)
	add_child(effects)
	# Solo los sonidos y destellos: los objetos los dibuja scenery.gd.
	effects.build(null, {"items": []}, RUNNER_SCALE)
	add_child(camera)
	camera.far = 1500.0
	camera.current = true
	var overlay := CanvasLayer.new()
	add_child(overlay)
	ui.game = self
	overlay.add_child(ui)
	settings.setup(self)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	restart("title")


func _light() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("1673d6")
	sky_mat.sky_horizon_color = Color("a5e6ff")
	sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
	sky_mat.ground_bottom_color = Color("34b3cf")
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky_mat
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("cfddff")
	env.ambient_light_energy = 0.56
	env.ambient_light_sky_contribution = 0.0
	env.fog_enabled = true
	env.fog_light_color = Color("a8ddff")
	env.fog_density = 0.00125
	env.fog_sky_affect = 0.0
	var node := WorldEnvironment.new()
	node.environment = env
	add_child(node)
	sun.rotation_degrees = Vector3(-49, -35, 0)
	sun.light_color = Color("fff0d6")
	sun.light_energy = 0.60
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(sun)


func _shadow() -> MeshInstance3D:
	var disc := CylinderMesh.new()
	disc.height = 0.01
	disc.top_radius = 0.6
	disc.bottom_radius = 0.6
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("1b103366")
	disc.material = mat
	var node := MeshInstance3D.new()
	node.mesh = disc
	add_child(node)
	return node


func restart(state: String) -> void:
	# Al cambiar de tarjeta se conserva la inclinación hasta soltar el stick.
	if state != "title" or phase != "title":
		show_map = false
		_clear_controls()
	race = Sim.new(selected, difficulty, randi() if state == "count" else 1)
	colors = race.racers.map(func(r): return Screen.COLORS[r.character])
	phase = state
	pending = 3.0
	message_left = 0.0
	follow = 0.0
	rush_mix = 0.0
	sheet.start(race)
	impulse_age = 1.0
	evolution_age = 9.0
	camera_bank = 0.0
	shake = 0.0
	effects.stop_audio()
	effects.clear_fx()
	if state == "count":
		effects.sound("tick")
	update_view(0.0)


func leave() -> void:
	get_tree().quit()


func back_from_title() -> void:
	if show_map:
		show_map = false
	else:
		leave()


func choose(step: Vector2i) -> void:
	if show_map and step.x != 0:
		pick(posmod(selected + step.x, Screen.NAMES.size()))
	else:
		pick(Screen.Menu.neighbor(selected, step))


func pick(id: int) -> void:
	if selected == id:
		return
	selected = id
	restart("title")
	effects.sound("tick")


func set_level(level: int) -> void:
	difficulty = posmod(level, 3)
	effects.sound("tick")


func notify(text: String) -> void:
	message = text
	message_left = 1.6


func _clear_controls() -> void:
	presses.clear()
	held.clear()
	pad_buttons.clear()
	axes.clear()
	stick_latched = false


func _pause() -> void:
	resume_phase = phase
	phase = "paused"
	_clear_controls()
	effects.stop_audio()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		focused = false
		if phase in ["count", "racing"]:
			_pause()
		_clear_controls()
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN]:
		focused = true
	else:
		return
	if is_node_ready() and DisplayServer.get_name() != "headless":
		settings.limit(settings.values)


func _queue_action(action: String) -> void:
	if phase == "racing" and action in ["jump", "dash", "evolve", "attack", "block"]:
		presses[action] = true


func _input(ev: InputEvent) -> void:
	if not focused:
		return
	if settings.visible:
		if not ev is InputEventKey:
			settings.handle(ev)
		return
	if ev is InputEventJoypadButton:
		_pad(ev)
	elif ev is InputEventJoypadMotion:
		_stick(ev)
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and phase == "title":
		show_pad = false
		Screen.Menu.click(self, ev.position)
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and phase == "results":
		show_pad = false
		if Rect2(844, 604, 360, 62).has_point(ev.position):
			restart("count")
		elif Rect2(76, 604, 360, 62).has_point(ev.position):
			restart("title")


func _pad(ev: InputEventJoypadButton) -> void:
	if not ev.pressed:
		pad_buttons.erase(ev.button_index)
		return
	if pad_buttons.has(ev.button_index):
		return
	show_pad = true
	pad_buttons[ev.button_index] = true
	match [phase, ev.button_index]:
		["title", JOY_BUTTON_A], ["results", JOY_BUTTON_A], ["paused", JOY_BUTTON_BACK], ["racing", JOY_BUTTON_BACK]:
			restart("count")
		["title", JOY_BUTTON_B]: back_from_title()
		["title", JOY_BUTTON_Y]: show_map = not show_map
		["title", JOY_BUTTON_DPAD_LEFT]: choose(Vector2i.LEFT)
		["title", JOY_BUTTON_DPAD_RIGHT]: choose(Vector2i.RIGHT)
		["title", JOY_BUTTON_DPAD_UP]: choose(Vector2i.UP)
		["title", JOY_BUTTON_DPAD_DOWN]: choose(Vector2i.DOWN)
		["title", JOY_BUTTON_LEFT_SHOULDER]: set_level(difficulty - 1)
		["title", JOY_BUTTON_RIGHT_SHOULDER]: set_level(difficulty + 1)
		["results", JOY_BUTTON_B], ["paused", JOY_BUTTON_B]: restart("title")
		["racing", JOY_BUTTON_START], ["count", JOY_BUTTON_START]: _pause()
		["paused", JOY_BUTTON_START]: phase = resume_phase
		["paused", JOY_BUTTON_LEFT_STICK]: settings.open()
		_: _queue_action(controls.action_of("mando", ev.button_index))


func _stick(ev: InputEventJoypadMotion) -> void:
	if absf(ev.axis_value) > 0.3:
		show_pad = true
	var before := axes.duplicate()
	axes[ev.axis] = ev.axis_value
	for code in [Controls.axis_code(ev.axis, 1.0), Controls.axis_code(ev.axis, -1.0)]:
		if Controls.axis_strength(code, before) <= 0.5 and Controls.axis_strength(code, axes) > 0.5:
			_queue_action(controls.action_of("mando", code))
	if phase == "title" and ev.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		var tilt := Vector2(axes.get(JOY_AXIS_LEFT_X, 0.0), axes.get(JOY_AXIS_LEFT_Y, 0.0))
		if tilt.length() < 0.25:
			stick_latched = false
		elif not stick_latched and absf(ev.axis_value) > 0.65:
			stick_latched = true
			var step := Vector2i.RIGHT if ev.axis == JOY_AXIS_LEFT_X else Vector2i.DOWN
			choose(step if ev.axis_value > 0 else -step)


func _unhandled_key_input(ev: InputEvent) -> void:
	if not focused or ev.echo:
		return
	if settings.visible:
		settings.handle(ev)
		return
	var key: int = ev.keycode
	if not ev.pressed:
		held.erase(key)
		return
	show_pad = false
	if phase != "paused":
		held[key] = true
	if key == KEY_M:
		effects.set_muted(not effects.muted)
	elif key in [KEY_ENTER, KEY_KP_ENTER] and phase in ["title", "results"]:
		restart("count")
	elif key == KEY_R and phase in ["racing", "paused", "results"]:
		restart("count")
	elif phase == "title":
		match key:
			KEY_ESCAPE: back_from_title()
			KEY_TAB: show_map = not show_map
			KEY_A, KEY_LEFT: choose(Vector2i.LEFT)
			KEY_D, KEY_RIGHT: choose(Vector2i.RIGHT)
			KEY_W, KEY_UP: choose(Vector2i.UP)
			KEY_S, KEY_DOWN: choose(Vector2i.DOWN)
			KEY_Q: set_level(difficulty - 1)
			KEY_E: set_level(difficulty + 1)
	elif phase == "paused":
		match key:
			KEY_ESCAPE: phase = resume_phase
			KEY_Q: restart("title")
			KEY_F2: settings.open()
	elif key == KEY_ESCAPE:
		if phase == "racing" or phase == "count":
			_pause()
		else:
			restart("title")
	else:
		_queue_action(controls.action_of("teclado", key))


# El salto sube y el freno baja durante el vuelo.
func command() -> Dictionary:
	var order := presses.duplicate()
	presses.clear()
	var right: bool = controls.pressed("right", held, pad_buttons)
	var left: bool = controls.pressed("left", held, pad_buttons)
	order.steer = float(right) - float(left) if right or left else controls.analog("right", axes) - controls.analog("left", axes)
	order.throttle = 1.0 if controls.pressed("run", held, pad_buttons) else controls.analog("run", axes)
	var brake: bool = controls.pressed("brake", held, pad_buttons) or controls.analog("brake", axes) > 0.1
	if race.racers[0].mode == "air":
		order.rise = controls.pressed("jump", held, pad_buttons)
		order.dive = brake
	elif brake:
		order.throttle = 0.0
	return order


func _physics_process(dt: float) -> void:
	if settings.visible:
		settings.tick()
		return
	ui.queue_redraw()
	if phase == "paused":
		return
	clock += dt
	message_left -= dt
	denied_left -= dt
	if phase == "count":
		var old := ceili(pending)
		pending -= dt
		if pending <= 0.001:
			phase = "racing"
			notify("¡YA!")
			effects.sound("go")
		elif ceili(pending) < old:
			effects.sound("tick")
	elif phase == "racing":
		advance({0: command()})
	elif phase == "results" and race.elapsed < 150.0:
		race.step()
	update_view(dt)


func advance(orders: Dictionary) -> void:
	var hero: Dictionary = race.racers[0]
	var energy: float = hero.energy
	var pushed: float = hero.boost
	if orders.has(0) and orders[0].get("attack", false) and hero.attack_cd == 0.0 and Combat.target(race.racers, 0) < 0:
		notify("Sin rival a tiro")
	race.step(orders)
	var split: Dictionary = sheet.follow(race)
	if split and hero.finish == 0.0:
		notify("Sector %d    %.2f s    %s" % [sheet.sectors.size(), split.time, Map.ROUTES[split.route].name])
	if energy < 100.0 and hero.energy >= 100.0:
		notify("¡Listo!   %s   Evolucionar" % controls.label("evolve", show_pad))
	if hero.boost > pushed + 0.2:
		impulse_age = 0.0
	for event in race.events:
		var mine: bool = event.source == 0
		if mine or event.target == 0 or (event.kind in ["dash", "evolve", "attack", "strike", "block", "dodge"] \
				and actors[race.racers[event.source].character].visible and actors[race.racers[event.target].character].visible):
			var shown: Dictionary = event.duplicate()
			shown.kind = "hit" if event.kind == "strike" else event.kind
			effects.event(shown, race.racers.map(func(r): return actors[r.character]), colors)
		if event.kind in ["attack", "strike", "block", "dodge"]:
			_fight(event)
			continue
		if not mine:
			continue
		match event.kind:
			"denied":
				if denied_left <= 0.0:
					notify(event.note)
					effects.sound("alert")
					denied_left = 2.0
			"rescue":
				notify(event.note)
				effects.sound("hit")
			"evolve":
				var before := Map.routes_for(hero.character, hero.stage - 1)
				var opened := Sim.routes(hero).filter(func(key): return key not in before)
				notify("¡Evolución!" + ("   Nueva ruta: " + Map.ROUTES[opened[0]].name if opened else ""))
				effects.sound("evolve")
				evolution_age = 0.0
			"spring": effects.sound("jump")
			"canopy":
				notify("Copas  " + event.note)
				var ends: bool = event.note.get_slice(" / ", 0) == event.note.get_slice(" / ", 1)
				effects.sound("dash" if ends else "jump")
				if ends:
					impulse_age = 0.0
			"finish":
				phase = "results"
				effects.sound("finish")
			_: effects.sound(event.kind)


func _fight(event: Dictionary) -> void:
	if event.source != 0 and event.target != 0:
		return
	var rival: String = Screen.NAMES[race.racers[event.target if event.source == 0 else event.source].character]
	match event.kind:
		"attack":
			effects.sound("alert" if event.target == 0 else "attack")
		"strike":
			notify("¡%s te alcanza!" % rival if event.target == 0 else "¡Alcanzas a %s!" % rival)
			effects.sound("hit")
			if event.target == 0:
				shake = 1.0
		"block":
			notify("¡Bloqueado!" if event.target == 0 else rival + " bloquea")
			effects.sound("block")
		"dodge":
			notify("¡Esquivado!" if event.target == 0 else rival + " esquiva")
			effects.sound("dodge")


func update_view(dt: float) -> void:
	var hero: Dictionary = race.racers[0]
	impulse_age += dt
	evolution_age += dt
	shake = maxf(0.0, shake - dt * 3.0)
	var rush: float = clampf(hero.boost * 2.0, 0.0, 1.0) if phase == "racing" else 0.0
	rush_mix = lerpf(rush_mix, rush, 1.0 - exp(-8.0 * dt)) if dt > 0.0 else rush
	_follow(hero, dt)
	scenery.landscape.follow(camera,hero,clock)
	for i in 12:
		var r: Dictionary = race.racers[i]
		var actor = actors[r.character]
		var shown: bool = i == 0 or (phase != "title" and r.finish == 0.0 and r.pos.distance_to(hero.pos) < VIEW and (r.mode == "dig") == (hero.mode == "dig"))
		if shown and i != 0:
			# Despejar la línea de visión cuando un rival pasa entre la cámara y el jugador.
			var focus := Map.world(hero.pos,hero.y+0.78)
			var body := Map.world(r.pos,r.y+0.78)
			var nearest := Geometry3D.get_closest_point_to_segment(body,camera.position,focus)
			var gap := nearest.distance_to(body)
			if (body-focus).dot(camera.position-focus) > 0.0:
				shown = gap > 1.7 and body.distance_to(camera.position) > 4.0
		actor.set_opacity(1.0 if shown else 0.0)
		var spot := Map.probe(r.pos)
		shadows[i].visible = shown and r.mode != "dig" and r.y - spot.y < 30.0
		shadows[i].position = Map.world(r.pos, spot.y + 0.115)
		if not shown:
			wakes[i].hide()
			foams[i].hide()
			continue
		actor.position = Map.world(r.pos, r.y + 0.03)
		actor.rotation = Vector3(0, -r.heading - r.steer * 0.26, 0)
		if phase == "title":
			actor.rotation.y = -0.24 + 0.12*sin(clock*0.9)
		actor.pose(clock + i * 0.21, r.speed, r.airborne, r.steer, r.stage, r.boost > 0.0, r.stun > 0.0)
		var route := Sim.route(r)
		var style := travel_style(r, route)
		actor.pose_travel("air" if style == "wire" else style, clock)
		wakes[i].transform = actor.transform
		var wake := "lava" if route == "lava" and not r.airborne else style
		# Sobre el agua, la espuma es una lámina a ras de la superficie.
		foams[i].visible = style == "water" and wake == "water" and settings.values.trails and r.speed > 2.0
		if foams[i].visible:
			foams[i].position = actor.position
			foams[i].rotation.y = -r.heading
			foams[i].mesh.material.set_shader_parameter("flow", clock * 9.0)
		wakes[i].draw_travel("" if foams[i].visible else wake if settings.values.trails and r.speed > 2.0 else "", clock, colors[i])
		if i == 0:
			_sounds(r, style, route, dt)
	effects.sync({"items": []}, clock, dt, phase)
	scenery.refresh(hero, clock, dt)
	surge.evolve(evolution_age, actors[hero.character].position, colors[0])
	# Hojas sueltas a gran velocidad, y más entre las copas o los cerezos.
	var pink := Scenery.Landscape.blossom(hero.pos)
	var leafy := 0.0
	if settings.values.trails and phase == "racing" and hero.mode in ["", "air"] and hero.speed > 8.0:
		leafy = maxf(1.0 if hero.hop > 0 else 0.0, maxf(pink * 0.8, rush_mix * 0.5))
	drifting = move_toward(drifting, leafy, dt * 2.0) if dt > 0.0 else leafy
	surge.drift(drifting, actors[hero.character].position, hero.heading, hero.speed, clock, pink > 0.3 or hero.pos.y > 430.0)


# Animación y estela para cada forma de moverse.
static func travel_style(r: Dictionary, route: String) -> String:
	if r.mode != "":
		return r.mode
	if r.airborne:
		return ""
	return {"water": "water", "lava": "water", "wind": "air"}.get(route, "")


# effects.gd lee un corredor de race.gd: se le da el equivalente a este movimiento.
func _sounds(r: Dictionary, style: String, route: String, dt: float) -> void:
	var twin := {
		"character": {"air": 0, "water": 2, "dig": 4, "wire": 5}.get(style, 0), "stage": r.stage, "speed": r.speed,
		"height": 1.0 if r.airborne else 0.0, "stun": r.stun, "finish": r.finish,
		"lane": 10.0 if style == "water" else 0.0, "travel_left": 1.0 if style in ["air", "dig", "wire"] else 0.0,
		"wire": {"lane": 0.0} if style == "wire" else {},
	}
	effects.ambience({"lava": "volcano", "wind": "cherry", "dig": "cave"}.get(route, "coast"), twin, dt, phase)


func _follow(hero: Dictionary, dt: float) -> void:
	var at := Map.world(hero.pos, hero.y)
	if phase == "title":
		camera.fov = 52.0
		camera.position = at + Vector3(2.48, 1.54, -4.4)
		camera.look_at(at + Vector3(2.48, 0.76, 0))
		return
	follow = lerp_angle(follow, hero.heading, 1.0 - exp(-7.0 * dt)) if dt > 0.0 else hero.heading
	var near: bool = hero.mode == "dig"
	var style := travel_style(hero, Sim.route(hero))
	var pose: Array = SHOTS["" if style not in SHOTS else style]
	var wanted := Vector3(pose[0], pose[1], pose[2])
	shot = shot.lerp(wanted, 1.0 - exp(-3.5 * dt)) if dt > 0.0 else wanted
	# Al evolucionar, la cámara rodea a la criatura y vuelve detrás.
	var orbit: float = sin(PI * clampf(evolution_age / 1.3, 0.0, 1.0)) * settings.values.zoom
	var ahead := Map.direction(follow + 0.75 * orbit)
	var back: float = 5.6 + (settings.values.distance - 1) * 0.8 + shot.x - 1.3 * orbit
	var from: Vector2 = hero.pos - ahead * back
	var y: float = hero.y + 2.2 + shot.y - 0.5 * orbit
	if not near:
		y += (1.0-smoothstep(0.0,12.0,hero.speed))*0.72
		y = maxf(y, Map.probe(from).y + 1.2)
	camera.position = Map.world(from, y)
	camera.look_at(Map.world(hero.pos + ahead * 7.0, hero.y + 0.65 + shot.z + 0.5 * orbit))
	var bank: float = -hero.steer * (0.075 if style in ["air", "water"] else 0.03) * smoothstep(4.0, 20.0, hero.speed) * settings.values.roll
	camera_bank = lerpf(camera_bank, bank, 1.0 - exp(-5.0 * dt)) if dt > 0.0 else bank
	camera.rotate_object_local(Vector3.BACK, camera_bank + 0.03 * shake * sin(clock * 60.0) * settings.values.roll)
	var target: float = 66.0 + minf(hero.speed * 0.25, 8.0) + (6.0 if hero.boost > 0.0 else 0.0) * settings.values.zoom + 5.0 * (settings.values.fov - 1)
	camera.fov = lerpf(camera.fov, target, 1.0 - exp(-8.0 * dt)) if dt > 0.0 else target
