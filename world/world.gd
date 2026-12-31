extends Node3D
# Escena del mundo abierto: entrada, cámara, corredores y sonido. Reglas en sim.gd.
const Species = preload("res://species.gd")
const Map = preload("res://world/map.gd")
const Sim = preload("res://world/sim.gd")
const Scenery = preload("res://world/scenery.gd")
const Surge = preload("res://world/surge.gd")
const Gallery = preload("res://world/gallery.gd")
const Screen = preload("res://world/screen.gd")
const Runner = preload("res://runner.gd")
const Wake = preload("res://travel_wake.gd")
const Effects = preload("res://effects.gd")
const Controls = preload("res://controls.gd")
const Combat = preload("res://world/combat.gd")
const SpeedMix = preload("res://audio/speed_mix.gd")
const Score = preload("res://world/score.gd")
const Trial = preload("res://world/trial.gd")
const Tape = preload("res://replay/tape.gd")
# Modos que son otra escena. Los demás se corren aquí.
const SCENES := {"practice": "res://world/practice.tscn", "lan": "res://net/lobby.tscn", "replay": "res://replay/replay.tscn"}
# Elección que se conserva al cambiar de escena.
static var kept := {"selected": 0, "difficulty": 1, "mode": "race"}
# Escala que suben los orbes recogidos seguidos, en semitonos.
const CHIME := [0, 2, 4, 7, 9, 12]
const CHIME_GAP := 3.0
const FLIP := 0.55
const RUNNER_SCALE := 0.9
# Cámara por medio: distancia, altura y punto de mira.
const SHOTS := {"": [0.0, 0.0, 0.0], "water": [0.5, -0.45, 0.1], "air": [1.5, 0.35, -0.5], "wire": [1.0, 0.2, -0.3], "dig": [0.0, 0.1, 0.55]}
const VIEW := 190.0
# Salida: ángulo inicial desde la espalda y parte de la cuenta que dura la órbita.
const INTRO_TURN := 1.9
const INTRO_SHARE := 0.8
const KICK := 0.5

var race := Sim.new()
var sheet := preload("res://world/sheet.gd").new()
var scenery := Scenery.new()
var surge := Surge.new()
var drifting := 0.0
var ui = Screen.new()
var effects = Effects.new()
var controls = Controls.new()
var controls_menu := preload("res://controls_menu.gd").new()
var settings := preload("res://settings.gd").new()
var sun := DirectionalLight3D.new()
var camera := Camera3D.new()
var _clouds := Node3D.new()
var speed_mix := SpeedMix.new()
var score := Score.new()
var actors := []
var wakes := []
var foams := []
var shadows := []
var colors := []
var selected: int = kept.selected
var difficulty: int = kept.difficulty
var mode: String = kept.mode
var trial := Trial.new()
# Grabación de la carrera en curso. Se guarda al llegar a la meta.
var tape = null
# Archivo de la última carrera. Vacío si no se ha podido guardar.
var saved_path := ""
var ghost_actor: Node3D
var _ghost_kind := -1
var _ghost_skin := StandardMaterial3D.new()
var phase := "title"
var resume_phase := "racing"
var pending := 3.0
var clock := 0.0
var follow := 0.0
var chase_heading := 0.0
var look_offset := Vector2.ZERO
var looking := false
var previous_mouse_mode := Input.MOUSE_MODE_VISIBLE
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
# Peso de la vista de salida, aceleración suavizada y tiempo desde la última racha.
var intro_hold := 1.0
var thrust := 0.0
var last_speed := 0.0
var chain_age := 9.0
var chains := 0
# Tacto: inclinación y muelle de cada corredor, bajada de cámara, parón del golpe y cadenas.
var feel := []
var dip := 0.0
var hold := 0.0
var pass_age := 9.0
var chime := 0
var chime_age := 9.0
var show_pad := false
var show_map := false
var gallery := Gallery.new()
var stick_latched := false
var presses := {}
var held := {}
var pad_buttons := {}
var axes := {}


