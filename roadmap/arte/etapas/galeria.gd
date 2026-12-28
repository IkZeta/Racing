extends SceneTree
func _initialize():
	call_deferred("show_forms")
func show_forms():
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 5.2
	camera.position = Vector3(0, 0, 10)
	var light := DirectionalLight3D.new()
	root.add_child(light)
	light.rotation_degrees = Vector3(-35,-32,0)
	light.light_energy = 1.15
	var world := Environment.new()
	world.background_mode = Environment.BG_COLOR
	world.background_color = Color("192847")
	world.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.ambient_light_color = Color("cfdfff")
	world.ambient_light_energy = 0.8
	camera.environment = world
	for page in 3:
		var group := Node3D.new()
		root.add_child(group)
		for index in 4:
			for form in 3:
				var actor = preload("res://runner.gd").new()
				group.add_child(actor)
				actor.build(page*4+index)
				actor.scale = Vector3.ONE*0.7
				actor.position = Vector3(-3.85 + (index%2)*4.65 + form*1.48,0.2 - floori(index/2.0)*2.55,0)
				actor.rotation.y = PI+0.32
				actor.pose(0,0,false,0,form,false,false)
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://build/formas%d.png"%page)
		group.free()
	quit()
