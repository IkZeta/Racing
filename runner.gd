extends Node3D


const MILK: = Color("fff4d7")
const INK: = Color("202143")
const PALETTES: = [
	["16cec0", "086d86", "8fffe1", "ffbc22", "ff692a"], 
	["ff6541", "a32b4e", "ffb139", "ffe749", "ff8b21"], 
	["409bff", "343aa5", "77faff", "ff788e", "cc2467"], 
	["b379ff", "5037a3", "ffbbff", "60ffda", "0eabcf"],
	["73ce56", "236446", "c4ff72", "ffbc44", "f55839"],
	["ffd43b", "7c3e45", "fff483", "34e4ff", "1273bf"],
	["ff719e", "922957", "ffd6ba", "52ffee", "326eb5"],
	["abdbfd", "4459a1", "f0ffff", "f68faf", "9a51bb"],
	["c88659", "663847", "ffda84", "6ae5d7", "106478"],
	["646193", "242240", "b3adff", "f75988", "921641"],
	["f499ef", "913f9a", "ffd7f1", "91ed74", "148c78"],
	["e89938", "713a26", "ffde82", "a6f6ff", "267baa"]
]

var _kind: int
var _digger: bool
var _flier: bool
var _adult_face: MeshInstance3D
var _adult_tail: MeshInstance3D
var _mature: Array[Node3D] = []
var _fur: Color
var _dark: Color
var _light: Color
var _silk: Color
var _trim: Color
const AdultSkin = preload("res://adult_skin.gd")
var _adult: AdultSkin
var _rig: Node3D
var _head: Node3D
var _tail: Node3D
var _ribbon: Node3D
var _tip: Node3D
var _crown: Node3D
var _ears: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _hips: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _wings: Array[Node3D] = []
var _material: = StandardMaterial3D.new()
# Godot descarta un sombreador cuando ningún material lo usa. Esta copia mantiene
# listo el translúcido, y evita un tirón cada vez que un rival se desvanece.
static var _faded_shader: StandardMaterial3D
var _surface: = SurfaceTool.new()
var _vertex_offset: = 0
var _phase: = 0.0
var _previous_time: = -1.0

func _joint(parent: Node3D, at: Vector3) -> Node3D:
	var joint: = Node3D.new()
	parent.add_child(joint)
	joint.position = at
	return joint

func _begin() -> void :
	_vertex_offset = 0
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_surface.set_material(_material)

func _finish(parent: Node3D) -> void :
	var model: = MeshInstance3D.new()
	model.mesh = _surface.commit()
	parent.add_child(model)
	_surface.clear()



func _loft(a: Vector3, b: Vector3, width: float, depth: float, profile: Array, 
		colors: Array, slices: int = 12) -> void :
	var axis: = (b - a).normalized()
	var ref: = Vector3.BACK if absf(axis.z) < 0.9 else Vector3.DOWN
	var side: = axis.cross(ref).normalized()
	var out: = side.cross(axis)
	var offset: = _vertex_offset
	var length: = a.distance_to(b)
	for j in profile.size():
		var ring: Vector3 = profile[j]
		var slope: Vector3 = profile[mini(j + 1, profile.size() - 1)] - profile[maxi(j - 1, 0)]
		var center: = a.lerp(b, ring.x) + out * ring.z
		for i in slices:
			var angle: = TAU * i / slices
			var x: = cos(angle)
			var z: = sin(angle)
			var radial: = side * (x / width) + out * (z / depth)
			var normal: = radial * (slope.x * length) - axis * (slope.y + z * slope.z / depth)
			_surface.set_normal(normal.normalized())
			_surface.set_color(colors[mini(j, colors.size() - 1)])
			_surface.add_vertex(center + (side * (x * width) + out * (z * depth)) * ring.y)
		if j > 0:
			for i in slices:
				var p: = offset + i
				var q: = offset + (i + 1) % slices
				_surface.add_index(p - slices)
				_surface.add_index(q - slices)
				_surface.add_index(p)
				_surface.add_index(q - slices)
				_surface.add_index(q)
				_surface.add_index(p)
		offset += slices
	_vertex_offset = offset

func _oval(at: Vector3, radii: Vector3, color: Color, slices: int = 12) -> void :
	var rings: = []
	var count: = slices / 2 + 1
	for j in count + 1:
		var t: = PI * j / count
		rings.append(Vector3(0.5 - cos(t) * 0.5, sin(t), 0))
	var extent: = Vector3.UP * radii.y
	_loft(at - extent, at + extent, radii.x, radii.z, rings, [color], slices)

