extends Node3D

const RUNNER_SCALE: = 0.7
const Race = preload("res://race.gd")
const Track = preload("res://track.gd")
const Runner = preload("res://runner.gd")
const Hud = preload("res://hud.gd")
const SpeedMix = preload("res://audio/speed_mix.gd")
const Effects = preload("res://effects.gd")
const Trial = preload("res://trial.gd")
const Tutorial = preload("res://tutorial.gd")
const Controls = preload("res://controls.gd")
const ControlsMenu = preload("res://controls_menu.gd")
const GHOST_OPACITY := 0.62
var race = Race.new()
var track = Track.new()
var sun := DirectionalLight3D.new()
var settings := preload("res://settings.gd").new()
var camera: = Camera3D.new()
var ui = Hud.new()
var effects = Effects.new()
var speed_mix := SpeedMix.new()
var selected := 0
var preview_stage := 0
var difficulty := Race.Ai.NORMAL
var roster := []
var wakes := []
var twins := []
var mixed := false
var time_trial := false
# Conducción libre: el rumbo decide el avance. Contrarreloj, tutorial y retos usan la normal.
var free_run := false
var trial = Trial.new()
var tutorial = Tutorial.new()
var ghost_actor: Node3D
const Wake = preload("res://travel_wake.gd")
var colors := []
var actors: = []
var shadows: = []
var phase: = "title"
var launch_hold := 0.0
var rush_mix := 0.0
var impulse_age := 1.0
var last_boost := 0.0
var follow_heading := 0.0
var camera_bank := 0.0
var surf_mix := 0.0
var evolution_age := 1.0
var splash_age := 1.0
var above_bay := false
var pending: = 0.0
var clock: = 0.0
var message: = ""
var message_left: = 0.0
var presses: = {}
var controls = Controls.new()
var controls_menu = ControlsMenu.new()
var resume_phase := "racing"
var focused := true
var held := {}
var pad_buttons := {}
var axes := {}
var stick_latched := false
var show_pad := false

func _ready():
	controls.load_saved()
	controls_menu.game = self
	show_pad = not Input.get_connected_joypads().is_empty()
	Input.joy_connection_changed.connect(_pad_connection)
	setup_world()
	add_child(track)
	track.build()
	for i in race.racers.size():
		var actor = Runner.new()
		add_child(actor)
		actor.build(i)
		actor.scale = Vector3.ONE * RUNNER_SCALE
		roster.append(actor)
		actors.append(actor)
		var wake = Wake.new()
		add_child(wake)
		wakes.append(wake)
		colors.append(Hud.COLORS[i])
		var shadow: = MeshInstance3D.new()
		var disc: = CylinderMesh.new()
		disc.height = 0.008
		disc.top_radius = 0.56 * RUNNER_SCALE
		disc.bottom_radius = 0.56 * RUNNER_SCALE
		var m: = StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color("1b103355")
		shadow.mesh = disc
		shadow.material_override = m
		add_child(shadow)
		shadows.append(shadow)
	add_child(speed_mix)
	add_child(effects)
	effects.build(track, race, RUNNER_SCALE)
	add_child(camera)
	camera.far = 750
	camera.current = true
	roster[0].warm_up_fade(camera)
	var overlay: = CanvasLayer.new()
	add_child(overlay)
	ui.game = self
	overlay.add_child(ui)
	settings.setup(self)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	update_view(0.0)

func setup_world():
	var world: = WorldEnvironment.new()
	var env: = Environment.new()
	var sky: = Sky.new()
	var mat: = ProceduralSkyMaterial.new()
	mat.sky_top_color = Color("0d6ed8")
	mat.sky_horizon_color = Color("94e6ff")
	mat.sky_curve = 0.32
	mat.ground_horizon_color = mat.sky_horizon_color
	mat.ground_bottom_color = Color("34b3cf")
	sky.sky_material = mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("cfddff")
	env.ambient_light_energy = 0.57
	env.ambient_light_sky_contribution = 0
	env.fog_enabled = true
	env.fog_light_color = Color("a1d6f1")
	env.fog_density = 0.00225
	env.fog_sky_affect = 0.0
	world.environment = env
	add_child(world)
	sun.rotation_degrees = Vector3(-49, -35, 0)
	sun.light_color = Color("fff0d6")
	sun.light_energy = 0.63
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 74
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(sun)