func _ready() -> void:
	controls.load_saved()
	controls_menu.game = self
	show_pad = not Input.get_connected_joypads().is_empty()
	_light()
	add_child(_clouds)
	add_child(speed_mix)
	add_child(score)
	add_child(scenery)
	scenery.build(race.items)
	scenery.landscape.light(scenery,_clouds)
	for i in 12:
		var actor = Runner.new()
		add_child(actor)
		actor.build(i)
		actor.hide()
		actor.scale = Vector3.ONE * RUNNER_SCALE
		actors.append(actor)
		var wake = Wake.new()
		add_child(wake)
		wakes.append(wake)
		foams.append(Surge.wake())
		add_child(foams[i])
		shadows.append(_shadow())
		shadows[-1].hide()
		foams[i].hide()
	add_child(surge)
	add_child(effects)
	# Solo los sonidos y destellos: los objetos los dibuja scenery.gd.
	effects.build(RUNNER_SCALE)
	score.dress(effects)
	add_child(camera)
	camera.far = 1500.0
	camera.current = true
	var overlay := CanvasLayer.new()
	add_child(overlay)
	ui.game = self
	overlay.add_child(ui)
	settings.setup(self)
	score.plug()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	restart("title")
	add_child(gallery)
	gallery.shoot(ui)


var daylight: Environment
var sky_light: ProceduralSkyMaterial
var last_sun := -1.0


func _sunset(hero: Dictionary) -> void:
	var dusk := 0.0
	if phase != "title" and mode != "practice":
		dusk = smoothstep(0.25, 1.0, 1.0 - race.remaining(hero)/(Sim.Cup.total * Sim.Cup.LAPS))
	if absf(dusk-last_sun) < 0.002:
		return
	last_sun = dusk
	if scenery.landscape.dome.material_override is ShaderMaterial:
		scenery.landscape.dome.material_override.set_shader_parameter("dusk", dusk)
	sun.rotation_degrees = Vector3(-49+24*dusk, -35+76*dusk, 0)
	sun.light_color = Color("fff0d6").lerp(Color("ffb289"), dusk)
	sun.light_energy = 0.76 + 0.12*dusk
	daylight.ambient_light_color = Color("cfddff").lerp(Color("d4c2fc"),dusk)
	daylight.fog_light_color = Color("a8ddff").lerp(Color("ffc6b2"),dusk)
	sky_light.sky_horizon_color = Color("a5e6ff").lerp(Color("ffa483"),dusk)
	sky_light.sky_top_color = Color("1673d6").lerp(Color("554994"),dusk)
	sky_light.ground_horizon_color = sky_light.sky_horizon_color


func _light() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("1673d6")
	sky_mat.sky_horizon_color = Color("a5e6ff")
	sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
	sky_mat.ground_bottom_color = Color("34b3cf")
	var env := Environment.new()
	daylight = env
	sky_light = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky_mat
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("cfddff")
	env.ambient_light_energy = 0.48
	env.ambient_light_sky_contribution = 0.0
	env.fog_enabled = true
	env.fog_light_color = Color("a8ddff")
	env.fog_density = 0.00105
	env.fog_sun_scatter = 0.38
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.05
	env.adjustment_saturation = 1.025
	env.fog_sky_affect = 0.0
	var node := WorldEnvironment.new()
	node.environment = env
	add_child(node)
	sun.rotation_degrees = Vector3(-49, -35, 0)
	sun.light_color = Color("fff0d6")
	sun.light_energy = 0.76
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
		# Conserva solo el acelerador preparado durante la selección.
		var launch := phase == "title" and state == "count"
		var buttons := pad_buttons.keys() if launch else []
		var keys := held.keys() if launch else []
		var analog := axes.duplicate() if launch else {}
		_clear_controls()
		for button in buttons:
			if button in controls.maps.mando.run:
				pad_buttons[button] = true
		for key in keys:
			if key in controls.maps.teclado.run:
				held[key] = true
		for axis in analog:
			if controls.axis_code(axis, analog[axis]) in controls.maps.mando.run:
				axes[axis] = analog[axis]
	for actor in actors:
		actor.hide()
	race = _new_race(state)
	_place_ghost()
	colors = race.racers.map(func(r): return Screen.COLORS[r.character])
	phase = state
	pending = 3.0
	message_left = 0.0
	follow = 0.0
	chase_heading = 0.0
	look_offset = Vector2.ZERO
	rush_mix = 0.0
	sheet.start(race)
	impulse_age = 1.0
	evolution_age = 9.0
	camera_bank = 0.0
	shake = 0.0
	intro_hold = 1.0
	thrust = 0.0
	last_speed = 0.0
	chain_age = 9.0
	chains = 0
	dip = 0.0
	hold = 0.0
	pass_age = 9.0
	chime_age = 9.0
	feel = range(race.racers.size()).map(func(_i): return {"pitch": 0.0, "squash": 0.0, "pull": 0.0, "flip": 0.0, "yaw": 0.0})
	speed_mix.stop()
	effects.stop_audio()
	speed_mix.stop()
	effects.clear_fx()
	if state == "count":
		effects.sound("tick")
	update_view(0.0)


