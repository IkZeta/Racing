extends "res://tests/harness.gd"
const Race = preload("res://race.gd")
const Trial = preload("res://trial.gd")
const FOLDER := "user://pruebas_contrarreloj"
var game


func clean() -> void:
	for file in DirAccess.get_files_at(FOLDER) if DirAccess.dir_exists_absolute(FOLDER) else PackedStringArray():
		DirAccess.remove_absolute(FOLDER.path_join(file))
	DirAccess.remove_absolute(FOLDER)


func trial() -> RefCounted:
	var made := Trial.new()
	made.folder = FOLDER
	return made


# Una contrarreloj completa. slow frena al empezar para empeorar el tiempo.
func drive(run, character: int, slow := 0) -> RefCounted:
	var race = run.start(character)
	for i in 9000:
		var order: Dictionary = race._ai(0, race.racers[0].distance)
		order.steer = order.steer * 0.777
		if i < slow:
			order.throttle = 0.0
		run.advance(race, order)
		if race.racers[0].finish > 0.0:
			break
	return race


func press(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		game._unhandled_key_input(event)


func run() -> void:
	clean()
	check_records()
	check_files()
	await check_game()
	clean()


func check_records() -> void:
	var run := trial()
	check(run.best(3).is_empty(), "sin récord al empezar")
	var first := drive(run, 3, 120)
	check(run.new_record and run.previous == 0.0 and run.ghost == null, "la primera carrera es récord y no tiene fantasma")
	check(run.laps.size() == 3 and run.laps[2] == first.racers[0].finish, "tres parciales")
	check(first.racers.slice(1).all(func(r): return r.distance < 20.0 and r.speed == 0.0), "sin rivales")
	var time: float = first.racers[0].finish

	var again := trial()
	var saved: Dictionary = again.best(3)
	check(saved.get("time") == time, "otra sesión carga el mismo récord")
	check(again.best(4).is_empty(), "cada personaje tiene su récord")

	var race = again.start(3)
	var ahead := 0
	for i in 9000:
		again.advance(race, race._ai(0, race.racers[0].distance))
		if i > 200 and race.racers[0].finish == 0.0:
			ahead += int(again.gap(race) < 0.0)
			if i == 1000:
				check(again.ghost.racers[0].distance < race.racers[0].distance, "el fantasma lento va detrás")
				check(absf(again.gap(race)) < 10.0, "diferencia razonable")
		if race.racers[0].finish > 0.0:
			break
	check(ahead > 1000, "la diferencia indica que se va por delante")
	check(again.new_record and race.racers[0].finish < time, "una carrera mejor sustituye el récord")
	var best: float = race.racers[0].finish
	while again.ghost.racers[0].finish == 0.0:
		again.ghost.advance_tick({0: Trial.decode(again.record.orders, again.ghost.tick)})
	check(again.ghost.racers[0].finish == time, "el fantasma termina con el tiempo de su carrera")

	drive(again, 3, 60)
	check(not again.new_record and trial().best(3).time == best, "una carrera peor conserva el récord")


func check_files() -> void:
	var run := trial()
	var good := FileAccess.get_file_as_bytes(run.path(3))
	check(good.size() < 20000, "un fantasma ocupa menos de 20 kB, son %d" % good.size())
	var data: Dictionary = bytes_to_var(good)
	var breaks := {
		"vacío": func(_d): return PackedByteArray(),
		"basura": func(_d): return PackedByteArray([1, 2, 3, 4, 5, 6, 7, 8, 9]),
		"otra versión": func(d): d.version = 99; return var_to_bytes(d),
		"otro personaje": func(d): d.character = 5; return var_to_bytes(d),
		"tiempo falso": func(d): d.time -= 1.0; return var_to_bytes(d),
		"órdenes alteradas": func(d):
			# Un solo tick sin acelerar puede no notarse mientras la velocidad ya baja.
			for tick in range(1000, 1060):
				d.orders[tick * 3 + 1] = 0
			return var_to_bytes(d),
		"incompleto": func(d): d.orders.resize(900); return var_to_bytes(d),
		"tipo incorrecto": func(d): d.orders = "no"; return var_to_bytes(d),
	}
	for label in breaks:
		var file := FileAccess.open(run.path(3), FileAccess.WRITE)
		file.store_buffer(breaks[label].call(data.duplicate(true)))
		file.close()
		check(trial().best(3).is_empty(), "descarta un archivo " + label)
	var after := trial()
	drive(after, 3)
	check(after.new_record and not trial().best(3).is_empty(), "se puede volver a grabar tras un archivo dañado")
	for order in [{}, {"steer": -1.0, "throttle": 1.0, "block": true}, {"steer": 1.0, "jump": true, "evolve": true}]:
		var bytes := Trial.encode(order)
		check(Trial.encode(Trial.decode(bytes, 0)) == bytes, "la orden grabada es estable")


func check_game() -> void:
	game = load("res://main.tscn").instantiate()
	game.trial.folder = FOLDER
	root.add_child(game)
	game.set_physics_process(false)
	game.effects.set_muted(true)
	game.selected = 3
	game.restart("title")
	press(KEY_T)
	check(game.time_trial, "T activa la contrarreloj")
	press(KEY_ENTER)
	check(game.ghost_actor != null and game.ghost_actor._kind == 3, "el fantasma usa el modelo del corredor")
	game.phase = "racing"
	for i in 400:
		game.advance(1.0 / 60, {"throttle": 1.0, "steer": 0.4 if i < 40 else 0.0})
		game.clock += 1.0 / 60
		game.update_view(1.0 / 60)
	await process_frame
	check(game.race.tick == 400 and game.trial.ghost.tick == 400, "fantasma y jugador avanzan a la vez")
	check(range(1, 12).all(func(i): return not game.actors[i].visible), "los rivales no se ven")
	check(game.ghost_actor.visible, "el fantasma se ve")
	press(KEY_ESCAPE)
	game._physics_process(1.0)
	check(game.trial.ghost.tick == 400, "la pausa detiene el fantasma")
	press(KEY_ESCAPE)
	press(KEY_R)
	check(game.trial.ghost.tick == 0 and game.race.tick == 0 and game.trial._orders.is_empty(), "reiniciar empieza de cero")
	game.phase = "racing"
	for i in 9000:
		game.advance(1.0 / 60, game.race._ai(0, game.race.racers[0].distance))
		if game.phase == "results":
			break
	game.update_view(1.0 / 60)
	await process_frame
	check(game.phase == "results" and not game.ghost_actor.visible, "resultados sin fantasma")
	press(KEY_ESCAPE)
	check(game.phase == "title" and game.ghost_actor == null, "volver al inicio retira el fantasma")
	press(KEY_T)
	press(KEY_ENTER)
	check(not game.time_trial and game.race.racers.all(func(r): return r.finish == 0.0), "la carrera normal recupera a los rivales")
	game.queue_free()
	await create_timer(0.25).timeout