func _leaf(a: Vector3, b: Vector3, width: float, depth: float, color: Color, 
		end: Color, curve: float = 0.0) -> void :
	_loft(a, b, width, depth, [
		Vector3.ZERO, Vector3(0.16, 0.77, curve * 0.6), Vector3(0.35, 1, curve), 
		Vector3(0.57, 0.89, curve * 0.9), Vector3(0.68, 0.74, curve * 0.7), 
		Vector3(0.85, 0.44, curve * 0.34), Vector3.RIGHT
	], [color, color, color, color, end, end, end])

func build(index: int) -> void :
	_kind = index
	if AdultSkin.MODELS.has(index):
		var skin := AdultSkin.new()
		if skin.mount(index):
			_adult = skin
			add_child(_adult)
		else:
			skin.free()
	_digger = index in [4,5,8,11]
	_flier = index in [0,1,7,9]
	_phase = index * 1.4
	_fur = Color(PALETTES[index][0])
	_dark = Color(PALETTES[index][1])
	_light = Color(PALETTES[index][2])
	_silk = Color(PALETTES[index][3])
	_trim = Color(PALETTES[index][4])
	_material.vertex_color_use_as_albedo = true
	_material.vertex_color_is_srgb = true
	_material.roughness = 0.78
	_material.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	if _faded_shader == null:
		_faded_shader = _material.duplicate()
		_faded_shader.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_HASH
		# Sin esta consulta el sombreador no se crearía hasta usar el material.
		_faded_shader.get_rid()
	_rig = _joint(self, Vector3.UP * 0.56)
	_begin()
	_oval(Vector3(0, 0.27, 0), Vector3(0.358, 0.405, 0.326), _fur, 18)
	_oval(Vector3(0, 0.26, - 0.136), Vector3(0.3, 0.357, 0.236), MILK, 16)
	_oval(Vector3(0, 0.536, 0), Vector3(0.419, 0.145, 0.396), _trim, 18)
	_oval(Vector3(0, 0.576, 0), Vector3(0.44, 0.127, 0.412), _silk, 18)
	_oval(Vector3(0.18, 0.554, 0.35), Vector3(0.143, 0.118, 0.123), _silk)
	_finish(_rig)
	_build_head()
	_build_tail()
	for sign_x in [-1.0, 1.0]:
		_build_side(sign_x)
	_build_adult()
	pose(0.0, 0.0, false, 0.0, 0, false, false)