func restart(state):
	if state == "title":
		tutorial.close()
	elif tutorial.active:
		# La práctica empieza sin cuenta atrás y espera a que se acelere.
		state = "racing"
	tutorial.finished = false
	# Entradas directas de pruebas y perfiles conservan la semilla de referencia.
	race = Race.new(selected, difficulty, randi() if state == "count" else 0, free_run)
	for twin in twins:
		twin.hide()
		twin.queue_free()
	twins.clear()
	ghost_actor = null
	var solo: bool = time_trial and state != "title" and not tutorial.active
	if tutorial.active:
		trial.stop()
		race = tutorial.start(selected)
	elif solo:
		race = trial.start(selected)
	else:
		trial.stop()
	_seat_actors(mixed and not solo and not tutorial.active and state != "title")
	if trial.ghost:
		ghost_actor = _add_twin(selected)
		ghost_actor.make_ghost(Hud.AQUA)
	if phase == "title" and state == "count":
		# Se puede preparar la salida con el acelerador mientras se elige piloto.
		for key in held.keys():
			if key not in controls.maps.teclado.run:
				held.erase(key)
		for button in pad_buttons.keys():
			if button not in controls.maps.mando.run:
				pad_buttons.erase(button)
		for axis in axes.keys():
			if Controls.axis_code(axis, axes[axis]) not in controls.maps.mando.run:
				axes.erase(axis)
		presses.clear()
	elif phase != "title" or state != "title":
		_clear_controls()
	phase = state
	if phase != "title":
		preview_stage = 0
	_stop_audio()
	effects.clear_fx()
	pending = 3.0
	launch_hold = 0.0
	message_left = 0.0
	evolution_age = 1.0
	if phase == "count":
		effects.sound("tick")
	update_view(0.0)

# Asigna un modelo a cada corredor de la carrera actual.
func _seat_actors(pairs: bool):
	for original in roster:
		original.hide()
	for i in actors.size():
		if pairs and i >= 6:
			race.racers[i].character = race.racers[i-6].character
		var id = race.racers[i].character
		actors[i] = _add_twin(id) if pairs and i >= 6 else roster[id]
		colors[i] = Hud.COLORS[id]

func start_tutorial():
	tutorial.open()
	restart("racing")

# Cambia de lección sin soltar las teclas que se mantienen pulsadas.
func _load_lesson():
	race = tutorial.start(selected)
	_seat_actors(false)
	presses.clear()
	message_left = 0.0
	effects.clear_fx()

func _add_twin(id: int) -> Node3D:
	var twin = Runner.new()
	add_child(twin)
	twin.build(id)
	twin.scale = Vector3.ONE * RUNNER_SCALE
	twins.append(twin)
	return twin

func toggle_free():
	free_run = not free_run
	effects.sound("tick")
	ui.queue_redraw()

func toggle_trial():
	time_trial = not time_trial
	effects.sound("tick")
	ui.queue_redraw()

func select_difficulty(level: int):
	difficulty = wrapi(level, Race.Ai.EASY, Race.Ai.HARD + 1)
	effects.sound("tick")
	ui.queue_redraw()

func select_runner(direction):
	selected = wrapi(selected + direction, 0, roster.size())
	restart("title")
	effects.sound("tick")

func preview_form(stage: int):
	# Solo cambia la pose del menú. Cada carrera empieza con la cría.
	preview_stage = wrapi(stage, 0, Hud.FORMS.size())
	update_view(0.0)
	effects.sound("tick")

func _clear_controls():
	presses.clear()
	held.clear()
	pad_buttons.clear()
	axes.clear()
	stick_latched = false

func _pad_connection(_device, connected):
	if not connected:
		_clear_controls()
	show_pad = not Input.get_connected_joypads().is_empty()
	ui.queue_redraw()

func _stop_audio() -> void:
	effects.stop_audio()
	speed_mix.stop()

