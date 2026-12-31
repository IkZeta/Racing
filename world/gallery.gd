extends Node
# Retratos de las criaturas: se fotografían los modelos una vez al abrir el juego y se
# guardan en una sola textura, con una columna por corredor y una fila por forma.
# Mientras no están listos, o sin pantalla, el menú usa los iconos de hud.gd.
const Runner = preload("res://runner.gd")
const CELL := 256
# Metros que abarca cada celda.
const SPAN := 3.75

# Se conservan al cambiar de escena: solo se fotografían una vez.
static var texture: ImageTexture
# Zona ocupada y cara de cada retrato, en píxeles de la textura.
static var bodies := {}
static var faces := {}


# ui: HUD que se repinta cuando los retratos están listos.
func shoot(ui) -> void:
	if texture or DisplayServer.get_name() == "headless":
		return
	var room := SubViewport.new()
	room.size = Vector2i(CELL * 12, CELL)
	room.own_world_3d = true
	room.transparent_bg = true
	room.msaa_3d = Viewport.MSAA_4X
	room.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(room)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dce6ff")
	env.ambient_light_energy = 0.62
	var air := WorldEnvironment.new()
	air.environment = env
	room.add_child(air)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 150, 0)
	sun.light_color = Color("fff3dc")
	sun.light_energy = 0.75
	room.add_child(sun)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = SPAN
	room.add_child(camera)
	camera.look_at_from_position(Vector3(0, 2.05, -9.0), Vector3(0, 1.45, 0))
	camera.current = true
	var cast := []
	for i in 12:
		var actor = Runner.new()
		room.add_child(actor)
		actor.build(i)
		# La cámara mira hacia +Z: la primera columna queda en +X.
		actor.position.x = (5.5 - i) * SPAN
		actor.rotation.y = -0.5
		cast.append(actor)
		await get_tree().process_frame
		# Se ha abierto otro modo antes de acabar: la escena siguiente hará las fotos.
		if not is_inside_tree():
			return
	var sheet := Image.create(CELL * 12, CELL * 3, false, Image.FORMAT_RGBA8)
	for stage in 3:
		for actor in cast:
			actor.pose(1.0 + stage, 0.0, false, 0.0, stage, false, false)
		room.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		if not is_inside_tree():
			return
		var shot := room.get_texture().get_image()
		shot.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, shot.get_size()), Vector2i(0, CELL * stage))
		for i in 12:
			var corner := Vector2i(CELL * i, CELL * stage)
			var used := sheet.get_region(Rect2i(corner, Vector2i.ONE * CELL)).get_used_rect()
			bodies[Vector2i(i, stage)] = Rect2(corner + used.position, used.size)
			var eye := camera.unproject_position(cast[i].head_position())
			var reach := clampf(used.size.y * [0.31, 0.20, 0.165][stage], 26.0, 62.0)
			faces[Vector2i(i, stage)] = Rect2(eye + Vector2(0, CELL * stage) - Vector2.ONE * reach, Vector2.ONE * reach * 2.0)
		await get_tree().process_frame
		if not is_inside_tree():
			return
	sheet.generate_mipmaps()
	texture = ImageTexture.create_from_image(sheet)
	if OS.get_cmdline_user_args().has("--captures"):
		sheet.save_png("res://build/mundo_galeria.png")
	room.queue_free()
	for piece in ui._pieces.values():
		piece.key = null


# Criatura entera apoyada en el borde inferior de area.
func draw_body(ui: CanvasItem, id: int, stage: int, area: Rect2) -> void:
	var from: Rect2 = bodies[Vector2i(id, stage)]
	var size := from.size * minf(area.size.x / from.size.x, area.size.y / from.size.y)
	ui.draw_texture_rect_region(texture, Rect2(Vector2(area.get_center().x - size.x * 0.5, area.end.y - size.y), size), from)


# Cara dentro de un círculo.
func draw_face(ui: CanvasItem, id: int, stage: int, at: Vector2, radius: float) -> void:
	var from: Rect2 = faces[Vector2i(id, stage)]
	var points := PackedVector2Array()
	var coords := PackedVector2Array()
	for k in 40:
		var ray := Vector2.from_angle(TAU * k / 40.0)
		points.append(at + ray * radius)
		coords.append((from.get_center() + ray * from.size * 0.5) / Vector2(texture.get_size()))
	ui.draw_colored_polygon(points, Color.WHITE, coords, texture)