func _build_head() -> void :
	_head = _joint(_rig, Vector3(0, 0.854, - 0.045))
	_begin()
	_oval(Vector3.ZERO, Vector3(0.541, 0.452, 0.487), _fur, 24)
	_oval(Vector3(0, - 0.076, - 0.206), Vector3(0.492, 0.332, 0.327), MILK, 20)
	for s in [-1.0, 1.0]:
		_oval(Vector3(0.209 * s, 0.02, - 0.478), Vector3(0.071, 0.117, 0.043), INK, 16)
		_oval(Vector3(0.196 * s, 0.067, - 0.512), Vector3(0.026, 0.034, 0.016), Color.WHITE)
		_oval(Vector3(0.32 * s, - 0.106, - 0.445), Vector3(0.068, 0.033, 0.019), Color("ff8e82"))
		_leaf(Vector3(0.36 * s, - 0.17, 0.0), Vector3(0.611 * s, - 0.082, 0.18), 0.103, 0.104, _fur, _light)

		_leaf(Vector3(0.43 * s, - 0.107, 0.11), Vector3(0.26 * s, 0.03, 0.438), 0.044, 0.076, _light, _light, 0.043)
	_oval(Vector3(0, - 0.074, - 0.529), Vector3(0.058, 0.034, 0.029), INK)

	_leaf(Vector3(0, 0.249, - 0.33), Vector3( - 0.097, 0.552, 0.228), 0.147, 0.121, _light, MILK, - 0.102)
	_leaf(Vector3(0, 0.39, 0.148), Vector3(0, 0.048, 0.5), 0.084, 0.062, _light, _light, - 0.041)
	if _kind == 1:
		_leaf(Vector3(0, 0.193, 0.072), Vector3(0.092, 0.821, 0.35), 0.214, 0.157, _fur, _silk, - 0.11)
	elif _kind == 2:
		_leaf(Vector3(0, 0.27, 0.12), Vector3(0, 0.638, 0.632), 0.102, 0.196, _dark, _light, 0.059)
	_finish(_head)
	_crown = _joint(_head, Vector3(0, 0.515, 0))
	_begin()
	# El adorno adulto prolonga el rasgo que ya distingue a la cría.
	for s in [-1.0, 1.0]:
		var base := Vector3(0.09 * s, -0.22, 0)
		match _kind:
			0: # penacho barrido
				for i in 3:
					_leaf(base, Vector3((0.52 - i * 0.18) * s, 0.12 + i * 0.12, 0.56), 0.094, 0.067, _dark, _light)
			1: # melena de fuego
				for i in 3:
					_leaf(Vector3(0.29 * s, -0.61, 0.08), Vector3((0.77 - i * 0.11) * s, -0.56 + i * 0.34, 0.38), 0.16, 0.12, _fur, _silk, -0.07)
			2, 6: # aletas y branquias
				for i in 3:
					_leaf(base, Vector3((0.34 + 0.21 * i) * s, 0.32 - 0.24 * i, 0.37), 0.115, 0.07, _dark, _light if _kind == 2 else _silk)
			3, 9:
				_leaf(base, Vector3(0.45 * s, 0.41, 0.4), 0.12, 0.09, _dark, _silk, 0.16)
				_oval(Vector3(0, -0.2, -0.36), Vector3(0.084, 0.135, 0.06), _silk)
			4, 8, 11: # astas, cuernos y pinzas
				var tip := Vector3([0.63, 0.79, 0.21][[4, 8, 11].find(_kind)] * s, 0.46, 0.12)
				_leaf(base, tip, 0.15 if _kind == 8 else 0.085, 0.09, _dark, _light, 0.12)
				_leaf(base.lerp(tip, 0.42), tip + Vector3(-0.27 * s, -0.09, 0.06), 0.082, 0.066, _dark, _silk)
			5:
				_leaf(base, Vector3(0.22 * s, 0.36, 0.12), 0.096, 0.06, _dark, _silk)
				_oval(Vector3(0.22 * s, 0.36, 0.12), Vector3.ONE * 0.088, _light)
			7:
				_oval(Vector3(0.16 * s, -0.05, 0), Vector3.ONE * 0.22, MILK)
				_oval(Vector3(0, 0.09, 0), Vector3.ONE * 0.21, _light)
			10:
				for i in 3:
					_leaf(base, Vector3((0.1 + 0.21 * i) * s, 0.42 - 0.11 * i, 0.09), 0.145, 0.076, _fur, MILK)
	_finish(_crown)

# Each silhouette stays readable from behind, even at race camera distance.
func _crest(s: float) -> void:
	var root := Vector3.ZERO
	match _kind:
		4: # Branched shoots
			_leaf(root, Vector3(0.15*s, 0.54, 0.12), 0.064, 0.06, _dark, _silk)
			_leaf(Vector3(0.06*s, 0.2, 0.05), Vector3(0.46*s, 0.39, 0.23), 0.106, 0.059, _fur, _light)
		5: # Forked antennae
			var tip := Vector3(0.31*s, 0.49, 0.12)
			_leaf(root, tip, 0.043, 0.044, _dark, _dark)
			_oval(tip, Vector3.ONE*0.088, _silk)
			_leaf(root, Vector3(0.48*s, 0.05, 0.17), 0.1, 0.085, _dark, _light)
		6: # Axolotl gills
			for i in 3:
				_leaf(Vector3(0, -0.17, 0), Vector3((0.42+0.07*(i%2))*s, 0.31-i*0.26, 0.13), 0.085, 0.065, _dark, _light)
		7: # Round cloud ears
			_oval(Vector3(0.14*s, 0.12, 0), Vector3(0.24, 0.23, 0.125), _fur)
			_oval(Vector3(0.14*s, 0.12, -0.063), Vector3(0.18, 0.17, 0.09), _silk)
		8: # Curled horns
			var bend := Vector3(0.36*s, 0.07, 0.08)
			_leaf(Vector3(-0.15*s, 0.03, 0), bend, 0.19, 0.16, _dark, _silk, 0.07)
			_leaf(Vector3(0.24*s, 0.16, 0.08), Vector3(0.23*s, -0.26, -0.22), 0.11, 0.114, _dark, _light, 0.092)
		9: # Broad bat ears
			_leaf(Vector3(0,-0.23,0), Vector3(0.46*s,0.5,0.14), 0.24,0.1,_dark,_light)
			_leaf(Vector3.ZERO, Vector3(0.36*s,0.4,0.01), 0.145,0.064,_silk,_trim)
		10: # Petal fan
			for i in 4:
				var angle := i*0.58
				_leaf(root, Vector3(0.47*s*sin(angle),0.49*cos(angle),0.16),0.138,0.071,_fur,_light)
			_oval(Vector3(0.12*s,0.12,0.17),Vector3.ONE*0.113,_silk)
		11: # Stag beetle pincers
			var bend := Vector3(0.1*s,0.35,0)
			_leaf(root,bend,0.116,0.087,_dark,_dark)
			_leaf(Vector3(0.11*s,0.23,0),Vector3(-0.17*s,0.54,0),0.086,0.075,_dark,_light)
			_leaf(bend,Vector3(-0.12*s,0.31,0),0.048,0.045,_dark,_light)