func _toggle_mute() -> void:
	effects.set_muted(not effects.muted)
	speed_mix.muted = effects.muted

func _pause():
	resume_phase = phase
	phase = "paused"
	_clear_controls()
	_stop_audio()
	ui.queue_redraw()

func _notification(what):
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		focused = false
		controls_menu.cancel()
		if phase in ["count", "racing"]:
			_pause()
		else:
			_clear_controls()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		focused = true
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_FOCUS_OUT] and is_node_ready() and DisplayServer.get_name() != "headless":
		settings.limit(settings.values)

func _queue_action(action):
	if action in Controls.PRESSES and phase == "racing" and race.racers[0].stun <= 0.0:
		presses[action] = true

func _pad_button(ev):
	var button = ev.button_index
	if not ev.pressed:
		pad_buttons.erase(button)
		return
	if phase == "paused" and button not in [JOY_BUTTON_START, JOY_BUTTON_BACK, JOY_BUTTON_B]:
		return
	if pad_buttons.has(button):
		return
	show_pad = true
	pad_buttons[button] = true
	if button == JOY_BUTTON_START and phase in ["racing", "count"]:
		_pause()
		pad_buttons[button] = true
	elif button == JOY_BUTTON_START and phase == "paused":
		phase = resume_phase
	elif button == JOY_BUTTON_B and phase in ["paused", "results"]:
		restart("title")
	elif button == JOY_BUTTON_BACK and phase in ["paused", "racing", "results"]:
		restart("count")
	elif button == JOY_BUTTON_A and phase in ["title", "results"]:
		restart("count")
	elif phase == "title" and button in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
		select_runner(-1 if button == JOY_BUTTON_DPAD_LEFT else 1)
	elif phase == "title" and button in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		select_difficulty(difficulty + (-1 if button == JOY_BUTTON_LEFT_SHOULDER else 1))
	elif phase == "title" and button == JOY_BUTTON_X:
		toggle_trial()
	elif phase == "title" and button == JOY_BUTTON_B and has_method("_open_mode") and not time_trial:
		toggle_free()
	elif phase == "title" and button == JOY_BUTTON_Y:
		preview_form(preview_stage + 1)
	elif button == JOY_BUTTON_START and phase == "title":
		start_tutorial()
	elif button == JOY_BUTTON_BACK and phase == "title":
		controls_menu.open(true)
	else:
		_queue_action(controls.action_of("mando", button))
	ui.queue_redraw()

# El menú de controles recibe la entrada en exclusiva mientras está abierto.
func _menu_input(ev):
	if ev is InputEventKey or ev is InputEventMouseButton:
		show_pad = false
	elif ev is InputEventJoypadButton or (ev is InputEventJoypadMotion and absf(ev.axis_value) > 0.3):
		show_pad = true
	controls_menu.handle(ev, axes)
	if ev is InputEventJoypadMotion and controls_menu.visible:
		axes[ev.axis] = ev.axis_value

func _input(ev):
	if not focused:
		return
	if controls_menu.visible:
		if not ev is InputEventKey:
			_menu_input(ev)
		return
	if ev is InputEventJoypadButton:
		_pad_button(ev)
	elif ev is InputEventJoypadMotion and phase != "paused":
		if absf(ev.axis_value) > 0.3:
			show_pad = true
		var before := axes.duplicate()
		axes[ev.axis] = ev.axis_value
		# Una acción asignada a un gatillo o a un stick se pulsa al pasar de la mitad.
		for code in [Controls.axis_code(ev.axis, 1.0), Controls.axis_code(ev.axis, -1.0)]:
			if Controls.axis_strength(code, before) <= 0.5 and Controls.axis_strength(code, axes) > 0.5:
				_queue_action(controls.action_of("mando", code))
		if ev.axis == JOY_AXIS_LEFT_X:
			if absf(ev.axis_value) < 0.25:
				stick_latched = false
			elif phase == "title" and not stick_latched and absf(ev.axis_value) > 0.65:
				stick_latched = true
				select_runner(1 if ev.axis_value > 0 else -1)
	if phase == "title" and ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		show_pad = false
		if Hud.LEVELS_RECT.has_point(ev.position):
			select_difficulty(floori((ev.position.x - Hud.LEVELS_RECT.position.x) / Hud.LEVEL_WIDTH))
		elif Hud.FORMS_RECT.has_point(ev.position):
			preview_form(floori((ev.position.x - Hud.FORMS_RECT.position.x) / Hud.FORM_WIDTH))
		elif Hud.RUNNER_RECT.has_point(ev.position):
			select_runner(-1 if ev.position.x < Hud.RUNNER_RECT.get_center().x else 1)
		elif Rect2(63, 425, 388, 72).has_point(ev.position):
			restart("count")

