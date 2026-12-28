extends "res://tests/harness.gd"
# Reproductor: formato del archivo, saltos exactos, cambio de corredor y controles.
const Race = preload("res://race.gd")
const Tape = preload("res://replay/tape.gd")
const Playback = preload("res://replay/playback.gd")
const Perspective = preload("res://replay/perspective.gd")
const FOLDER := "user://prueba_repeticiones"


# Una orden con decimales, frenadas y todas las acciones, distinta en cada puesto.
func pilot(race, slot: int) -> Dictionary:
	var t: int = race.tick
	var r: Dictionary = race.racers[slot]
	return {"steer": sin(t * 0.021 + slot) * 0.7, "throttle": 0.35 if t % 700 < 40 else 1.0,
		"jump": t % 151 == 0, "dash": r.dash_cd == 0.0 and t % 90 == slot, "attack": t % 97 == 0,
		"evolve": r.energy >= 100.0, "block": not r.incoming.is_empty()}


# Carrera con dos puestos dirigidos hasta que llegan los dos. keep: ticks cuyo estado guardar.
func record(keep: Array, limit := Tape.MAX_TICKS) -> Dictionary:
	var race = Race.new(3, Race.Ai.HARD, 77)
	race.racers[7].character = race.racers[1].character
	var tape = Tape.begin(race)
	var states := {}
	while tape.ticks < limit and (race.racers[0].finish == 0.0 or race.racers[5].finish == 0.0):
		var orders := {0: pilot(race, 0)}
		# El puesto 5 se suma más tarde y descansa un rato, como en una partida en red.
		if tape.ticks >= 200 and not (tape.ticks > 900 and tape.ticks < 1000):
			orders[5] = pilot(race, 5)
		race.advance_tick(orders)
		tape.add(race, orders)
		if tape.ticks in keep:
			states[tape.ticks] = race.snapshot()
	return {"tape": tape, "states": states, "race": race}


func check_file(made: Dictionary) -> void:
	var tape = made.tape
	var path: String = tape.save(FOLDER)
	check(not path.is_empty() and Tape.saved(FOLDER) == PackedStringArray([path]), "guardar y listar")
	var other: String = tape.save(FOLDER)
	check(other != path and Tape.saved(FOLDER).size() == 2, "no se sobrescribe al guardar en el mismo segundo")
	var copy = Tape.open(path)
	check(copy != null and copy.ticks == tape.ticks and copy.first == tape.first \
		and copy.slots == tape.slots and copy.checks == tape.checks, "la copia leída es idéntica")
	var bytes: PackedByteArray = tape.to_bytes()
	print("Archivo: %d bytes para %d ticks y dos puestos" % [bytes.size(), tape.ticks])
	check(Tape.from_bytes(bytes.slice(0, bytes.size() - 9)) == null, "archivo cortado")
	var damaged := bytes.duplicate()
	damaged[2000] ^= 1
	check(Tape.from_bytes(damaged) == null, "archivo alterado")
	check(Tape.from_bytes(PackedByteArray()) == null, "archivo vacío")
	check(Tape.open(FOLDER.path_join("nada.rafaga")) == null, "archivo ausente")
	# Bien firmado, pero con datos imposibles.
	for change in [{"version": 99}, {"ticks": 0}, {"ticks": tape.ticks + 1}, {"slots": {12: PackedByteArray([1])}},
			{"slots": {0: PackedByteArray()}}, {"first": {}}, {"checks": PackedByteArray([1])}]:
		var data: Dictionary = bytes_to_var(bytes.slice(Tape.HASH))
		data.merge(change, true)
		var body := var_to_bytes(data)
		check(Tape.from_bytes(Tape._sha(body) + body) == null, "datos no válidos: %s" % [change.keys()])