func _build_side(s: float) -> void :
	var ear: = _joint(_head, Vector3(0.278 * s, 0.241, 0.006))
	_ears.append(ear)
	_begin()
	if _kind >= 4:
		_crest(s)
	else:
		var end: = Vector3(0.332 * s, 0.609, 0.254)
		var width: = 0.156
		if _kind == 1:
			end = Vector3(0.282 * s, 0.418, 0.041)
			width = 0.198
		elif _kind == 2:
			end = Vector3(0.536 * s, 0.181, 0.272)
			_leaf(Vector3(0, - 0.1, 0), Vector3(0.453 * s, - 0.034, 0.261), 0.122, 0.086, _dark, _light)
		elif _kind == 3:
			end = Vector3(0.384 * s, 0.408, 0.2)
			_leaf(Vector3.ZERO, Vector3(0.175 * s, 0.601, 0.247), 0.126, 0.076, _dark, _light)
		_leaf(Vector3(0, - 0.159, 0), end, width, 0.116, _fur, _dark, - 0.047)
		_leaf(Vector3(0, - 0.03, - 0.108), end * 0.81 + Vector3.FORWARD * 0.089, width * 0.59, 0.043, MILK, _silk, - 0.037)
		_leaf(Vector3(0.019 * s, 0.03, 0.079), end * 0.64 + Vector3.BACK * 0.071, width * 0.54, 0.047, _light, MILK, - 0.035)
	_finish(ear)

	var arm: = _joint(_rig, Vector3(0.316 * s, 0.414, 0))
	_arms.append(arm)
	_begin()
	_oval(Vector3(0.074 * s, - 0.166, 0), Vector3(0.123, 0.237, 0.125), _dark)
	_oval(Vector3(0.096 * s, - 0.316, - 0.052), Vector3(0.144, 0.143, 0.152), MILK)
	_oval(Vector3(0.097 * s, - 0.238, - 0.016), Vector3(0.143, 0.072, 0.149), _silk)
	_finish(arm)

	var hip: = _joint(_rig, Vector3(0.177 * s, 0, 0))
	_hips.append(hip)
	_begin()
	_oval(Vector3(0, - 0.106, 0), Vector3(0.157, 0.207, 0.161), _fur)
	_finish(hip)
	var knee: = _joint(hip, Vector3(0, - 0.22, 0))
	_knees.append(knee)
	_begin()
	_oval(Vector3(0, - 0.076, 0), Vector3(0.116, 0.159, 0.124), _dark)
	_oval(Vector3(0, - 0.209, - 0.054), Vector3(0.152, 0.136, 0.207), MILK)
	_oval(Vector3(0, - 0.254, - 0.044), Vector3(0.153, 0.092, 0.203), _dark)
	_oval(Vector3(0, - 0.133, 0), Vector3(0.139, 0.061, 0.14), _silk)
	_finish(knee)

	var wing: = _joint(_rig, Vector3(0.196 * s, 0.432, 0.238))
	_wings.append(wing)
	_begin()
	_build_fan(s)
	_finish(wing)

	# Manoplas juveniles que se abren en garras, rémiges o aletas.
	_begin()
	for i in 3:
		var start := Vector3((0.07 + 0.06*i)*s, -0.29, -0.09)
		if _digger:
			_leaf(start, start + Vector3(0.06*s, -0.26, -0.22+0.04*i), 0.058, 0.065, _dark, MILK)
		elif _flier:
			_leaf(start, start + Vector3((0.29-0.051*i)*s, 0.06*i, 0.43), 0.076, 0.062, _light, MILK)
		else:
			_leaf(start, start + Vector3((0.32-0.073*i)*s, -0.13+0.06*i, 0.38), 0.115, 0.073, _dark, _light)
	if _digger:
		_oval(Vector3(0.095*s, -0.27, -0.08), Vector3(0.215,0.19,0.189), _dark)
		_leaf(Vector3(0.1*s,-0.35,-0.17),Vector3(0.31*s,-0.08,0.12),0.105,0.09,_silk,_light)
	_finish(arm)
	_mature.append(arm.get_child(-1))


