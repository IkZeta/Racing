extends "res://tests/harness.gd"
# Selección automática entre los modelos privados y las criaturas procedurales.
# Con --captures guarda en build/criaturas/ una hoja por criatura.

const Runner = preload("res://runner.gd")
const RunnerSkin = preload("res://adult_skin.gd")
const POSES := ["quieto", "zancada", "paso", "salto", "air", "water", "dig"]


func run() -> void:
	var shots := "--captures" in OS.get_cmdline_user_args()
	if shots:
		DirAccess.make_dir_recursive_absolute("res://build/criaturas")
		var light := DirectionalLight3D.new()
		light.rotation_degrees = Vector3(-45, 150, 0)
		root.add_child(light)
		var env := WorldEnvironment.new()
		env.environment = Environment.new()
		env.environment.background_mode = Environment.BG_COLOR
		env.environment.background_color = Color("bcdcf5")
		env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color = Color.WHITE
		env.environment.ambient_light_energy = 0.7
		root.add_child(env)
		var camera := Camera3D.new()
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = 7.6
		root.add_child(camera)
		camera.look_at_from_position(Vector3(-20, 9, -14), Vector3(0, 2.6, 0))
	var private := 0
	for kind in 12:
		var local := range(3).all(func(stage): return ResourceLoader.exists(RunnerSkin.path(kind, stage)))
		private += int(local)
		var actors: Array[Runner] = []
		for index in POSES.size() * 3 if shots else 3:
			var stage := index / POSES.size() if shots else index
			var actor := Runner.new()
			root.add_child(actor)
			actor.build(kind)
			actor.scale = Vector3.ONE * 0.7
			check((actor._adult != null) == local, "selección automática del modelo")
			var pose: String = POSES[index % POSES.size()] if shots else "quieto"
			# Un salto de tiempo adopta la pose sin mezcla y avanza la fase 2,1 rad.
			actor._phase = {"zancada": PI / 2, "paso": PI}.get(pose, 0.0) - 2.1
			actor.pose(1.0, 0.0 if pose == "quieto" else 28.0, pose in ["salto", "air"], 0.0, stage, false, false)
			actor.pose_travel(pose if pose in ["air", "water", "dig"] else "", 1.0)
			check(actor._rig.visible != local, "solo una representación visible")
			if local:
				check(actor._adult.form == stage, "GLB en cada etapa")
				check(actor._adult.materials.size() >= 3, "materiales propios")
				check(not pose in RunnerSkin.TRAVELS or actor._adult.rotation.x < -0.7, "pose de viaje aplicada")
			if shots:
				var along := Vector3(-14, 0, 20).normalized()
				actor.position = along * (index % POSES.size() - 3) * 1.85 + Vector3.UP * (2 - stage) * 2.35
			actors.append(actor)
		if shots:
			for i in 3:
				await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://build/criaturas/%s.png" % RunnerSkin.MODELS[kind])
		for actor in actors:
			actor.free()
	print("Criaturas con modelo privado: %d de 12" % private)
