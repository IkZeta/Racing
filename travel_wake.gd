extends MultiMeshInstance3D
# Una sola llamada de dibujo por estela. El eje +Z apunta hacia atrás.
const COUNT := 24

func _init():
	var ball := SphereMesh.new()
	ball.radial_segments = 8
	ball.rings = 4
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	ball.material = mat
	multimesh = _cloud(ball)
	visible = false

func _cloud(ball: Mesh) -> MultiMesh:
	var cloud := MultiMesh.new()
	cloud.transform_format = MultiMesh.TRANSFORM_3D
	cloud.use_colors = true
	cloud.mesh = ball
	cloud.instance_count = COUNT
	return cloud

# La primera estela aparece en plena carrera y Godot compila entonces su sombreador.
# Una muestra imperceptible lo prepara en el primer fotograma, durante la carga.
func _ready():
	_warm_up.call_deferred()

func _warm_up():
	if not is_inside_tree():
		return
	var camera := get_viewport().get_camera_3d()
	# Basta una muestra por escena: todas las estelas comparten sombreador.
	if camera == null or camera.has_meta("wake_ready"):
		return
	camera.set_meta("wake_ready", true)
	var sample := MultiMeshInstance3D.new()
	sample.multimesh = _cloud(multimesh.mesh)
	for i in COUNT:
		sample.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0005), Vector3.ZERO))
		sample.multimesh.set_instance_color(i, Color.WHITE)
	sample.position = Vector3.FORWARD
	camera.add_child(sample)
	# Entre dos avisos de fotograma siempre se dibuja uno.
	for i in 2:
		if not is_inside_tree():
			return
		await get_tree().process_frame
	if is_instance_valid(sample):
		sample.queue_free()

func part(i: int, pos: Vector3, size: Vector3, color: Color):
	multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(size), pos))
	multimesh.set_instance_color(i, color)

func draw_travel(mode: String, clock: float, tint: Color):
	visible = not mode.is_empty()
	if not visible:
		return
	for i in COUNT:
		var s := -1.0 if i % 2 == 0 else 1.0
		var t := fmod(float(i / 2) / 12.0 + clock * 1.9, 1.0)
		var arc := 4 * t * (1 - t)
		var fade := 1 - t
		match mode:
			"water":
				if i < 16:
					var f := floorf(i * 0.5) / 8.0
					var foam := Color("40daff").lerp(Color("edffff"), 0.57 + 0.42 * sin(i + clock * 12.0))
					var crest := 0.06 + 0.08 * sin(f * 15.0 - clock * 14.0)
					part(i, Vector3(s * (0.29 + f * 1.46), crest, 4.1 * f - 0.32),
						Vector3(0.62 + f * 0.21, 0.28 * (1.0 - f), 1.64), foam)
					var stream := multimesh.get_instance_transform(i)
					stream.basis = stream.basis.rotated(Vector3.UP, s * 0.34)
					multimesh.set_instance_transform(i, stream)
				else:
					part(i, Vector3(s * (0.27 + 1.96 * t), 0.14 + arc * 0.64, t * 3.2),
						Vector3(0.14, 0.23, 0.51) * fade, Color("efffff"))
			"lava":
				var ember := Color("ff5317").lerp(Color("fff095"),fade)
				var drift := 0.38 + arc*0.25 + 0.8*t
				var high := 0.1 + arc*(0.16 if i%3 else 0.82)
				part(i,Vector3(s*drift,high,t*3.1),Vector3(0.18,0.19,0.84)*fade,ember)
			"dig":
				var earth := Color("75412e") if i%4 < 2 else Color("b76235")
				if i < 12:
					part(i,Vector3(s*0.22,0.03,i*0.2-0.6),Vector3(0.82,0.46,0.91)*(1-i*0.045),earth)
				else:
					part(i,Vector3(s*(0.21+t),arc*0.82,t*1.6),Vector3.ONE*0.25*fade,tint if i%3==0 else earth)
			"wire":
				var spark := Color("ffed31") if i%4 < 2 else Color("83ffff")
				part(i,Vector3(s*(0.1+arc*0.39),0.14+sin(i+clock*32)*0.18,t*3),Vector3(0.13,0.12,0.62)*fade,spark)
			"air":
				part(i,Vector3(s*(1.12+0.44*t),0.88+0.16*sin(clock*10-t*4),t*3.8),Vector3(0.073,0.073,1.12)*fade,Color.WHITE if i%4<2 else tint)


# Al tocar el agua se abre una corona. Las dos ramas de la estela siguen detrás.
func splash(t: float) -> void:
	visible = true
	var arc := 4.0 * t * (1.0 - t)
	for j in 8:
		var side := 1.0 if j%2 else -1.0
		var distance := 0.38 + 2.25 * t + 0.12 * sin(j * 7.3)
		var height := arc * (0.52 + 0.18 * (j%4))
		var pos := Vector3(side * distance, height, 0.35 * j + t * 1.5)
		var size := Vector3(0.42, 0.72 + height, 0.54) * (1.0 - t)
		var basis := Basis(Vector3.BACK, -side * 0.64) * Basis.from_scale(size)
		multimesh.set_instance_transform(16+j, Transform3D(basis, pos))
		multimesh.set_instance_color(16+j, Color("abf7ff") if j%3 == 0 else Color.WHITE)