func _unhandled_key_input(ev):
	if not focused or ev.echo:
		return
	if controls_menu.visible:
		_menu_input(ev)
		return
	if not ev.pressed:
		held.erase(ev.keycode)
		return
	if held.has(ev.keycode):
		return
	if phase != "paused":
		held[ev.keycode] = true
	elif ev.keycode not in [KEY_ESCAPE, KEY_Q, KEY_R, KEY_M]:
		return
	show_pad = false
	var key = ev.keycode
	if phase == "title" and key in [KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D]:
		select_runner(-1 if key in [KEY_LEFT, KEY_A] else 1)
	if phase == "title" and key in [KEY_Q, KEY_E]:
		select_difficulty(difficulty + (-1 if key == KEY_Q else 1))
	if phase == "title" and key == KEY_G:
		mixed = not mixed
	if phase == "title" and key == KEY_T:
		toggle_trial()
	if phase == "title" and key == KEY_N and has_method("_open_mode") and not time_trial:
		toggle_free()
	if phase == "title" and key == KEY_P:
		start_tutorial()
	if phase == "title" and key == KEY_O:
		controls_menu.open(false)
	if phase == "title" and key == KEY_V:
		preview_form(preview_stage + 1)
	if key == KEY_M:
		_toggle_mute()
	if key == KEY_ENTER or key == KEY_KP_ENTER:
		if phase in ["title", "results"]:
			restart("count")
	if key == KEY_ESCAPE:
		match phase:
			"results": restart("title")
			"racing": _pause()
			"paused": phase = resume_phase
			"count": restart("title")
			"title": get_tree().quit()
	if phase == "paused" and key == KEY_Q:
		restart("title")
	if key == KEY_R and phase in ["racing", "paused", "results"]:
		restart("count")
	_queue_action(controls.action_of("teclado", key))
	ui.queue_redraw()

func command():
	var action = presses.duplicate()
	presses.clear()
	var right: bool = controls.pressed("right", held, pad_buttons)
	var left: bool = controls.pressed("left", held, pad_buttons)
	var brake: bool = controls.pressed("brake", held, pad_buttons) or controls.analog("brake", axes) > 0.1
	action.steer = float(right) - float(left) if right or left else controls.analog("right", axes) - controls.analog("left", axes)
	action.throttle = 1.0 if controls.pressed("run", held, pad_buttons) else controls.analog("run", axes)
	var player: Dictionary = race.racers[0]
	var pilot: bool = Race.travel_mode(player) in ["air", "dig"] or (action.get("dash", false) and player.stage > 0 and Race.travel_kind(player.character) in ["air", "dig"])
	if pilot:
		action.rise = controls.pressed("jump", held, pad_buttons)
		action.dive = brake
	elif brake:
		action.throttle = 0.0
	if race.get("free") == true:
		action.steer = Race.Navigation.assist(player, action.steer, Race.agility(player))
	return action

func notify_player(msg):
	message = msg
	message_left = 1.1

func _physics_process(dt):
	if settings.visible:
		settings.tick()
		return
	if phase == "paused":
		return
	clock += dt
	message_left -= dt
	evolution_age += dt
	if phase == "count":
		# No consumir acciones pendientes ni modificar la simulación del fantasma.
		var accelerating = controls.pressed("run", held, pad_buttons) or controls.analog("run", axes) > 0.6
		var braking = controls.pressed("brake", held, pad_buttons) or controls.analog("brake", axes) > 0.1
		launch_hold = launch_hold + dt if accelerating and not braking else 0.0
		var old = ceili(pending)
		pending -= dt
		if pending <= 0.001:
			phase = "racing"
			if not time_trial and launch_hold > 0 and launch_hold <= 0.45:
				race.racers[0].boost = 1.15
				notify_player("¡Salida perfecta!")
			else:
				notify_player("¡YA!")
			effects.sound("go")
		elif ceili(pending) < old:
			effects.sound("tick")
	elif phase == "racing":
		advance(dt, command())
	elif phase == "results":
		if race.elapsed - race.racers[0].finish < 40.0:
			race.step(dt, {})
	update_view(dt)