func _build_fan(s: float) -> void:
	var base := Vector3.ZERO
	match _kind:
		0, 1: # Nilo despliega plumas en guadaña, Brasa una llamarada ascendente.
			for i in 5:
				var tip := Vector3((1.42-0.13*i)*s, 0.78-0.24*i, 0.39+0.13*i)
				if _kind == 1:
					tip = Vector3((0.79+0.49*sin(i*0.76))*s, 1.24-0.32*i, 0.55)
				_leaf(base, tip, 0.19, 0.099, _dark if _kind == 0 else _fur, MILK if _kind == 0 else _silk, -0.12)
				_leaf(Vector3(0,0,0.12),tip*0.74+Vector3.BACK*0.16,0.125,0.073,_fur,_light,-0.12)
		7: # nubes
			for i in 4:
				var at := Vector3((0.26+0.24*i)*s, 0.11+0.067*i*i, 0.32)
				_oval(at,Vector3(0.31,0.32,0.21),MILK)
				_oval(at+Vector3(0,-0.10,0.12),Vector3(0.26,0.21,0.14),_fur)
		9: # membranas nocturnas
			var elbow := Vector3(0.79*s,0.88,0.27)
			_leaf(base,elbow,0.145,0.124,_dark,_silk)
			for i in 4:
				var tip := Vector3((1.46-0.32*i)*s, 0.52-0.23*i, 0.49)
				_leaf(elbow,tip,0.24,0.063,_dark,_fur)
				_leaf(elbow+Vector3.BACK*0.052,tip,0.034,0.035,_silk,_trim)
		4, 5, 8, 11: # Brote, Chispa, Risco y Cobre
			var at := Vector3(0.24*s,0.01,-0.09)
			_oval(at,Vector3(0.36,0.34,0.38),_dark)
			for i in 3:
				var tip := Vector3((0.92-0.15*i)*s,0.1+0.23*i,0.3)
				match _kind:
					4: _leaf(at,tip,0.17,0.11,_fur,_light,0.14)
					5: _leaf(at,tip,0.096,0.095,_silk,MILK)
					8: _oval(tip*0.68,Vector3(0.245,0.22,0.24),_fur if i%2 else _light,6)
					11: _oval(at+Vector3(0.12*s,-0.11*i,0.14*i),Vector3(0.39,0.18,0.33),_fur if i%2 else _light,8)
		2, 3, 6, 10: # aleta de vela, raya, branquias y loto
			var count := 2 if _kind in [2,3] else 5
			for i in count:
				var tip := Vector3((1.23-0.15*i)*s,0.24-0.28*i,0.9)
				if _kind == 3:
					tip = Vector3((1.4-0.38*i)*s,0.48-0.6*i,0.63)
				if _kind in [6,10]:
					tip = Vector3((1.12-0.09*absf(2-i))*s,0.68-0.28*i,0.49)
				var width := 0.33 if count == 2 else (0.19 if _kind == 10 else 0.096)
				_leaf(base,tip,width,0.105,_dark if _kind != 10 else _fur,_light,0.09)
				_leaf(Vector3(0,0,0.12),tip+Vector3.BACK*0.05,0.034,0.035,_silk,MILK,0.09)