func _new_race(state: String):
	trial.stop()
	tape = null
	saved_path = ""
	if state != "count":
		return Sim.new(selected, difficulty, 1)
	if mode == "trial":
		return trial.start(selected)
	var made := Sim.new(selected, difficulty, randi())
	if mode == "race":
		tape = Tape.begin(made)
	return made


# Empezar desde el título: la carrera, la contrarreloj o la escena del modo elegido.
func begin() -> void:
	if SCENES.has(mode):
		open_scene(SCENES[mode])
	else:
		restart("count")


func open_scene(path: String) -> void:
	kept = {"selected": selected, "difficulty": difficulty, "mode": mode}
	get_tree().change_scene_to_file(path)


func set_mode(step: int) -> void:
	var keys: Array = Screen.Menu.MODES.keys()
	mode = keys[posmod(keys.find(mode) + step, keys.size())]
	effects.sound("tick")


func watch_replay() -> void:
	if saved_path:
		Tape.asked = saved_path
		mode = "race"
		open_scene(SCENES.replay)


# Copia translúcida del corredor para el fantasma. Se construye solo al cambiar de especie.
func _place_ghost() -> void:
	if trial.ghost == null:
		if ghost_actor:
			ghost_actor.hide()
		return
	if _ghost_kind != selected:
		if ghost_actor:
			ghost_actor.queue_free()
		_ghost_kind = selected
		_ghost_skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ghost_skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ghost_actor = Runner.new()
		add_child(ghost_actor)
		ghost_actor.build(selected)
		ghost_actor.scale = Vector3.ONE * RUNNER_SCALE
		for part in ghost_actor.find_children("*", "MeshInstance3D", true, false):
			part.material_override = _ghost_skin
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _show_ghost(hero: Dictionary) -> void:
	if ghost_actor == null or trial.ghost == null:
		return
	var r: Dictionary = trial.ghost.racers[0]
	var gap := Map.world(r.pos, r.y).distance_to(Map.world(hero.pos, hero.y))
	# Encima del jugador molesta: se apaga al acercarse.
	var strength := 0.42 * smoothstep(1.2, 5.0, gap)
	ghost_actor.visible = phase != "title" and r.finish == 0.0 and strength > 0.01 and gap < VIEW and (r.mode == "dig") == (hero.mode == "dig")
	if not ghost_actor.visible:
		return
	_ghost_skin.albedo_color = Color(Screen.AQUA, strength)
	ghost_actor.position = Map.world(r.pos, r.y + 0.03)
	ghost_actor.rotation.y = -r.heading - r.steer * 0.26
	ghost_actor.pose(clock, r.speed, r.airborne, r.steer, r.stage, r.boost > 0.0, r.stun > 0.0)
	var style := travel_style(r, Sim.route(r))
	ghost_actor.pose_travel("air" if style == "wire" else style, clock)
	ghost_actor.action(r, clock)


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


func _release_look() -> void:
	if looking:
		looking = false
		Input.mouse_mode = previous_mouse_mode


func _exit_tree() -> void:
	_release_look()


func _clear_controls() -> void:
	_release_look()
	presses.clear()
	held.clear()
	pad_buttons.clear()
	axes.clear()
	stick_latched = false


func _pause() -> void:
	resume_phase = phase
	phase = "paused"
	_clear_controls()
	speed_mix.stop()
	effects.stop_audio()
	speed_mix.stop()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		focused = false
		if phase in ["count", "racing"]:
			_pause()
		_clear_controls()
		controls_menu.cancel()
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN]:
		focused = true
	else:
		return
	if is_node_ready() and DisplayServer.get_name() != "headless":
		settings.limit(settings.values)


func _queue_action(action: String) -> void:
	if phase == "racing" and action in Controls.PRESSES:
		presses[action] = true