func advance(dt, cmd):
	var player = race.racers[0]
	var before = player.energy
	if tutorial.active:
		var was: String = tutorial.state
		match tutorial.advance(race, dt, cmd):
			"hold":
				return
			"load":
				_load_lesson()
				return
			"end":
				phase = "results"
				effects.sound("finish")
				return
		if tutorial.state == "done" and was != "done":
			effects.sound("go")
	elif time_trial:
		trial.advance(race, cmd)
	else:
		race.step(dt, cmd)
	if cmd.get("attack", false) and player.attack_cd == 0 and not time_trial:
		notify_player("Sin objetivo vulnerable")
	if cmd.get("jump", false) and player.vertical > 9:
		effects.sound("jump")
	if before < 100 and player.energy == 100:
		notify_player("¡Listo!   %s   Evolucionar" % controls.label("evolve", show_pad))
	var combo := ""
	for event in race.events:
		if event.source == 0:
			match event.kind:
				"gust": combo = "Ciclón  ·  Contraataque" if player.stage == 2 and player.character in [1,9] else "Viento  ·  Aceleración"
				"tide": combo = "Marea  ·  Menos recarga"
				"ember": combo = "Fuego  ·  Menos recarga"
				"charge": combo = "Rayo  ·  Escudo" if player.character == 5 else "Rayo  ·  Turbo"
		var a = event.source
		var b = event.target
		effects.event(event, actors, colors)
		if a == 0 or b == 0:
			if event.kind == "attack":
				effects.sound("alert" if b == 0 else "cast" + str(Race.ELEMENTS[race.racers[a].character]))
			else:
				effects.sound(event.kind)
			match event.kind:
				"pickup":
					if Race.travel_mode(player) == "water" and player.boost >= Race.SURF_GATE_BOOST:
						notify_player("¡Impulso de surf!")
				"evolve":
					evolution_age = 0.0
					notify_player("¡Evolución!   " + Hud.FORMS[player.stage])
				"hit":
					if b == 0:
						notify_player("¡Salta las rocas!" if a == 0 else "Golpe de " + Hud.NAMES[race.racers[a].character])
					else:
						notify_player("¡Impacto en " + Hud.NAMES[race.racers[b].character] + "!")
				"block": notify_player("¡Bloqueado!" if b == 0 else "Bloqueo de " + Hud.NAMES[race.racers[b].character])
				"dodge": notify_player("¡Esquivado!" if b == 0 else Hud.NAMES[race.racers[b].character] + " ha esquivado")
				"rescue": notify_player("De vuelta a la pista")
				"finish": phase = "results"

	if combo and phase == "racing":
		notify_player(combo)
	if race.get("free") == true and message_left <= 0.0 and Race.Navigation.wrong_way(player):
		notify_player("Sentido contrario")