func _build_adult() -> void:
	# La cara cambia de malla al madurar. El hocico y la mirada se alargan.
	_begin()
	_oval(Vector3.ZERO,Vector3(0.535,0.414,0.49),_fur,20)
	_oval(Vector3(0,-0.145,-0.232),Vector3(0.42,0.265,0.36),MILK,18)
	if _flier:
		_leaf(Vector3(0,-0.019,-0.428),Vector3(0,-0.218,-0.793),0.153,0.13,_silk,_trim)
	elif _digger:
		_oval(Vector3(0,-0.117,-0.525),Vector3(0.218,0.153,0.225),_dark)
		_oval(Vector3(0,-0.068,-0.698),Vector3(0.111,0.074,0.076),INK)
	else:
		_oval(Vector3(0,-0.117,-0.473),Vector3(0.275,0.137,0.244),MILK)
		_leaf(Vector3(0,0.27,-0.17),Vector3(0,0.52,0.48),0.096,0.207,_dark,_light)
	for s in [-1.0,1.0]:
		_oval(Vector3(0.221*s,0.017,-0.456),Vector3(0.124,0.093,0.063),Color.WHITE)
		_oval(Vector3(0.201*s,0.013,-0.501),Vector3(0.073,0.088,0.041),INK)
		_oval(Vector3(0.182*s,0.033,-0.538),Vector3.ONE*0.024,MILK,8)
		_leaf(Vector3(0.06*s,0.036,-0.529),Vector3(0.48*s,0.226,-0.276),0.063,0.067,_dark,_light)
		for i in 3:
			_leaf(Vector3(0.31*s,-0.13,0),Vector3((0.61+0.05*i)*s,-0.4+0.22*i,0.28),0.124,0.105,_dark,_light)
	_finish(_head)
	_adult_face = _head.get_child(-1)

	_begin()
	for s in [-1.0,1.0]:
		if _flier:
			for i in 3:
				_leaf(Vector3.ZERO,Vector3((0.22+0.13*i)*s,0.35-0.13*i,1.53-0.22*i),0.143,0.1,_dark,_silk if _kind==1 else _light)
		elif _digger:
			for i in 3:
				_oval(Vector3(0.145*s,0.16+0.12*i,0.23+0.19*i),Vector3(0.218,0.29-0.051*i,0.26),_dark if i%2 else _fur,8)
			_leaf(Vector3(0,0.3,0.51),Vector3(0.21*s,0.56,1.01),0.14,0.13,_dark,_light)
		else:
			_leaf(Vector3(0,0.18,0.59),Vector3(0.65*s,0.41,1.5),0.215,0.096,_dark,_silk,0.135)
	if not _digger and not _flier:
		_leaf(Vector3.ZERO,Vector3(0,0.24,1.18),0.282,0.232,_fur,_light)
		_leaf(Vector3(0,0.19,0.23),Vector3(0,0.9,0.97),0.079,0.28,_dark,_light)
	_finish(_tail)
	_adult_tail = _tail.get_child(-1)


func _build_tail() -> void :
	_tail = _joint(_rig, Vector3(0, 0.103, 0.188))
	_begin()
	if _kind == 2:
		_leaf(Vector3.ZERO, Vector3(0, 0.29, 0.921), 0.17, 0.187, _fur, _dark, 0.078)
		for s in [-1.0, 1.0]:
			_leaf(Vector3(0, 0.213, 0.751), Vector3(0.34 * s, 0.426, 1.06), 0.124, 0.069, _dark, _light)
	elif _kind == 3:
		_oval(Vector3(0, 0.134, 0.319), Vector3(0.237, 0.234, 0.253), MILK, 18)
		_leaf(Vector3(0, 0.121, 0.443), Vector3(0, 0.477, 0.813), 0.19, 0.152, _light, MILK)
	elif _kind == 4 or _kind == 10:
		var count := 3 if _kind == 4 else 5
		for i in count:
			var angle := (float(i)/(count-1)-0.5)*1.8
			_leaf(Vector3.ZERO, Vector3(0.55*sin(angle),0.48*cos(angle),0.72),0.143,0.091,_dark,_light,0.065)
	elif _kind == 5 or _kind == 9:
		var tip := Vector3(0,0.29,0.88)
		_leaf(Vector3.ZERO,tip,0.069,0.065,_dark,_dark,0.108)
		if _kind == 5:
			_oval(tip,Vector3.ONE*0.152,_silk)
		else:
			_leaf(Vector3(0,0.23,0.67),Vector3(0,0.41,1.14),0.2,0.119,_silk,_trim)
	elif _kind == 6:
		_leaf(Vector3.ZERO,Vector3(0,0.3,1.07),0.114,0.297,_fur,_light,0.095)
	elif _kind == 7 or _kind == 8:
		_oval(Vector3(0,0.12,0.32), Vector3.ONE*0.231,_light)
		if _kind == 7:
			for side in [-1,1]:
				_oval(Vector3(0.17*side,0.07,0.38),Vector3.ONE*0.155,MILK)
	elif _kind == 11:
		for side in [-1,1]:
			_oval(Vector3(0.153*side,0.18,0.165),Vector3(0.176,0.317,0.175),_dark)
	else:
		_leaf(Vector3(0, - 0.052, - 0.057), Vector3(0, 0.495, 1.048), 0.221, 0.218, _dark, MILK, 0.137)
		if _kind == 1:
			_leaf(Vector3(0, 0.076, 0.375), Vector3(0.091, 0.751, 1.02), 0.212, 0.163, _fur, _silk, 0.094)
	_finish(_tail)
	_ribbon = _joint(_rig, Vector3(0.187, 0.547, 0.36))
	_begin()
	_leaf(Vector3( - 0.07, 0, 0), Vector3(0.302, 0.034, 0.802), 0.123, 0.042, _silk, _trim, - 0.055)
	_leaf(Vector3.ZERO, Vector3(0.524, - 0.141, 0.522), 0.103, 0.038, _silk, _trim, - 0.029)
	_finish(_ribbon)
	_tip = _joint(_ribbon, Vector3(0.227, 0.035, 0.561))
	_begin()
	_leaf(Vector3( - 0.066, 0, - 0.131), Vector3(0.255, - 0.035, 0.535), 0.105, 0.037, _silk, _trim, 0.053)
	_finish(_tip)

