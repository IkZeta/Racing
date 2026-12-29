extends "res://tests/harness.gd"

func snap(label: String) -> void:
	if "--captures" in OS.get_cmdline_user_args():
		await process_frame
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png("res://build/pre8_" + label + ".png") == OK,label)

func run() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.effects.set_muted(true)
	game.set_physics_process(false)
	game.show_pad = false
	await snap("inicio")
	game.selected = 2
	game.restart("racing")
	var r: Dictionary = game.race.racers[0]
	r.merge({"speed":25.0, "distance":83.0, "stage":2, "height":2.5,"lane":11.0},true)
	game.clock = 3.0
	game.update_view(0.0)
	check(not game.wakes[0].visible, "sin espuma antes del contacto")
	r.height = 0.0
	for tick in 9:
		game.clock += 1.0/60
		game.update_view(1.0/60)
	check(game.splash_age < 0.2 and game.wakes[0].visible, "salpicadura al tocar el agua")
	await snap("espuma")
	game.settings.values.trails = 0
	game.update_view(1.0/60)
	check(not game.wakes[0].visible,"sin estelas")
	game.settings.values.trails = 1
	r.distance = 115.0
	game.clock += 1.1
	game.update_view(0.0)
	await snap("bahia")
	r.boost = 1.0
	for tick in 9:
		game.clock += 1.0/60
		game.update_view(1.0/60)
	await snap("turbo")
	game.selected = 1
	game.restart("racing")
	r = game.race.racers[0]
	r.merge({"distance":79.0, "lane":3.0, "stage":1, "energy":100.0,"speed":25.0},true)
	game.clock += 1.0
	game.advance(1.0/60,{"throttle":1.0,"evolve":true})
	check(game.evolution_age == 0.0,"inicio de evolución")
	game.evolution_age = 0.19
	game.update_view(0.0)
	await snap("evolucion")
	game.evolution_age = 1.0
	r.merge({"distance":101.0, "lane":14.0, "height":8.0, "travel_left":3.0, "piloting":true,"steer":0.55},true)
	game.clock += 1.0
	game.update_view(0.0)
	check(game.camera.is_position_in_frustum(game.actors[0].position),"vuelo visible")
	await snap("planeo")
	game.queue_free()
	await process_frame