func update_camera(hero, dt):
	var s = hero.distance
	var x = hero.lane
	if dt <= 0.0 or phase != "racing":
		splash_age = 1.0
	elif above_bay and Race.lagoon(hero):
		splash_age = 0.0
	else:
		splash_age += dt
	above_bay = phase == "racing" and x > Race.SHORE and hero.height > 0.0
	var ocean := smoothstep(3.0, 9.0, x)
	var follow := lerpf(0.8, 1.0, ocean)
	if phase == "title":
		# Mismo encuadre para comparar el crecimiento sin ocultar patas ni crestas.
		camera.fov = 59
		camera.position = track.pos(3.55, 1.52 + sin(clock * 0.35) * 0.22) + Vector3.UP * 1.16
		camera.look_at(track.pos(0, 1.94) + Vector3.UP * 0.88)
	else:
		var mode := Race.travel_mode(hero)
		# La cámara responde al impulso en unos pocos fotogramas y vuelve con suavidad.
		# Las vistas instantáneas y los saltos de repetición descartan el pulso anterior.
		var active := 1.0 if hero.boost > 0 else 0.0
		var surfing := 1.0 if mode == "water" else 0.0
		if dt <= 0.0:
			rush_mix = active
			impulse_age = 1.0
			camera_bank = hero.steer
			surf_mix = surfing
		else:
			impulse_age = 0.0 if hero.boost > last_boost + 0.05 else impulse_age + dt
			rush_mix = lerpf(rush_mix, active, 1.0 - exp(-dt * (18.0 if active else 4.5)))
			camera_bank = lerpf(camera_bank, hero.steer, 1.0 - exp(-9.0 * dt))
			surf_mix = lerpf(surf_mix, surfing, 1.0 - exp(-6.0 * dt))
		last_boost = hero.boost
		var zoom: float = settings.values.zoom
		var pulse := zoom * sin(PI * clampf(impulse_age / 0.38, 0.0, 1.0))
		var cruise := 62.0 + minf(hero.speed * 0.22, 7.0)
		if mode in ["air", "wire"]:
			cruise = 75.0
		var target: float = cruise + (80.0 - cruise) * rush_mix * zoom + 4.0 * pulse + 5.0 * (settings.values.fov - 1)
		camera.fov = lerpf(camera.fov, target, 1.0 - exp(-14.0 * dt)) if dt else target
		# Seguir la cota del cuerpo sin un corte al pasar del borde al vacío.
		var ground := Race.floor_offset(s, x)
		var altitude: float = ground + hero.height
		var offset := altitude * 0.65 if altitude > 0.0 else altitude
		if mode == "air":
			offset = ground + hero.height * 0.94
		if x < -6.0:
			offset = ground + hero.height * 0.65
		if x < -3.0:
			follow = lerpf(follow, 1.0, smoothstep(3.0, 8.0, -x))
		var intro := smoothstep(0.55, 3.0, pending) if phase == "count" else 0.0
		var angle := intro * 1.78
		var chase := 5.2 if mode in ["air", "wire"] else 4.65
		var radius: float = lerpf(chase + (settings.values.distance - 1) * 0.65 + rush_mix * zoom * 0.32 + pulse * 0.26, 2.15, intro)
		var rear = track.pos(s - radius * cos(angle), lerpf(x * follow, x, intro) + radius * sin(angle))
		camera.position = rear + Vector3.UP * (lerpf(2.06 - 0.53 * surf_mix, 0.82, intro) + offset)
		var focus = track.pos(s + 5.6 * (1.0 - intro), lerpf(x * lerpf(0.83, 1.0, maxf(ocean, smoothstep(3.0, 8.0, -x))) + camera_bank * (0.88 + ocean * 1.35), x, intro))
		var pitch_down := smoothstep(1.0, 4.0, -ground) * smoothstep(0.0, 3.0, hero.height) * 0.75
		camera.look_at(focus + Vector3.UP * (0.68 + offset - 0.22 * surf_mix - pitch_down))
		if hero.has("heading") and phase != "count":
			# Girar alrededor del corredor y mantener la altura de persecución.
			var yaw: float = hero.heading
			follow_heading = lerp_angle(follow_heading, yaw, 1.0-exp(-dt*10.0)) if dt > 0 else yaw
			var pivot: Vector3 = track.pos(s, x)
			camera.position = pivot + (camera.position-pivot).rotated(Vector3.UP, -follow_heading)
			camera.global_rotate(Vector3.UP, -follow_heading)
		else:
			follow_heading = 0.0
		camera.rotate_object_local(Vector3.BACK, -camera_bank * settings.values.roll * (0.092 if mode == "air" else 0.058))


# Only fade runners that intersect the line of sight to the player. A jump
# can put two runners at the same track position but far apart on screen.
func rival_opacity(center: Vector3, player: Vector3) -> float:
	var nearest := Geometry3D.get_closest_point_to_segment(center, camera.position, player)
	return smoothstep(0.52, 1.18, center.distance_to(nearest))