# Dibuja una muestra imperceptible con el material translúcido en el primer
# fotograma, para compilarlo durante la carga y no en el primer adelantamiento.
func warm_up_fade(camera: Camera3D) -> void:
	var sample := MeshInstance3D.new()
	sample.mesh = _tip.get_child(0).mesh
	sample.material_override = _faded_shader
	sample.scale = Vector3.ONE * 0.001
	sample.position = Vector3.FORWARD
	camera.add_child(sample)
	RenderingServer.frame_post_draw.connect(sample.queue_free, CONNECT_ONE_SHOT)


# Brillo uniforme para distinguir al fantasma de un rival desvanecido.
func make_ghost(tint: Color) -> void:
	if _adult:
		_adult.ghost(tint)
	_material.emission_enabled = true
	_material.emission = tint
	_material.emission_energy_multiplier = 0.55


func set_opacity(opacity: float) -> void:
	visible = opacity > 0.0
	if not visible or is_equal_approx(_material.albedo_color.a, opacity):
		return
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_HASH if opacity < 1.0 else BaseMaterial3D.TRANSPARENCY_DISABLED
	_material.albedo_color.a = opacity
	if _adult:
		_adult.fade(opacity)


func pose(time: float, speed: float, airborne: bool, steer: float, stage: int,
		boosting: bool, stunned: bool) -> void :
	var dt: = clampf(time - _previous_time, 0.0, 0.1)
	_previous_time = time
	var run: = clampf(speed / 6.0, 0.0, 1.0)
	var rush: = clampf(speed / 30.0, 0.0, 1.0)
	_phase = fmod(_phase + dt * (10.0 + rush * 11.0), TAU)
	if _adult:
		_adult.visible = stage == 2
		_rig.visible = stage != 2
		if _adult.visible:
			_adult.gait(time, _phase, run, rush, steer, airborne, boosting, stunned)
			return
	var swing: = sin(_phase) * run
	var bounce: = cos(2.0 * _phase) * run
	var tail_swing := sin(_phase - 0.72) * run
	var fabric_swing := sin(_phase - 1.14) * run
	var breath: = sin(time * 3.4 + _kind)
	var lean: = - steer * 0.312
	_rig.position.y = 0.565 + (0.017 * breath) * (1.0 - run) + 0.051 * bounce
	_rig.rotation = Vector3( - 0.286 * rush, - 0.123 * swing, lean)
	if airborne:
		_rig.rotation.x = - 0.105
		_rig.position.y = 0.56
	if stunned:
		_rig.rotation.z += 0.19 * sin(time * 29.0)
		_rig.rotation.x += 0.315
	_head.rotation = Vector3(0.187 * rush + 0.036 * bounce, 0.084 * swing - 0.262 * steer, - 0.052 * swing - 0.23 * lean)
	_tail.rotation = Vector3(0.165 * bounce + 0.097 * breath, 0.46 * tail_swing - 0.55 - 0.286 * steer, 0.081 * tail_swing)
	_ribbon.rotation = Vector3(0.62 * (1.0 - run) + 0.107 * sin(time * 13.0), 0.109 * breath - 0.53 * steer, 0.19 * fabric_swing)
	_tip.rotation.x = 0.289 * sin(time * 14.0 - 1.6) + 0.14 * fabric_swing
	_head.get_child(0).visible = stage < 2
	_tail.get_child(0).visible = stage < 2
	_adult_face.visible = stage == 2
	_adult_tail.visible = stage == 2
	for part in _mature:
		part.visible = stage > 0
	_crown.visible = stage >= 1
	_crown.scale = Vector3(1, 0.74, 1) * (0.66 if stage == 1 else 1.0)
	# Patas más largas y pecho más desarrollado. Mantener el apoyo de los pies.
	var stocky := _kind in [1, 7, 8, 11]
	var leg := 1.0 + stage * (0.105 if stocky else 0.135)
	_rig.scale = Vector3(1.0 + stage * (0.105 if stocky else 0.064), 1.0 + stage * 0.068, 1.0 + stage * 0.057)
	_rig.position.y *= _rig.scale.y * leg
	_head.scale = Vector3.ONE * (1.0 - 0.052 * stage)
	_head.position.y = 0.854 + 0.025 * stage
	_tail.scale = Vector3.ONE * (1.0 + 0.11 * stage)
	_rig.rotation.x -= stage * rush * 0.038
	for i in 2:
		_hips[i].scale.y = leg
		_arms[i].scale = Vector3.ONE * (1.0 + stage * (0.105 if _digger else 0.065))
		_arms[i].position.x = (-1 if i == 0 else 1) * (0.316 + stage * (0.058 if _digger else 0.025))
		_ears[i].scale = Vector3.ONE * (1.0 + 0.085 * stage)
		var s: = -1.0 if i == 0 else 1.0
		var stride: = s * swing
		_ears[i].rotation.x = 0.339 * rush + 0.094 * bounce + 0.055 * sin(time * 4.8 + s)
		_ears[i].rotation.z = - 0.056 * s * breath + 0.19 * steer
		_arms[i].rotation = Vector3( - stride * 1.04 - 0.173 * run, 0, s * (0.168 + 0.153 * run))
		_hips[i].rotation.x = stride * 0.864 + 0.244 * run
		_knees[i].rotation.x = - run * (0.16 + 0.998 * maxf(0.0, cos(_phase) * s))
		if airborne or stunned:
			_arms[i].rotation = Vector3( - 0.51, 0, s * 1.28)
			_hips[i].rotation.x = 0.397 + s * 0.644
			_knees[i].rotation.x = - 0.756
		elif boosting:
			_arms[i].rotation.x = - 0.93 + 0.118 * stride
		_wings[i].visible = stage >= 1
		_wings[i].scale = Vector3.ONE * (0.39 if stage == 1 else (0.79 if _digger else 0.87))
		if stage >= 1:
			_wings[i].rotation = Vector3(0.12, - 0.137 * s, s * (0.226 * sin(11.0 * time) + 0.041 * bounce))