func _input(ev: InputEvent) -> void:
	if not focused:
		return
	if settings.visible:
		if not ev is InputEventKey:
			settings.handle(ev)
		return
	if controls_menu.visible:
		if not ev is InputEventKey:
			if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
				show_pad = true
			controls_menu.handle(ev, axes)
			if ev is InputEventJoypadMotion:
				axes[ev.axis] = ev.axis_value
				stick_latched = true
		return
	if phase in ["count", "racing"] and mode != "practice":
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_RIGHT:
			if ev.pressed and not looking:
				looking = true
				previous_mouse_mode = Input.mouse_mode
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			elif not ev.pressed:
				_release_look()
			return
		if looking and ev is InputEventMouseMotion:
			look_offset.x = wrapf(look_offset.x + ev.screen_relative.x * 0.0045, -PI, PI)
			look_offset.y = clampf(look_offset.y + ev.screen_relative.y * 0.003, -0.26, 0.81)
			return
	if ev is InputEventJoypadButton:
		_pad(ev)
	elif ev is InputEventJoypadMotion:
		_stick(ev)
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and phase == "title":
		show_pad = false
		Screen.Menu.click(self, ev.position)
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and phase == "paused" and settings.PAUSE.has_point(ev.position):
		settings.open()
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and phase == "results":
		show_pad = false
		if Rect2(844, 604, 360, 62).has_point(ev.position):
			restart("count")
		elif Rect2(76, 604, 360, 62).has_point(ev.position):
			restart("title")
		elif Screen.REPLAY.has_point(ev.position):
			watch_replay()


func _pad(ev: InputEventJoypadButton) -> void:
	if not ev.pressed:
		pad_buttons.erase(ev.button_index)
		return
	if pad_buttons.has(ev.button_index):
		return
	show_pad = true
	pad_buttons[ev.button_index] = true
	match [phase, ev.button_index]:
		["title", JOY_BUTTON_A]: begin()
		["title", JOY_BUTTON_X]: set_mode(1)
		["results", JOY_BUTTON_Y]: watch_replay()
		["results", JOY_BUTTON_A], ["paused", JOY_BUTTON_BACK], ["racing", JOY_BUTTON_BACK]:
			restart("count")
		["title", JOY_BUTTON_B]:
			if show_map or JOY_BUTTON_B not in controls.maps.mando.run:
				back_from_title()
		["title", JOY_BUTTON_Y]: show_map = not show_map
		["title", JOY_BUTTON_DPAD_LEFT]: choose(Vector2i.LEFT)
		["title", JOY_BUTTON_DPAD_RIGHT]: choose(Vector2i.RIGHT)
		["title", JOY_BUTTON_DPAD_UP]: choose(Vector2i.UP)
		["title", JOY_BUTTON_DPAD_DOWN]: choose(Vector2i.DOWN)
		["title", JOY_BUTTON_BACK]: controls_menu.open(true)
		["title", JOY_BUTTON_LEFT_SHOULDER]: set_level(difficulty - 1)
		["title", JOY_BUTTON_RIGHT_SHOULDER]: set_level(difficulty + 1)
		["results", JOY_BUTTON_B], ["paused", JOY_BUTTON_B]: restart("title")
		["racing", JOY_BUTTON_START], ["count", JOY_BUTTON_START]: _pause()
		["paused", JOY_BUTTON_START]: phase = resume_phase
		["paused", JOY_BUTTON_LEFT_STICK], ["title", JOY_BUTTON_LEFT_STICK]: settings.open()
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
	if controls_menu.visible:
		show_pad = false
		controls_menu.handle(ev, axes)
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
		speed_mix.muted = effects.muted
	elif key in [KEY_ENTER, KEY_KP_ENTER] and phase == "title":
		begin()
	elif key in [KEY_ENTER, KEY_KP_ENTER] and phase == "results":
		restart("count")
	elif key == KEY_V and phase == "results":
		watch_replay()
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
			KEY_O: controls_menu.open(false)
			KEY_F2: settings.open()
			KEY_T: set_mode(1)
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
		# Freno con giro y acelerador: derrape. Freno solo: frenar.
		var hero: Dictionary = race.racers[0]
		if order.throttle > 0.2 and hero.mode == "" and (hero.drift != 0.0 or absf(order.steer) > 0.3 and hero.speed > Sim.DRIFT_SPEED):
			order.dive = true
		else:
			order.throttle = 0.0
	return order


