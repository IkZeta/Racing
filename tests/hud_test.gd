extends "res://tests/harness.gd"
# Partes del HUD en caché: solo se repintan cuando cambia lo que muestran.
const STATIC := ["identity", "dial", "block", "jump", "dash", "attack", "mark0", "mark11"]
var game
var paints := {}


func watch() -> void:
	for id in game.ui._pieces:
		if not paints.has(id):
			paints[id] = 0
			game.ui._pieces[id].node.draw.connect(func(): paints[id] += 1)


# Dibuja el estado actual varias veces y devuelve cuántas se repintó cada parte.
func draw(frames := 5) -> Dictionary:
	watch()
	var before := paints.duplicate()
	for i in frames:
		game.ui.queue_redraw()
		await process_frame
	var counts := {}
	for id in paints:
		counts[id] = paints[id] - before[id]
	return counts


func shown(id: String) -> bool:
	return game.ui._pieces[id].node.visible


func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	game.focused = true
	check(game.ui._pieces.is_empty(), "el título no crea partes")
	game.restart("racing")
	await draw(3)
	var me: Dictionary = game.race.racers[0]

	var idle := await draw()
	for id in STATIC:
		check(shown(id) and idle[id] == 0, "%s: visible y sin repintar si no cambia (%d)" % [id, idle[id]])

	me.distance = 1200.0
	me.speed = 24.0
	me.energy = 0.4
	var moved := await draw()
	check(moved.values().all(func(n): return n == 0), "moverse no repinta ninguna parte: %s" % [moved])
	check(absf(game.ui._pieces.mark0.node.position.x - 640.0) < 0.01, "la marca propia va a mitad de la barra")

	me.energy = 55.0
	var charged := await draw()
	check(charged.identity == 1 and charged.dial == 0 and charged.dash == 0, "la energía solo repinta el retrato: %s" % [charged])
	me.dash_cd = 2.02
	var used := await draw()
	check(used.dash == 1 and used.attack == 0, "la recarga solo repinta su botón: %s" % [used])
	me.dash_cd = 2.01
	check((await draw()).dash == 0, "la recarga avanza en pasos de 0,05 s")
	me.dash_cd = 0.0
	check((await draw()).dash == 1, "el botón vuelve a estar listo")

	game.show_pad = true
	var pad := await draw()
	check(pad.identity == 1 and pad.jump == 1, "cambiar a mando actualiza las teclas")
	game.show_pad = false
	await draw()

	game._pause()
	await draw(2)
	check(STATIC.all(func(id): return not shown(id)), "la pausa oculta las partes")
	game.settings.open()
	await draw(3)
	check(STATIC.all(func(id): return not shown(id)), "ajustes sin piezas de carrera")
	game.settings.close(false)
	game.phase = "racing"
	await draw(2)
	check(STATIC.all(shown), "al continuar vuelven")

	# Contrarreloj: solo la marca propia. Después, una carrera con las doce.
	game.restart("title")
	await draw(2)
	check(STATIC.all(func(id): return not shown(id)), "el título las oculta")
	game.time_trial = true
	game.restart("racing")
	await draw(2)
	check(shown("mark0") and not shown("mark11"), "contrarreloj con una sola marca")
	game.time_trial = false
	game.restart("racing")
	await draw(2)
	var top: Node = game.ui.get_child(-1)
	check(shown("mark11") and top == game.ui._pieces.mark0.node, "la marca propia queda encima")
	game.effects.stop_audio()
	game.queue_free()
	await create_timer(0.45).timeout