# Aplicar después de pose. La simulación y el desplazamiento del actor son externos.
func pose_travel(mode: String, time: float) -> void:
	if mode.is_empty():
		return
	if _adult and _adult.visible:
		_adult.travel(mode, time)
		return
	var stroke := sin(time * 10.0 + _kind)
	# Alternar batido y planeo sin modificar la altura de simulación.
	var glide := smoothstep(-0.15, 0.72, sin(time * 3.2 + _kind))
	if mode == "air":
		stroke *= 1.0 - 0.9 * glide
	_rig.rotation.x = -0.63 if mode == "air" else -1.14
	if mode in ["air", "water"]:
		_rig.rotation.x += stroke * (0.07 if mode == "air" else 0.15)
	_head.rotation.x = -_rig.rotation.x * 0.79
	_tail.rotation = Vector3(-0.57, stroke * 0.67, 0)
	if mode == "water":
		_rig.rotation.z += stroke * 0.17
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		_hips[i].rotation.x = -0.4 + side * stroke * 0.23
		_knees[i].rotation.x = -0.42
		match mode:
			"air":
				_wings[i].scale.x = _wings[i].scale.y * 1.7
				_knees[i].rotation.x = -0.95
				_wings[i].rotation = Vector3(0.18,-side * 0.26,side * (stroke * 0.65 - 0.14 + glide * 0.23))
				_arms[i].rotation = Vector3(-0.67,0,side * 1.05)
			"dig":
				_arms[i].rotation = Vector3(2.42 + side * 0.92 * stroke,0,0.41 * side)
			"water":
				_wings[i].rotation.x = stroke * 0.42
				_arms[i].rotation = Vector3(0.58 * stroke,0,side * 0.93)