func _physics_process(dt: float) -> void:
	if settings.visible:
		settings.tick()
		return
	ui.queue_redraw()
	var hero: Dictionary = race.racers[0]
	var racing := phase == "racing"
	score.update(phase, Score.tension(hero, race.rank_of(0), race.remaining(hero)) if racing else 0.0, racing and hero.mode == "dig",
		clampf(hero.speed / 30.0, 0.1, 1.0) if racing and hero.drift != 0.0 else 0.0, effects.muted, dt)
	if phase == "paused":
		return
	# Parón de tres fotogramas al recibir o dar un golpe.
	if hold > 0.0 and racing:
		hold -= dt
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
	elif phase == "results" and race.elapsed < hero.finish + 240.0:
		race.step()
	update_view(dt)


func advance(orders: Dictionary) -> void:
	var hero: Dictionary = race.racers[0]
	var energy: float = hero.energy
	var pushed: float = hero.boost
	if orders.has(0) and orders[0].get("attack", false) and mode != "trial" and hero.attack_cd == 0.0 and Combat.target(race.racers, 0) < 0:
		notify("Sin rival a tiro")
	if mode == "trial":
		orders = {0: trial.take(orders.get(0, {}))}
	race.step(orders)
	if tape:
		tape.add(race, orders)
	if mode == "trial":
		trial.follow(race)
	var passes: int = sheet.passes
	var split: Dictionary = sheet.follow(race)
	if sheet.passes > passes and hero.finish == 0.0:
		pass_age = 0.0
		effects.sound("pass")
	if split and hero.finish == 0.0:
		effects.sound("sector")
		notify("Sector %d    %.2f s    %s" % [sheet.sectors.size(), split.time, Map.ROUTES[split.route].name])
	if energy < 100.0 and hero.energy >= 100.0:
		notify("¡Listo!   %s   Evolucionar" % controls.label("evolve", show_pad))
	if hero.boost > pushed + 0.2:
		impulse_age = 0.0
		feel[0].pull = maxf(feel[0].pull, 2.4)
	for event in race.events:
		var mine: bool = event.source == 0
		_react(event)
		if mine or event.target == 0 or (event.kind in ["dash", "evolve", "attack", "strike", "block", "dodge"] \
				and actors[race.racers[event.source].character].visible and actors[race.racers[event.target].character].visible):
			var shown: Dictionary = event.duplicate()
			shown.kind = {"strike": "hit", "arch": "pickup", "chain": "evolve"}.get(event.kind, event.kind)
			if event.kind != "attack":
				effects.event(shown, race.racers.map(func(r): return actors[r.character]), colors)
		if event.kind in ["attack", "strike", "block", "dodge"]:
			_fight(event)
			continue
		if event.kind == "short" and event.target == 0:
			notify("¡Cortocircuito! Caída del cable")
			shake = 1.0
		if not mine:
			continue
		match event.kind:
			"gate", "route", "pad":
				effects.sound("tick")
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
			"pickup", "arch":
				chime = mini(chime + 1, CHIME.size() - 1) if chime_age < CHIME_GAP else 0
				chime_age = 0.0
				effects.sfx.pickup.pitch_scale = pow(2.0, CHIME[chime] / 12.0)
				effects.sound("pickup")
			"chain":
				chain_age = 0.0
				chains += 1
				effects.sound("go")
			"turbo":
				effects.sound("turbo" + event.note)
				if event.note == "2":
					notify("¡Miniturbo!")
			"stick":
				notify("¡Pirueta!")
				effects.sound("stick")
			"canopy":
				notify("Copas  " + event.note)
				var ends: bool = event.note.get_slice(" / ", 0) == event.note.get_slice(" / ", 1)
				effects.sound("dash" if ends else "jump")
				if ends:
					impulse_age = 0.0
			"finish":
				phase = "results"
				effects.sound("finish")
				if tape:
					saved_path = tape.save(Tape.folder)
			_: effects.sound(event.kind)
	# Al final, para que el aviso de la tercera acción no tape el premio.
	if chain_age == 0.0 and hero.finish == 0.0:
		notify("¡Racha de 3!   Impulso extra")