# El fantasma no tiene sombra, estela ni sonido, para no confundirlo con un rival.
func update_ghost():
	if ghost_actor == null:
		return
	var r = trial.ghost.racers[0]
	var gap = r.distance - race.racers[0].distance
	if r.finish > 0.0 or phase == "results" or gap <= -4 or gap >= 155:
		ghost_actor.set_opacity(0.0)
		return
	ghost_actor.position = track.floor_pos(r.distance, r.lane) + Vector3.UP * (r.height + 0.02)
	var opacity := GHOST_OPACITY * rival_opacity(ghost_actor.position + Vector3.UP * RUNNER_SCALE,
		actors[0].position + Vector3.UP * RUNNER_SCALE)
	ghost_actor.set_opacity(opacity)
	if ghost_actor.visible:
		_aim(ghost_actor, r, clock, r.stage)
		_sink(ghost_actor, r)


func _aim(actor, r, time, stage) -> Vector3:
	var front = track.floor_pos(r.distance + 0.9, r.lane) - track.floor_pos(r.distance - 0.9, r.lane)
	actor.look_at(actor.position + front)
	actor.rotate_object_local(Vector3.UP, - r.steer * 0.26 - r.get("heading", 0.0))
	actor.pose(time, r.speed, r.height > 0.01, r.steer, stage, r.boost > 0, r.stun > 0)
	var mode := Race.travel_mode(r)
	actor.pose_travel("air" if mode == "wire" else mode, clock)
	return front


func _sink(actor, r):
	if r.depth > 0.0:
		actor.position.y -= r.depth
		return
	match Race.travel_mode(r):
		"wire": actor.position.y -= 1.24 * clampf(r.height / Race.WIRE_HEIGHT, 0.0, 1.0)
		"dig":
			var depth = minf(r.travel_left, Race.TRAVEL_DURATION[r.stage] - r.travel_left)
			if not r.piloting:
				actor.position.y -= 2.25 * smoothstep(0, 0.16, depth)
		"water": actor.position.y -= 0.22


func update_view(dt):
	var hero = race.racers[0]
	update_camera(hero, dt)
	track.reflect_landscape(camera, hero.distance, hero.lane)
	var chest := Vector3.UP * RUNNER_SCALE
	for i in race.racers.size():
		var actor = actors[i]
		var r = race.racers[i]
		var gap = r.distance - hero.distance
		var pt = track.floor_pos(r.distance, r.lane)
		actor.position = pt + Vector3.UP * (r.height + 0.02)
		var opacity := 1.0
		if i != 0:
			if phase == "title" or r.finish > 0 or gap <= -4 or gap >= 155:
				opacity = 0.0
			elif gap < 1.2:
				opacity = rival_opacity(actor.position + chest, actors[0].position + chest)
		actor.set_opacity(opacity)
		shadows[i].visible = actor.visible
		if not actor.visible:
			wakes[i].hide()
			continue
		var stage = preview_stage if phase == "title" and i == 0 else r.stage
		var front := _aim(actor, r, clock + i * 0.21, stage)
		shadows[i].position = pt + Vector3.UP * 0.04
		shadows[i].look_at(shadows[i].position + front)
		var mode := Race.travel_mode(r)
		var wake = wakes[i]
		wake.transform = actor.transform
		var trail := mode
		if trail.is_empty() and Race.lagoon(r) and r.speed > 2.0:
			trail = "water"
		wake.draw_travel(trail if opacity > 0.4 and settings.values.trails else "", clock, colors[i])
		if i == 0 and splash_age < 0.44 and settings.values.trails and Race.lagoon(r):
			wake.splash(splash_age / 0.44)
		_sink(actor, r)
		if mode == "dig":
			shadows[i].hide()
	update_ghost()
	var zone = Track.zone_at(hero.distance)
	effects.ambience(zone, hero, dt, phase)
	if speed_mix.muted != effects.muted:
		speed_mix.muted = effects.muted
	speed_mix.update(race.racers, zone, dt, phase)
	effects.sync(race, clock, dt, phase)
	ui.queue_redraw()