func check_playback(made: Dictionary) -> void:
	var playback = Playback.new(Tape.open(Tape.saved(FOLDER)[0]))
	var started := Time.get_ticks_msec()
	var turns := 0
	while not playback.prepare(12):
		turns += 1
	print("Preparación: %d ticks en %d ms, %d turnos" % [playback.total, Time.get_ticks_msec() - started, turns + 1])
	check(turns > 0, "la preparación se reparte en varios fotogramas")
	check(playback.mismatch == -1, "las huellas coinciden")
	check(playback.position() == 0, "empieza en el primer tick")
	check(playback.finishes.size() == 12 and playback.total >= made.tape.ticks, "la IA termina la carrera")
	# Hacia delante, hacia atrás, en el borde de una instantánea y repetido.
	for tick in [3000, 240, 239, 241, 4999, 1, 950, 950, 3000]:
		playback.seek(tick)
		check(playback.position() == tick and playback.race.snapshot() == made.states[tick], "salto exacto al tick %d" % tick)
	playback.seek(made.tape.ticks)
	check(playback.race.snapshot() == made.race.snapshot(), "mismo estado al acabar la grabación")
	playback.seek(999999)
	check(playback.position() == playback.total and not playback.advance(), "no pasa del final")
	playback.seek(-5)
	check(playback.position() == 0, "no pasa del principio")

	var tampered = Tape.from_bytes(made.tape.to_bytes())
	var bytes: PackedByteArray = tampered.slots[0]
	bytes.encode_double(650 * Tape.BYTES + 8, 0.0)
	tampered.slots[0] = bytes
	playback = Playback.new(tampered)
	playback.prepare()
	check(playback.mismatch == 900, "una orden cambiada en el tick 650 se detecta en la huella del 900: %d" % playback.mismatch)


func check_perspective(made: Dictionary) -> void:
	var race = made.race
	for state in made.states.values():
		race.restore(state)
		race.racers[2].incoming = {"source": 9, "lane": 0.0, "remaining": 0.5}
		race.events = [{"kind": "attack", "source": 9, "target": 2}]
		for hero in 12:
			var view = Perspective.new()
			view.hero = hero
			view.copy(race)
			for i in 12:
				var slot: int = view.original(i)
				check(view.seen(slot) == i and view.racers[i].distance == race.racers[slot].distance \
					and view.racers[i].character == race.racers[slot].character, "corredor %d visto desde %d" % [slot, hero])
				for k in race.items.size():
					if bool(view.items[k].taken & (1 << i)) != bool(race.items[k].taken & (1 << slot)):
						check(false, "objeto %d de %d visto desde %d" % [k, slot, hero])
			check(view.original(view.racers[view.seen(2)].incoming.source) == 9, "atacante visto desde %d" % hero)
			check(view.original(view.events[0].source) == 9 and view.original(view.events[0].target) == 2, "evento visto desde %d" % hero)
	check(race.racers[2].incoming.source == 9, "la vista no cambia la carrera")


var game

func key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		game._unhandled_key_input(event)