# Respuesta del cuerpo a saltos y caídas. Vale para los doce.
func _react(event: Dictionary) -> void:
	var r: Dictionary = race.racers[event.source]
	var body: Dictionary = feel[event.source]
	match event.kind:
		"jump", "spring", "canopy": body.pull = 2.8
		"attack": body.pull = 2.2
		"strike": feel[event.target].pull = -4.8
		"block": feel[event.target].pull = -2.6
		"trick": body.flip = FLIP
		"land":
			var power := clampf(r.impact / 18.0, 0.4, 1.4)
			body.pull = -5.5 * power
			if event.source == 0:
				dip = 0.32 * power
				var wet: bool = Map.zone(r.pos, r.y) == Map.WATER
				surge.thud(Map.world(r.pos, r.y + 0.05), Color("dffbff") if wet else Color("e2d3b0"), power)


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
			hold = 0.05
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
	chain_age += dt
	shake = maxf(0.0, shake - dt * 3.0)
	pass_age += dt
	chime_age += dt
	dip = lerpf(dip, 0.0, 1.0 - exp(-7.0 * dt))
	var rush: float = clampf(hero.boost * 2.0, 0.0, 1.0) if phase == "racing" else 0.0
	rush_mix = lerpf(rush_mix, rush, 1.0 - exp(-8.0 * dt)) if dt > 0.0 else rush
	_sunset(hero)
	_follow(hero, dt)
	scenery.landscape.follow(camera,hero,clock)
	for i in race.racers.size():
		var r: Dictionary = race.racers[i]
		var actor = actors[r.character]
		var shown: bool = i == 0 or (phase != "title" and r.finish == 0.0 and r.pos.distance_to(hero.pos) < VIEW and (r.mode == "dig") == (hero.mode == "dig"))
		if phase == "count" and i >= 3:
			shown = false
		if shown and i != 0:
			# Despejar la línea de visión cuando un rival pasa entre la cámara y el jugador.
			var focus := Map.world(hero.pos,hero.y+0.78)
			var body := Map.world(r.pos,r.y+0.78)
			var nearest := Geometry3D.get_closest_point_to_segment(body,camera.position,focus)
			var gap := nearest.distance_to(body)
			if (body-focus).dot(camera.position-focus) > 0.0:
				shown = gap > 1.7 and body.distance_to(camera.position) > 4.0 and (body-focus).dot((camera.position-focus).normalized()) < 4.0
		actor.visible = shown
		var spot := Map.probe(r.pos, false, r.y)
		shadows[i].visible = shown and r.mode != "dig" and r.y - spot.y < 30.0
		shadows[i].position = Map.world(r.pos, spot.y + 0.115)
		if not shown:
			wakes[i].hide()
			foams[i].hide()
			continue
		actor.position = Map.world(r.pos, r.y + 0.03)
		var body: Dictionary = feel[i]
		_flex(body, r, dt)
		actor.scale = Vector3.ONE * RUNNER_SCALE
		actor.rotation = Vector3(body.pitch, -r.heading - r.steer * 0.26 - body.yaw, 0)
		if phase == "title":
			actor.rotation.y = -0.24 + 0.12*sin(clock*0.9)
		actor.pose(clock + i * 0.21, r.speed, r.airborne, r.steer, r.stage, r.boost > 0.0, r.stun > 0.0)
		var route := Sim.route(r)
		var style := travel_style(r, route)
		actor.pose_travel("air" if style == "wire" else style, clock)
		actor.action(r, clock)
		if actor._shot.visible:
			var target := race.racers.find_custom(func(other): return other.incoming.get("source", -1) == i)
			if target >= 0:
				var victim: Dictionary = race.racers[target]
				var attack: Dictionary = victim.incoming
				var goal := Map.world(victim.pos, victim.y + 1.2) if attack.has("cable") else Map.world(attack.at, attack.y + 1.2)
				var fraction := clampf(1.0 - attack.remaining / (Combat.DELAY * 0.72), 0.0, 1.0)
				actor._shot.global_position = actor._shot.global_position.lerp(goal, fraction)
				actor._shot.global_position.y += 0.73 * sin(PI * fraction)
			else:
				actor._shot.hide()
		wakes[i].transform = actor.transform
		var wake := "lava" if route == "lava" and not r.airborne else style
		# Sobre el agua, la espuma es una lámina a ras de la superficie.
		foams[i].visible = style == "water" and wake == "water" and settings.values.trails and r.speed > 2.0
		if foams[i].visible:
			foams[i].position = actor.position
			foams[i].rotation.y = -r.heading
			foams[i].mesh.material.set_shader_parameter("flow", clock * 9.0)
		wakes[i].draw_travel("" if foams[i].visible else wake if settings.values.trails and r.speed > 2.0 else "", clock, colors[i])
		if phase != "title":
			_stretch(actor, body)
		if i == 0:
			_sounds(r, style, route, dt)
	_show_ghost(hero)
	effects.sync(dt)
	scenery.practice = mode == "practice" or phase == "title"
	scenery.refresh(hero, clock, dt)
	surge.evolve(evolution_age, actors[hero.character].position, colors[0])
	surge.skid(int(hero.slide >= Sim.DRIFT_LEVELS[0]) + int(hero.slide >= Sim.DRIFT_LEVELS[1]), hero.drift if phase == "racing" else 0.0, Map.world(hero.pos, hero.y), hero.heading, clock)
	surge.settle(dt)
	# Hojas sueltas a gran velocidad, y más entre las copas o los cerezos.
	var pink := Scenery.Landscape.blossom(hero.pos)
	var leafy := 0.0
	if settings.values.trails and phase == "racing" and hero.mode in ["", "air"] and hero.speed > 8.0:
		leafy = maxf(1.0 if hero.hop > 0 else 0.0, maxf(pink * 0.8, rush_mix * 0.5))
	drifting = move_toward(drifting, leafy, dt * 2.0) if dt > 0.0 else leafy
	surge.drift(drifting, actors[hero.character].position, hero.heading, hero.speed, clock, pink > 0.3 or hero.pos.y > 430.0)


