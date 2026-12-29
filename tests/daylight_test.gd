extends "res://tests/harness.gd"

# Vistas fijas de la misma carrera, sin tocar las preferencias del jugador.
const VIEWS := {"costa": 47.0, "faro": 91.0, "cerezos": 236.0, "puente": 283.0, "volcan": 625.0}

const Mirror = preload("res://landscape_reflection.gd")

func check_plane() -> void:
	var source := Transform3D(Basis.from_euler(Vector3(-0.2,0.4,0.05)), Vector3(3,5,7))
	var plane := Plane(Vector3(0,1,0.22).normalized(),2.0)
	var other := Mirror.reflected(source,plane)
	check(is_equal_approx(other.basis.determinant(),1.0), "ejes de la cámara reflejada")
	check(is_zero_approx(plane.distance_to(source.origin)+plane.distance_to(other.origin)), "distancias al plano")
	check(Mirror.reflected(other,plane).is_equal_approx(source), "doble reflejo en pendiente")


func profile() -> void:
	var times := PackedFloat64Array()
	var last := Time.get_ticks_usec()
	for i in 72:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if i >= 12:
			times.append((now-last)*0.001)
		last = now
	times.sort()
	print("60 muestras, mediana %.2f ms, p95 %.2f ms" % [times[30],times[56]])


func run() -> void:
	check_plane()
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.effects.set_muted(true)
	game.set_physics_process(false)
	game.show_pad = false
	game.selected = 1
	game.restart("racing")
	game.track.set_process(false)
	var leaves: MeshInstance3D = game.track.get_node("LeafClusters")
	var count := (leaves.mesh as ArrayMesh).surface_get_array_len(0)
	check(count > 0 and count <= 150000, "presupuesto de follaje %d" % count)
	check(leaves.mesh.get_surface_count() == 1, "un solo lote para el follaje")
	if "--captures" in OS.get_cmdline_user_args():
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
	else:
		check(game.track._mirror == null, "sin segunda cámara en modo headless")
	var hero: Dictionary = game.race.racers[0]
	for label in VIEWS:
		hero.merge({"distance": VIEWS[label], "lane": 0.0, "stage": 1, "speed": 23.0}, true)
		game.clock = 4.0
		game.update_view(0.0)
		check(game.camera.is_position_in_frustum(game.actors[0].position), label + " con corredor a la vista")
		if "--captures" in OS.get_cmdline_user_args():
			var mirror: SubViewport = game.track._mirror
			check((mirror.render_target_update_mode == SubViewport.UPDATE_DISABLED) == (label == "volcan"), "reflejo " + label)
			for surface in ["Asphalt", "Canal"]:
				check(game.track.get_node(surface).layers & Mirror.SCENERY == 0, "sin realimentación " + surface)
			await process_frame
			await RenderingServer.frame_post_draw
			var shot := root.get_texture().get_image()
			check(shot.get_size() == Vector2i(1280,720), "resolución " + label)
			check(shot.save_png("res://build/daylight_" + label + ".png") == OK, label)
			if label == "cerezos":
				print("Cerezos con reflejos")
				await profile()
				game.track._mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
				print("Cerezos con reflejo congelado")
				await profile()
	game.queue_free()
	await process_frame
