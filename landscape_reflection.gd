extends SubViewport
# Un solo reflejo para el paisaje. No se dibujan corredores, interfaz,
# calzada ni agua en esta capa, de modo que nunca se lee el destino activo.
const SCENERY := 1 << 10
const LANDMARKS := ["Cumulus", "Groves", "Lagoon", "Farallones", "FaroDelCanal",
	"Palmitos", "Veleros", "Balloons", "PuenteDeLaLuna", "VermilionGates", "Guirnaldas"]

var eye := Camera3D.new()
var surfaces: Array[ShaderMaterial] = []

func attach(track: Node3D, landmarks := LANDMARKS, receivers := ["Asphalt", "Canal"]) -> void:
	name = "LandscapeReflection"
	size = Vector2i(512, 288)
	render_target_update_mode = UPDATE_DISABLED
	disable_3d = false
	positional_shadow_atlas_size = 0
	track.add_child(self)
	eye.cull_mask = SCENERY
	add_child(eye)
	for label in landmarks:
		var mesh: MeshInstance3D = track.get_node(label)
		mesh.layers |= SCENERY
	for label in receivers:
		var surface: ShaderMaterial = track.get_node(label).material_override
		surface.set_shader_parameter("landscape", get_texture())
		surfaces.append(surface)


static func reflected(source: Transform3D, plane: Plane) -> Transform3D:
	# La segunda inversión conserva el sistema de ejes de la cámara.
	# El material invierte la coordenada vertical al leer la textura.
	var axes := source.basis
	var n := plane.normal
	var basis := Basis(axes.x.bounce(n), -axes.y.bounce(n), axes.z.bounce(n))
	return Transform3D(basis, source.origin - 2.0 * n * plane.distance_to(source.origin))


func follow(camera: Camera3D, plane: Plane, strength: float) -> void:
	render_target_update_mode = UPDATE_ALWAYS if strength > 0.0 else UPDATE_DISABLED
	for surface in surfaces:
		surface.set_shader_parameter("reflection_weight", strength)
	if strength <= 0.0:
		return
	eye.fov = camera.fov
	eye.far = camera.far
	var aspect := camera.get_viewport().get_visible_rect().size.aspect()
	var width := roundi(288.0 * aspect)
	if width != size.x:
		size = Vector2i(width, 288)
	eye.global_transform = reflected(camera.global_transform, plane)