# Inclina el cuerpo con la cuesta, lo cruza al derrapar y mueve el muelle de las caídas.
func _flex(body: Dictionary, r: Dictionary, dt: float) -> void:
	var slope := 0.0
	if r.mode == "" and not r.airborne and phase != "title":
		var ahead := Map.direction(r.heading) * 1.3
		slope = atan2(Map.probe(r.pos + ahead, false, r.y).y - Map.probe(r.pos - ahead, false, r.y).y, 2.6)
	elif r.airborne:
		slope = clampf(r.vertical * 0.016, -0.32, 0.26)
	var blend := 1.0 - exp(-11.0 * dt) if dt > 0.0 else 1.0
	body.pitch = lerpf(body.pitch, clampf(slope, -0.45, 0.45), blend)
	body.yaw = lerpf(body.yaw, r.drift * 0.5, blend)
	body.flip = maxf(0.0, body.flip - dt)
	# Pasos cortos para que el muelle no dependa de los fotogramas.
	var steps := ceili(dt * 120.0)
	for k in steps:
		body.pull += (-430.0 * body.squash - 24.0 * body.pull) * dt / steps
		body.squash = clampf(body.squash + body.pull * dt / steps, -0.24, 0.2)


# Aplasta o estira sin cambiar el volumen y da la vuelta completa alrededor del pecho.
func _stretch(actor: Node3D, body: Dictionary) -> void:
	if body.flip > 0.0:
		var turn := smoothstep(0.0, 1.0, 1.0 - body.flip / FLIP) * TAU
		var chest := Vector3.UP * 0.8
		var upright := actor.basis.orthonormalized()
		actor.rotate_object_local(Vector3.RIGHT, -turn)
		actor.position += upright * chest - actor.basis.orthonormalized() * chest
	var thin: float = 1.0 - 0.5 * body.squash
	actor.scale = Vector3(thin, 1.0 + body.squash, thin) * RUNNER_SCALE


# Animación y estela para cada forma de moverse.
static func travel_style(r: Dictionary, route: String) -> String:
	if r.mode != "":
		return r.mode
	if r.airborne:
		return ""
	return {"water": "water", "lava": "water", "wind": "air"}.get(route, "")


func _sounds(r: Dictionary, style: String, route: String, dt: float) -> void:
	var twin := {
		"stage": r.stage, "speed": r.speed, "height": 1.0 if r.airborne else 0.0, "stun": r.stun, "boost": r.boost,
		"mode": style, "wet": route == "water" and not r.airborne, "pos": r.pos,
	}
	var zone: String = {"lava": "volcano", "wind": "cherry", "dig": "cave"}.get(route, "coast")
	if speed_mix.muted != effects.muted:
		speed_mix.muted = effects.muted
	effects.ambience(zone, twin, dt, phase)
	speed_mix.update([twin] + race.racers.slice(1), zone, dt, phase)