func click(point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = point
	game._input(event)


func pad(button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	game._input(event)


func frames(count: int) -> void:
	for i in count:
		game._physics_process(1.0 / 60.0)


func capture(label: String) -> void:
	if OS.get_cmdline_user_args().has("--captures"):
		await process_frame
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png("res://build/%s.png" % label) == OK, "captura " + label)


func check_scene(made: Dictionary) -> void:
	game = load("res://replay/replay.tscn").instantiate()
	game.folder = FOLDER
	root.add_child(game)
	game.set_physics_process(false)
	game.effects.set_muted(true)
	game.focused = true
	check(game.file == Tape.saved(FOLDER)[-1], "abre la repetición más reciente")
	await capture("repeticion_carga")
	while not game.playback.ready:
		frames(1)
	var playback = game.playback
	check(game.phase == "racing" and game.notice.is_empty(), "empieza sola y sin avisos: " + game.notice)
	frames(60)
	check(playback.position() == 60, "1× avanza un tick por fotograma: %d" % playback.position())
	key(KEY_3)
	frames(60)
	check(playback.position() == 180, "2× avanza dos: %d" % playback.position())
	key(KEY_1)
	frames(2) # El cambio a 0,5× retrocede un tick una sola vez.
	var last: float = game.race.racers[0].distance
	var steps := []
	for i in 40:
		frames(1)
		steps.append(game.race.racers[0].distance - last)
		last = game.race.racers[0].distance
	check(playback.position() == 201, "0,5× avanza medio: %d" % playback.position())
	check(steps.min() > 0.0 and steps.max() < 2.0 * steps.min(), "0,5× se mueve en todos los fotogramas")
	key(KEY_SPACE)
	frames(30)
	check(game.phase == "paused" and playback.position() == 201, "la pausa detiene la repetición")
	key(KEY_PERIOD)
	check(playback.position() == 202, "un paso adelante")
	key(KEY_COMMA)
	key(KEY_COMMA)
	check(playback.position() == 200, "un paso atrás")
	key(KEY_RIGHT)
	check(playback.position() == 500, "cinco segundos adelante")
	key(KEY_LEFT)
	key(KEY_LEFT)
	check(playback.position() == 0, "cinco segundos atrás sin pasar del inicio")
	click(Vector2(game.Overlay.BAR.get_center()))
	check(absi(playback.position() - playback.total / 2) <= 1, "clic en la línea de tiempo")
	check(game.phase == "paused", "saltar no quita la pausa")

	for hero in 12:
		check(game.hero == hero, "corredor %d elegido" % hero)
		var r: Dictionary = playback.race.racers[hero]
		check(game.race.racers[0].distance == r.distance and game.actors[0].visible, "la cámara sigue al corredor %d" % hero)
		check(game.actors[0]._kind == r.character, "modelo del corredor %d" % hero)
		check(game.actors.all(func(a): return game.actors.count(a) == 1), "un modelo por puesto")
		var foot: Vector2 = game.camera.unproject_position(game.track.pos(r.distance, r.lane) + Vector3.UP * r.height)
		check(Rect2(400, 200, 480, 500).has_point(foot), "cámara sobre el corredor %d: %s" % [hero, foot])
		key(KEY_D)
	check(game.hero == 0, "después del último vuelve al primero")
	key(KEY_A)
	check(game.hero == 11, "y al revés")
	click(game.Overlay.row_rect(0).get_center())
	check(playback.race.rank_of(game.hero) == 1, "clic en el primero de la clasificación")
	check(playback.position() == roundi(playback.total * 0.5), "cambiar de corredor no mueve el tiempo")
	pad(JOY_BUTTON_A)
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	check(game.phase == "racing" and game.speed == 1.0, "mando: reproducir y velocidad")
	frames(90)
	await capture("repeticion_1x")

	# Recorrer el final con otro corredor: la llegada no corta la repetición.
	var first: int = playback.finishes.find_key(playback.finishes.values().min())
	game.watch(first)
	game.seek(playback.finishes[first] - 5)
	frames(30)
	check(game.phase == "racing" and game.race.racers[0].finish > 0.0, "sigue tras la llegada")
	game.seek(playback.total - 3)
	frames(10)
	check(game.phase == "paused" and playback.position() == playback.total, "se detiene al final")
	await capture("repeticion_fin")
	key(KEY_SPACE)
	check(game.phase == "racing" and playback.position() == 0, "reproducir desde el final vuelve a empezar")
	game.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	check(game.phase == "paused", "perder el foco pausa")
	game.focused = true
	check(not game.open_file("user://nada.rafaga") and game.notice.contains("nada") and game.playback == playback,
		"un archivo ilegible avisa y conserva la repetición")
	game.exhibition()
	while not game.playback.ready:
		frames(1)
	check(game.playback.finishes.size() == 12, "carrera de muestra completa")
	check(game.twins.is_empty(), "sin copias si no hay personajes repetidos")
	game.queue_free()
	await create_timer(0.25).timeout


# La partida normal guarda la carrera al llegar a meta y se puede volver a ver.
func check_recorder() -> void:
	game = load("res://main.tscn").instantiate()
	game.folder = FOLDER.path_join("juego")
	root.add_child(game)
	game.set_physics_process(false)
	game.effects.set_muted(true)
	game.restart("racing")
	for i in 100:
		game.advance(1.0 / 60.0, pilot(game.race, 0))
	game.restart("racing")
	while game.phase == "racing" and game.race.tick < Tape.MAX_TICKS:
		game.advance(1.0 / 60.0, pilot(game.race, 0))
	var files := Tape.saved(game.folder)
	check(files.size() == 1 and game.saved_path == files[0], "una carrera terminada, un archivo")
	var end: Dictionary = game.race.snapshot()
	var playback = Playback.new(Tape.open(files[0]))
	playback.prepare()
	check(playback.mismatch == -1, "la partida se repite igual")
	playback.seek(end.tick)
	check(playback.race.snapshot() == end, "mismo resultado que en la partida")
	game.restart("title")
	check(game.saved_path.is_empty(), "se descarta el acceso al resultado anterior")
	game.queue_free()
	await create_timer(0.25).timeout


func clean(folder: String) -> void:
	for entry in DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray():
		DirAccess.remove_absolute(folder.path_join(entry))
	DirAccess.remove_absolute(folder)


func run() -> void:
	clean(FOLDER.path_join("juego"))
	clean(FOLDER)
	var made := record([1, 239, 240, 241, 950, 3000, 4999])
	check_file(made)
	check_playback(made)
	check_perspective(made)
	await check_scene(made)
	await check_recorder()
	clean(FOLDER.path_join("juego"))
	clean(FOLDER)