# Peso de la vista lateral: 1 al empezar la cuenta y 0 antes de poder correr.
# Sin zoom de impulso o al mirar con el ratón, la cámara queda detrás.
func intro_weight() -> float:
	if phase != "count":
		return 0.0
	return (1.0 - smoothstep(0.0, INTRO_SHARE, 1.0 - pending / 3.0)) * intro_hold * settings.values.zoom


# Tirón breve al recibir un impulso: sube rápido y se disipa.
func kick() -> float:
	var u := clampf(impulse_age / KICK, 0.0, 1.0)
	return sin(PI * sqrt(u)) * (1.0 - u) * settings.values.zoom


func _follow(hero: Dictionary, dt: float) -> void:
	var at := Map.world(hero.pos, hero.y)
	if phase == "title":
		camera.fov = 52.0
		camera.position = at + Vector3(2.48, 1.54, -4.4)
		camera.look_at(at + Vector3(2.48, 0.76, 0))
		return
	if phase not in ["count", "racing"]:
		_release_look()
	if looking:
		intro_hold = move_toward(intro_hold, 0.0, dt * 4.0)
	else:
		look_offset *= exp(-7.0 * dt)
	chase_heading = lerp_angle(chase_heading, hero.heading + hero.steer * 0.095, 1.0 - exp(-9.0 * dt)) if dt > 0.0 else hero.heading
	follow = chase_heading + look_offset.x
	var near: bool = hero.mode == "dig"
	var style := travel_style(hero, Sim.route(hero))
	var pose: Array = SHOTS["" if style not in SHOTS else style]
	var wanted := Vector3(pose[0], pose[1], pose[2])
	shot = shot.lerp(wanted, 1.0 - exp(-3.5 * dt)) if dt > 0.0 else wanted
	# El corredor se adelanta a la cámara al acelerar y la cámara lo alcanza después.
	if dt > 0.0:
		thrust = lerpf(thrust, clampf((hero.speed - last_speed) / dt / 18.0, -0.5, 1.0), 1.0 - exp(-6.0 * dt))
	last_speed = hero.speed
	var push: float = thrust * 0.45 * settings.values.zoom + kick() * 0.95
	var side := intro_weight()
	# Al evolucionar, la cámara rodea a la criatura y vuelve detrás.
	var orbit: float = sin(PI * clampf(evolution_age / 1.3, 0.0, 1.0)) * settings.values.zoom
	var ahead := Map.direction(follow + 0.75 * orbit - 0.12 * feel[0].yaw + INTRO_TURN * side)
	var back: float = 5.15 + 0.48 * rush_mix + (settings.values.distance - 1) * 0.8 + shot.x - 1.3 * orbit + push - 0.7 * side
	var from: Vector2 = hero.pos - ahead * back * cos(look_offset.y)
	var y: float = hero.y + 2.2 + back * sin(look_offset.y) + shot.y - 0.5 * orbit - 1.25 * side - dip * settings.values.zoom
	if not near:
		y += (1.0-smoothstep(0.0,12.0,hero.speed))*0.72
		y = maxf(y, Map.probe(from, false, hero.y).y + 1.2)
	camera.position = Map.world(from, y)
	camera.look_at(Map.world(hero.pos + ahead * (7.0 - 6.0 * smoothstep(0.0, 0.65, absf(look_offset.y))) + Map.direction(hero.heading+PI*0.5) * hero.steer * 0.44, hero.y + 0.65 + shot.z + 0.5 * orbit))
	var bank: float = -hero.steer * (0.075 if style in ["air", "water"] else 0.03) * smoothstep(4.0, 20.0, hero.speed) * settings.values.roll
	camera_bank = lerpf(camera_bank, bank, 1.0 - exp(-5.0 * dt)) if dt > 0.0 else bank
	camera.rotate_object_local(Vector3.BACK, camera_bank + 0.03 * shake * sin(clock * 60.0) * settings.values.roll)
	# Base estrecha: el corredor y el fondo se ven grandes y el impulso abre de verdad.
	var target: float = 58.0 + minf(hero.speed * 0.25, 6.0) + (15.0 if hero.boost > 0.0 else 0.0) * settings.values.zoom + 5.0 * (settings.values.fov - 1) + 5.0 * kick() - 8.0 * side
	camera.fov = lerpf(camera.fov, target, 1.0 - exp(-8.0 * dt)) if dt > 0.0 else target
