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

var _plumes := []
var _arc: Node3D
var _shield: Node3D
var _shot: Node3D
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
const Combat = preload("res://world/combat.gd")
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
var _surface: = SurfaceTool.new()
var _vertex_offset: = 0
var _phase: = 0.0
var _previous_time: = -1.0
# Suelas de _build_side en el espacio de la rodilla: centro y radios.
const SOLES := [
	[Vector3(0, -0.209, -0.054), Vector3(0.152, 0.136, 0.207)],
	[Vector3(0, -0.254, -0.044), Vector3(0.153, 0.092, 0.203)],
]
# Estado visual de las transiciones. No interviene en la simulación.
var _dt := 0.0
var _snap := true
var _air := 0.0
var _daze := 0.0
var _boost := 0.0
var _travel := {"air": 0.0, "dig": 0.0, "water": 0.0}
var _turn := Vector2.ZERO # Giro de la cola y su velocidad.
var _landing := Vector2.ZERO # Salto amortiguado y su velocidad.
var _steer := 0.0
var _hover_y := 0.56
# Poses de carrera de action(). Solo dependen del estado visible del corredor.
var _drift := 0.0 # Lado del derrape, de -1 a 1. Positivo hacia la derecha.
var _leap := 0.0
var _vertical := 0.0
var _aloft := false
var _land_age := 1.0
var _land_force := 0.0
var _thrust := 0.0
var _kick_age := 1.0
var _boosted := false
var _last_speed := 0.0
var _surge := 0.0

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
	_rig = _joint(self, Vector3.UP * 0.56)
	_rig.visible = _adult == null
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
	_build_signatures()
	_build_actions()
	pose(0.0, 0.0, false, 0.0, 0, false, false)
	# La primera pose real se adopta sin transición desde la de construcción.
	_previous_time = -1.0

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


# Altura de la suela más baja respecto al origen del cuerpo, con escala y giros.
func _lowest_sole() -> float:
	var low := INF
	for i in 2:
		var leg: Transform3D = Transform3D(_rig.basis, Vector3.ZERO) * _hips[i].transform * _knees[i].transform
		var up := Vector3(leg.basis.x.y, leg.basis.y.y, leg.basis.z.y)
		for sole in SOLES:
			var center: Vector3 = leg * sole[0]
			low = minf(low, center.y - (up * sole[1]).length())
	return low


# Centro de la cabeza en el mundo, para encuadrar el retrato.
func head_position() -> Vector3:
	if _adult:
		var bone: int = _adult.skeleton.find_bone("Skull")
		return _adult.skeleton.global_transform * _adult.skeleton.get_bone_global_pose(bone).origin
	return _head.global_position


func pose(time: float, speed: float, airborne: bool, steer: float, stage: int,
		boosting: bool, stunned: bool) -> void :
	var dt: = clampf(time - _previous_time, 0.0, 0.1)
	_snap = AdultSkin.is_cut(_previous_time, time)
	_dt = dt
	_previous_time = time
	var run: = clampf(speed / 6.0, 0.0, 1.0)
	var rush: = clampf(speed / 30.0, 0.0, 1.0)
	# Paso más corto en las crías. Al frenar no se desliza la animación en vacío.
	var cadence := (1.12 - 0.08 * stage) * (0.89 if _kind in [4, 6, 8, 11] else 1.0)
	_phase = fposmod(_phase + dt * minf(22.5, speed * 0.91) * cadence, TAU)
	_arc.hide()
	_shield.hide()
	_shot.hide()
	_rig.visible = _adult == null
	if _adult:
		_adult.show()
	for k in _plumes.size():
		var pair: Array = _plumes[k]
		var part: Node3D = pair[0]
		# Un ala modelada ocupa el mismo sitio que el abanico auxiliar.
		part.visible = pair[1] == stage and not (_adult and _adult._tables[stage].has("FanL") and _flier)
		if part.visible:
			var side: float = pair[2]
			part.position = pair[3]
			part.rotation.z = side * (0.08 * sin(time*4.5 + _kind) + (0.45 if airborne else 0.09) * sin(_phase * 0.55) * run)
			part.rotation.x = -0.22 * rush + 0.065 * cos(_phase)
			part.rotation.y = -0.3 * steer
	if _adult:
		_adult.set_form(stage, dt, speed > 0.1)
		_adult.gait(time, _phase, run, rush, steer, airborne, boosting, stunned)
		return
	_air = AdultSkin.ramp(_air, airborne, dt, _snap)
	_daze = AdultSkin.ramp(_daze, stunned, dt, _snap)
	_boost = AdultSkin.ramp(_boost, boosting, dt, _snap)
	_steer = steer if _snap else lerpf(_steer, steer, 1.0 - exp(-14.0 * dt))
	_turn = AdultSkin.spring(_turn, steer, dt, _snap)
	_landing = AdultSkin.spring(_landing, 1.0 if airborne else 0.0, dt, _snap)
	var air := smoothstep(0.0, 1.0, _air)
	var daze := smoothstep(0.0, 1.0, _daze)
	var tuck := maxf(air, daze)
	# El rebote del muelle por debajo de cero flexiona las piernas al aterrizar.
	var crouch := clampf(-_landing.x * 3.0, 0.0, 0.4) * (1.0 - air)
	var stride_wave := -cos(_phase + 0.3) * run
	var swing := stride_wave * (1.0 - 0.8 * air)
	var bounce := cos(2.0 * _phase) * run * (1.0 - air)
	var tail_swing := sin(_phase - 0.72) * run * (1.0 - 0.7 * air)
	var fabric_swing := sin(_phase - 1.14) * run
	var breath: = sin(time * 3.4 + _kind)
	var lean: = - _steer * 0.312
	_rig.rotation = Vector3(lerpf(- 0.286 * rush, - 0.105, air) + 0.315 * daze - 0.2 * crouch,
		- 0.123 * swing, lean + 0.19 * daze * sin(time * 29.0))
	_head.rotation = Vector3(0.187 * rush + 0.036 * bounce + 0.2 * crouch,
		0.084 * swing - 0.262 * _steer, - 0.052 * swing - 0.23 * lean)
	# La cola llega tarde al giro, baja al despegar y sube al aterrizar.
	_tail.rotation = Vector3(0.165 * bounce + 0.097 * breath + 0.05 * _landing.y,
		0.62 * tail_swing - 0.55 - 0.286 * _turn.x, 0.081 * tail_swing - 0.025 * _turn.y)
	_ribbon.rotation = Vector3(0.62 * (1.0 - run) + 0.107 * sin(time * 13.0) + 0.04 * _landing.y,
		0.109 * breath - 0.53 * _turn.x, 0.19 * fabric_swing)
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
	_head.scale = Vector3.ONE * (1.0 - 0.052 * stage)
	_head.position.y = 0.854 + 0.025 * stage + 0.009 * (breath - sin(_kind)) * (1.0 - run)
	_tail.scale = Vector3.ONE * (1.0 + 0.11 * stage)
	_rig.rotation.x -= stage * rush * 0.038 * (1.0 - air)
	for i in 2:
		_hips[i].scale.y = leg
		_arms[i].scale = Vector3.ONE * (1.0 + stage * (0.105 if _digger else 0.065))
		_arms[i].position.x = (-1 if i == 0 else 1) * (0.316 + stage * (0.058 if _digger else 0.025))
		_ears[i].scale = Vector3.ONE * (1.0 + 0.085 * stage)
		var s: = -1.0 if i == 0 else 1.0
		var stride: = s * stride_wave
		_ears[i].rotation.x = 0.339 * rush + 0.094 * bounce + 0.055 * sin(time * 4.8 + s) - 0.03 * _landing.y
		_ears[i].rotation.z = - 0.056 * s * breath + 0.19 * _turn.x
		# La pata que avanza se recoge. La que empuja mantiene la planta horizontal.
		var leg_pose := AdultSkin.step_pose(_phase, s) * run
		var hip := leg_pose.x * (0.92 if stocky else 1.06) + 0.23 * rush + 0.55 * crouch
		var knee := -leg_pose.y - crouch
		# Los tres ejes, para no arrastrar la apertura de un gesto anterior.
		_hips[i].rotation = Vector3(lerpf(hip, 0.397 + s * 0.644, tuck), 0.0, 0.0)
		_knees[i].rotation = Vector3(lerpf(knee, -0.756, tuck), 0.0, 0.0)
		var arm := Vector3(-stride * 1.21 - 0.173 * run, 0.24 * stride, s * (0.168 + 0.153 * run))
		arm.x = lerpf(arm.x, - 0.93 + 0.118 * stride, smoothstep(0.0, 1.0, _boost))
		_arms[i].rotation = arm.lerp(Vector3( - 0.51, 0, s * 1.28), tuck)
		_wings[i].visible = stage >= 1
		_wings[i].scale = Vector3.ONE * (0.39 if stage == 1 else (0.79 if _digger else 0.87))
		# Plegar al correr, extender en el salto.
		_wings[i].rotation = Vector3(0.12, - s * (0.137 + 0.3 * rush * (1.0 - air)),
			s * (0.09 * sin(5.0 * time) + 0.041 * bounce + 0.14 * air + 0.035 * _landing.y))
	_hover_y = 0.56 * _rig.scale.y * leg
	# Apoyar la suela más baja. La fase aérea coincide con la zancada abierta.
	var hop := 0.045 * run * AdultSkin.suspension(_phase) * _rig.scale.y
	_rig.position.z = 0.0
	_rig.position.y = lerpf(hop - _lowest_sole(), _hover_y, air)


# Aplicar después de pose, también con el modo vacío para completar la salida.
# La simulación y el desplazamiento del actor son externos.
func pose_travel(mode: String, time: float) -> void:
	# Las plumas exteriores también se mueven en los modelos sin huesos de ala.
	var flight: float = _adult._travel.air if _adult else _travel.air
	var stroke := AdultSkin.flap(time * 10.0) * (1.0 - AdultSkin.glide(time))
	for pair in _plumes:
		var part: Node3D = pair[0]
		if part.visible:
			var side: float = pair[2]
			part.rotation.z = lerpf(part.rotation.z, side * (0.13 + 0.93 * stroke), flight)
			part.rotation.y += side * flight * 0.26 * cos(time * 10.0)
	if _adult:
		_adult.travel(mode, time)
		return
	for key: String in _travel:
		_travel[key] = AdultSkin.ramp(_travel[key], key == mode, _dt, _snap)
		if _travel[key] > 0.0:
			_blend_travel(key, time, smoothstep(0.0, 1.0, _travel[key]))


func _blend_travel(mode: String, time: float, weight: float) -> void:
	var beat := time * 10.0 + _kind
	var stroke := sin(beat)
	# Alternar batido y planeo sin modificar la altura de simulación.
	var glide := 0.0
	var body := Vector3(-1.14, _rig.rotation.y, _rig.rotation.z)
	var height := _hover_y
	match mode:
		"air":
			glide = AdultSkin.glide(time, _kind)
			stroke = AdultSkin.flap(beat) * (1.0 - 0.94 * glide)
			body.x = -0.63 + 0.07 * stroke
			body.z = -0.5 * _steer + 0.05 * glide * sin(time * 1.7 + _kind)
			# El cuerpo sube cuando las alas empujan hacia abajo.
			height -= 0.035 * stroke
		"water":
			# Cargar el canto interior de la ola y balancearse sobre él.
			body.x += 0.09 * stroke
			body.z = -0.62 * _steer + 0.11 * sin(time * 5.0 + _kind)
			height += 0.03 * sin(time * 5.0 + _kind + 0.8)
	_rig.rotation = _rig.rotation.lerp(body, weight)
	_rig.position.y = lerpf(_rig.position.y, height, weight)
	_head.rotation.x = lerpf(_head.rotation.x, -body.x * 0.79, weight)
	_head.rotation.z = lerpf(_head.rotation.z, -body.z * 0.45, weight)
	var tail := Vector3(-0.57 + 0.05 * _landing.y, sin(beat - 0.9) * 0.67 - 0.4 * _turn.x, -0.03 * _turn.y)
	if mode == "air":
		tail.y = sin(beat * 0.5 - 0.9) * lerpf(0.3, 0.12, glide) - 0.4 * _turn.x
		tail.x -= 0.1 * stroke
	_tail.rotation = _tail.rotation.lerp(tail, weight)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var wing := _wings[i].rotation
		var arm := _arms[i].rotation
		var knee := -0.42
		match mode:
			"air":
				knee = -0.95
				_wings[i].scale.x *= lerpf(1.0, 1.7, weight)
				# Recoger la punta al subir. Durante el planeo quedan abiertas.
				var rising := maxf(0.0, cos(beat)) * (1.0 - glide)
				wing = Vector3(0.18 - 0.16 * cos(beat) * (1.0 - glide),
					-side * (0.26 - 0.14 * glide + 0.24 * rising),
					side * (stroke * 0.72 - 0.14 + glide * 0.27))
				arm = Vector3(-0.67, 0, side * 1.05)
			"dig":
				arm = Vector3(2.42 + side * 0.92 * stroke, 0, 0.41 * side)
			"water":
				wing.x = 0.42 * sin(beat - 0.5)
				wing.z += side * 0.12 - 0.2 * _steer
				# Un brazo roza el agua y el otro equilibra.
				arm = Vector3(0.24 * stroke - 0.2, 0, side * (0.93 - 0.3 * side * _steer))
		_wings[i].rotation = _wings[i].rotation.lerp(wing, weight)
		_arms[i].rotation = _arms[i].rotation.lerp(arm, weight)
		_hips[i].rotation.x = lerpf(_hips[i].rotation.x,
			-0.4 + side * stroke * (0.08 if mode == "air" else 0.23), weight)
		_knees[i].rotation.x = lerpf(_knees[i].rotation.x, knee, weight)

# Apéndices articulados sobre el dorso. Cada familia cambia de perfil y de
# número de piezas al evolucionar, con o sin los modelos locales.
func _build_signatures() -> void:
	for age in 3:
		for side in [-1.0, 1.0]:
			var h: float = [0.86, 1.12, 1.42][age]
			var pivot := _joint(self, Vector3(side * (0.19 + age * 0.073), h, 0.21 + age * 0.065))
			_plumes.append([pivot,age,side,pivot.position])
			var s := float(side)
			var n := age + 1
			_begin()
			match _kind:
				0: # Nilo: plumas largas de albatros.
					for j in n+1:
						_leaf(Vector3.ZERO,Vector3(s*(0.39+age*0.52-j*0.105),0.28+0.21*age-j*0.2,0.27+j*0.19),0.16,0.065,_fur,_light,0.1)
				1: # Brasa: lenguas de fuego con corazón dorado.
					for j in n:
						var tip := Vector3(s*(0.23+j*0.26),0.5+age*0.46-j*0.23,0.3+j*0.09)
						_leaf(Vector3.ZERO,tip,0.19,0.13,_dark,_fur,0.11)
						_leaf(Vector3(0,0,0.1),tip*0.77+Vector3.BACK*0.09,0.11,0.075,_light,_silk)
				2: # Cala: aletas de manta, con dos cintas en la madurez.
					_leaf(Vector3.ZERO,Vector3(s*(0.46+age*0.5),0.25,0.38+age*0.14),0.28,0.09,_fur,_light,-0.16)
					for j in age:
						_leaf(Vector3.ZERO,Vector3(s*(0.4+j*0.36),-0.21-j*0.2,1.08+age*0.22),0.095,0.065,_light,_silk,0.22)
				3: # Ocaso: astas de luna con perlas.
					var end := Vector3(s*(0.26+age*0.26),0.41+age*0.48,0.28)
					_leaf(Vector3.ZERO,end,0.115,0.095,_dark,_silk,-0.08)
					_oval(end,Vector3.ONE*0.112,_silk)
					for j in age:
						_leaf(end*(0.36+0.24*j),end*(0.45+0.24*j)+Vector3(0.35*s,0.29,0),0.09,0.07,_fur,_light)
				4: # Brote: trébol que se abre en una copa de hojas.
					for j in n+age:
						var a := j*0.48
						_leaf(Vector3.ZERO,Vector3(s*(0.34+age*0.37)*sin(a+0.35), (0.56+age*0.34)*cos(a),0.28+j*0.09),0.215,0.07,_dark,_light,0.1)
				5: # Chispa: antenas en zigzag.
					var elbow := Vector3(s*0.62,0.2,0.12)
					_leaf(Vector3.ZERO,elbow,0.155,0.1,_trim,_silk)
					for j in age:
						var corner := elbow+Vector3(-s*0.24,0.18,0.06)
						_leaf(elbow,corner,0.11,0.07,_silk,_light)
						elbow = corner+Vector3(s*0.56,0.42,0.14)
						_leaf(corner,elbow,0.15,0.065,_fur,_silk)
					_oval(elbow,Vector3.ONE*0.095,_light)
				6: # Coral: ramas de arrecife.
					for j in n:
						var b := Vector3(s*(0.25+j*0.3),0.44+age*0.325-j*0.24,0.28)
						_leaf(Vector3.ZERO,b,0.13,0.105,_dark,_fur)
						_oval(b,Vector3(0.125,0.19,0.12),_light)
						_leaf(b*0.55,b+Vector3(s*0.21,-0.09,0.015),0.082,0.075,_fur,_silk)
				7: # Nube: alas redondeadas, en capas.
					for j in n+1:
						_oval(Vector3(s*(0.22+j*0.26),0.21+0.24*age-0.115*j,0.19+0.10*j),Vector3(0.31,0.34-j*0.041,0.21),_light if j%2 else _fur)
				8: # Risco: placas de basalto facetadas.
					for j in n:
						_loft(Vector3(0,-0.3,0.04),Vector3(s*(0.42+j*0.38),0.5+age*0.35-j*0.31,0.21+0.14*j),0.27,0.22,[Vector3.ZERO,Vector3(0.45,1,0),Vector3(0.8,0.82,0),Vector3.RIGHT],[_dark,_fur,_trim,_silk],5)
				9: # Sombra: alas festoneadas de murciélago.
					for j in n+1:
						_leaf(Vector3.ZERO,Vector3(s*(0.45+0.62*age-j*0.27),0.13+0.38*age-j*0.26,0.37+j*0.21),0.24,0.085,_dark,_silk,0.32)
				10: # Loto: flor radial, pétalos bicolores.
					for j in 2*n:
						var a := 0.14 + (j+0.3)*2.65/(2*n)
						_leaf(Vector3.ZERO,Vector3(s*sin(a),cos(a),0.55)*(0.47+age*0.31),0.2,0.075,_trim if j%2 else _fur,_light,-0.12)
				11: # Cobre: bobinas con dos púas conductoras.
					for j in n:
						_oval(Vector3(s*(0.29+0.18*j),j*0.22,0.2),Vector3(0.34,0.15,0.3),_fur if j%2 else _dark)
					_leaf(Vector3(s*0.3,0,0.2),Vector3(s*(0.44+0.29*age),0.52+age*0.37,0.31),0.12,0.11,_trim,_silk)
			_finish(pivot)


func _energy(parent: Node3D, radius: float, color: Color, ring := false) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	if ring:
		var hoop := TorusMesh.new()
		hoop.inner_radius = radius * 0.945
		hoop.outer_radius = radius
		hoop.rings = 32
		hoop.ring_segments = 5
		mesh.mesh = hoop
	else:
		var core := SphereMesh.new()
		core.radius = radius
		core.height = radius*2
		core.radial_segments = 20
		core.rings = 10
		mesh.mesh = core
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	if color.a < 1:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)
	return mesh


func _build_actions() -> void:
	_arc = _joint(self, Vector3.UP*2.35)
	_energy(_arc,0.75,Color("fff9bc"))
	# Filamentos quebrados que giran con el núcleo.
	_begin()
	for k in 6:
		var spin := Basis.from_euler(Vector3(k*0.41, k*TAU/6, k*0.83))
		var last := spin*Vector3(0.0,0.5,0.0)
		for point in [Vector3(0.36,1.14,0.11),Vector3(-0.02,1.17,0.21),Vector3(0.52,1.62,0.03)]:
			var end: Vector3 = spin * point
			_loft(last,end,0.066,0.046,[Vector3.ZERO,Vector3(0.25,1,0),Vector3(0.8,0.75,0),Vector3.RIGHT],[_silk,MILK,_light,_trim],5)
			last = end
	_finish(_arc)
	_energy(_arc,0.92,Color(1,0.77,0.08,0.43))
	for k in 4:
		_energy(_arc,1.02+k*0.09,Color("51fcff") if k%2 else Color("ffed51"),true).rotation = Vector3(0.8+k,0.5*k,k)
	_shield = _joint(self,Vector3.UP*1.25)
	_energy(_shield,1.85,Color(0.2,0.95,1.0,0.20))
	for k in 3:
		_energy(_shield,1.86,Color("72faff"),true).rotation.z = PI*k/3
	_shot = _joint(self, Vector3.ZERO)
	_energy(_shot,0.27,Color("fff6db"))
	_energy(_shot,0.46,Color(_silk,0.45))
	_energy(_shot,0.58,_silk,true).rotation.x = PI/2


func action(r: Dictionary, time: float) -> void:
	_track_motion(r)
	_arc.visible = r.mode == "wire"
	if _arc.visible:
		_rig.hide()
		if _adult:
			_adult.hide()
		for part in _plumes:
			part[0].hide()
		_arc.rotation = Vector3(time*5.0,time*9.0,time*3.0)
		_arc.scale = Vector3.ONE*(1.0+0.085*sin(time*34.0))
	_shield.visible = r.parry > 0.0
	if _shield.visible:
		_shield.rotation.y = time*7.0
		_shield.scale = Vector3.ONE*(0.68+0.46*sin(PI*r.parry/0.6))
	_shot.hide()
	if _arc.visible:
		return
	_pose_motion(r, time)
	var style: int = Combat.STYLE[_kind]
	var delay: float = Combat.WINDUP[style]
	var elapsed: float = delay + Combat.RECOVERY - r.cast
	var wind := smoothstep(0.0, 0.44, elapsed / delay) * (1.0 - smoothstep(0.45, 0.94, elapsed / delay))
	var hit := smoothstep(0.44, 0.96, elapsed / delay) * (1.0 - smoothstep(0.0, Combat.RECOVERY, elapsed - delay))
	var brace := sin(PI * r.parry / 0.6)
	var recoil := 0.0 if r.blow.is_empty() else sin(PI * clampf(r.blow.age / 17.0, 0.0, 1.0))
	if wind + hit + brace + recoil < 0.001:
		return
	var body: Node3D = _adult if _adult else _rig
	var previous := body.transform
	var lift := 0.0
	var twist := 0.0
	var pitch := 0.0
	var weight := clampf(wind + hit, 0.0, 1.0)
	# Ejes del modelo procedural. Los GLB miran hacia el lado opuesto.
	if weight > 0.0:
		match style:
			Combat.SHOT:
				_shot.visible = elapsed < delay
				_shot.position = Vector3(0, 1.3 + wind * 0.25, -1.12 - hit * 0.64)
				_shot.scale = Vector3.ONE * (0.2 + wind * 0.85 + hit * 0.36)
				_shot.rotation.y = time * 12.0
				pitch = 0.17 * wind - 0.24 * hit
				twist = 0.34 * wind - 0.21 * hit
				for side in [-1, 1]:
					_limb("Arm", side, weight, 0.84 + 0.77 * hit, side * (0.17 + 0.41 * hit), side * (0.87 - 0.6 * hit))
			Combat.RAM:
				pitch = 0.18 * wind - 0.44 * hit
				twist = -0.55 * wind + 0.53 * hit
				_limb("Arm", -1, weight, -0.86 + 2.51 * hit, 0.2, -0.4)
				_limb("Arm", 1, weight, 1.18 - 2.15 * hit, 0.0, 0.64)
				body.position.z += 0.2 * wind - 0.43 * hit
			Combat.KICK:
				# Recoger la pierna, girar sobre el apoyo y extender en el impacto.
				var spin := smoothstep(0.08, delay + 0.23, elapsed)
				twist = TAU * spin
				pitch = 0.22 * hit
				lift = 0.24 * hit
				_limb("Haunch", 1, weight, 1.09 + hit * 0.56, -0.3, 0.75 * hit)
				_limb("Shin", 1, weight, -1.49 + 1.42 * hit, 0.0, 0.0)
				_limb("Arm", -1, weight, -0.58, 0.0, -1.16)
				_limb("Arm", 1, weight, 0.72, 0.0, 0.84)
	if brace > 0.0:
		for side in [-1, 1]:
			_limb("Arm", side, brace, 1.55, side * 0.64, -side * 0.34)
			_limb("Haunch", side, brace, 0.68, 0.0, side * 0.26)
			_limb("Shin", side, brace, -1.15, 0.0, 0.0)
	if recoil > 0.0:
		for side in [-1, 1]:
			_limb("Arm", side, recoil, -0.44, 0.0, side * 1.31)
	body.rotation.x += pitch - 0.24 * brace + 0.35 * recoil
	body.rotation.y += twist - 0.32 * recoil
	body.rotation.z += 0.25 * recoil
	if _adult:
		_adult._mix("Skull", maxf(weight, recoil), pitch * 0.84 + 0.34 * recoil)
		_adult._mix("Rudder", weight, 0.15, -0.78 * sin(twist))
	else:
		_head.rotation.x -= pitch * 0.84 + 0.34 * recoil
		_tail.rotation.y -= 0.78 * sin(twist)
	if not r.airborne and r.mode == "" and Combat.Map.zone(r.pos) == Combat.Map.LAND:
		var sole := _adult._lowest_sole() if _adult else _lowest_sole()
		body.position.y = lerpf(body.position.y, lift - sole, maxf(weight, maxf(brace, recoil)))
	_carry_plumes(previous, 0.42 * wind - 0.56 * hit)


# Las plumas exteriores acompañan al cuerpo y se abren con el gesto.
func _carry_plumes(previous: Transform3D, spread: float) -> void:
	var body: Node3D = _adult if _adult else _rig
	for pair in _plumes:
		if pair[0].visible:
			pair[0].transform = body.transform * previous.affine_inverse() * pair[0].transform
			pair[0].rotation.z += pair[2] * spread


# Pulso de entrada rápida y salida suave, en segundos.
static func _pulse(age: float, attack: float, length: float) -> float:
	return smoothstep(0.0, attack, age) * (1.0 - smoothstep(attack, length, age))


# Pesos continuos de cada gesto. Un corte de tiempo adopta el estado sin mezcla.
func _track_motion(r: Dictionary) -> void:
	var free: bool = r.mode == ""
	var aloft: bool = free and r.airborne
	var side: float = signf(r.get("drift", 0.0)) if free and not r.airborne else 0.0
	var boosted: bool = r.boost > 0.0 and free
	if _snap:
		_drift = side
		_vertical = r.vertical
		_land_age = 1.0
		_kick_age = 1.0
		_surge = 0.0
	else:
		_drift = move_toward(_drift, side, _dt / 0.18)
		if aloft:
			_vertical = lerpf(_vertical, r.vertical, 1.0 - exp(-16.0 * _dt)) if _aloft else float(r.vertical)
		_land_age = minf(1.0, _land_age + _dt)
		_kick_age = minf(1.0, _kick_age + _dt)
		if _aloft and free and not r.airborne:
			_land_age = 0.0
			_land_force = clampf(r.get("impact", 0.0) / 13.0, 0.0, 1.0)
		if boosted and not _boosted and _kick_age > 0.45:
			_kick_age = 0.0
		if _dt > 0.0:
			# Aceleración filtrada. La simulación y la imagen no van al mismo paso.
			var pull := clampf((r.speed - _last_speed) / _dt / 16.0, 0.0, 1.0)
			_surge = lerpf(_surge, pull, 1.0 - exp(-7.0 * _dt))
	_leap = AdultSkin.ramp(_leap, aloft, _dt * 1.25, _snap)
	_thrust = AdultSkin.ramp(_thrust, boosted, _dt, _snap)
	_aloft = aloft
	_boosted = boosted
	_last_speed = r.speed


# Derrape, salto, aterrizaje y propulsión sobre la zancada.
func _pose_motion(r: Dictionary, time: float) -> void:
	var travels: Dictionary = _adult._travel if _adult else _travel
	var free: float = 1.0 - smoothstep(0.0, 1.0, maxf(travels.air, maxf(travels.dig, travels.water)))
	free *= 1.0 - smoothstep(0.0, 1.0, _adult._daze if _adult else _daze)
	var leap := smoothstep(0.0, 1.0, _leap) * free
	var ground := free * (1.0 - leap)
	var drift := smoothstep(0.0, 1.0, absf(_drift)) * ground
	var land := _pulse(_land_age, 0.09, 0.42) * _land_force * free
	var thrust := smoothstep(0.0, 1.0, _thrust) * ground * (1.0 - drift)
	var kick := _pulse(_kick_age, 0.10, 0.45) * ground * (1.0 - drift)
	var surge := _surge * ground * (1.0 - drift)
	var total := maxf(maxf(leap, drift), maxf(land, maxf(thrust, maxf(kick, surge))))
	if total < 0.001:
		return
	var body: Node3D = _adult if _adult else _rig
	var previous := body.transform
	var sole := _adult._lowest_sole() if _adult else _lowest_sole()
	var tilt := Vector3.ZERO
	var nod := Vector3.ZERO
	var wag := Vector3.ZERO
	var spread := 0.0
	if drift > 0.0:
		# Cadera baja, pierna interior estirada hacia la curva y brazo contrario en alto.
		var inner := 1 if _drift > 0.0 else -1
		var charge := clampf(r.get("slide", 0.0) / 1.6, 0.0, 1.0)
		var shake := 0.03 * charge * sin(time * 38.0)
		_limb("Haunch", inner, drift, 0.62, 0.0, inner * (0.98 + 0.12 * charge))
		_limb("Shin", inner, drift, -0.06, 0.0, 0.0)
		_limb("Haunch", -inner, drift, 1.02 + 0.10 * charge, 0.0, -inner * 0.16)
		_limb("Shin", -inner, drift, -1.62 - 0.12 * charge, 0.0, 0.0)
		_arm(inner, drift, -0.55, 0.95 + shake)
		_arm(-inner, drift, 0.30, 2.15 + shake)
		tilt += Vector3(-0.16, 0.0, -inner * (0.24 + 0.10 * charge)) * drift
		nod += Vector3(0.12, -inner * 0.36, inner * 0.20) * drift
		wag += Vector3(0.10, inner * 0.55, 0.0) * drift
		spread += 0.30 * drift
	if leap > 0.0:
		# Estirar al despegar, recoger en lo alto y buscar el suelo al caer.
		var rise := smoothstep(2.5, 9.5, _vertical)
		var fall := smoothstep(1.0, 11.0, -_vertical)
		var tuck := 1.0 - rise - fall
		for side: int in [-1, 1]:
			# Una rodilla tira hacia arriba y la otra pierna termina de empujar.
			var lead := float(side > 0)
			_limb("Haunch", side, leap, rise * lerpf(-0.62, 1.18, lead) + tuck * 1.52 + fall * lerpf(0.30, 0.62, lead),
				0.0, side * (0.05 + 0.14 * tuck + 0.16 * fall))
			_limb("Shin", side, leap, -rise * lerpf(0.10, 1.35, lead) - tuck * 2.02 - fall * 0.24, 0.0, 0.0)
			_arm(side, leap, rise * lerpf(1.45, -0.75, lead) + tuck * 0.70 - fall * 0.25,
				rise * 0.42 + tuck * 0.72 + fall * 2.05)
		tilt.x += (-0.20 * rise - 0.26 * tuck + 0.16 * fall) * leap
		nod.x += (0.24 * rise + 0.02 * tuck - 0.34 * fall) * leap
		wag.x += (-0.30 * rise + 0.34 * fall) * leap
		spread += (0.10 * rise + 0.22 * tuck + 0.62 * fall) * leap
	if thrust + kick + surge > 0.0:
		# Los brazos quedan atrás. El primer empujón estira una pierna entera.
		var sweep := clampf(maxf(thrust, kick) + 0.25 * surge, 0.0, 1.0)
		for side: int in [-1, 1]:
			_arm(side, sweep * 0.88, -1.12 + 0.07 * sin(time * 21.0 + side), 0.48)
		_limb("Haunch", 1, kick * 0.9, 1.32, 0.0, 0.0)
		_limb("Shin", 1, kick * 0.9, -1.40, 0.0, 0.0)
		_limb("Haunch", -1, kick * 0.9, -0.82, 0.0, 0.0)
		_limb("Shin", -1, kick * 0.9, -0.08, 0.0, 0.0)
		var push := -0.15 * thrust - 0.17 * kick - 0.13 * surge
		tilt.x += push
		nod.x -= push * 0.85
		wag.x += 0.22 * sweep
		spread -= 0.16 * sweep
	if land > 0.0:
		# Encajar el golpe con las rodillas y abrir los brazos.
		for side: int in [-1, 1]:
			_limb("Haunch", side, land * 0.92, 1.22, 0.0, side * 0.34)
			_limb("Shin", side, land * 0.92, -1.88, 0.0, 0.0)
			_arm(side, land * 0.92, -0.42, 1.28)
		tilt.x -= 0.27 * land
		nod.x += 0.20 * land
		wag.x -= 0.35 * land
		spread += 0.34 * land
	body.rotation += tilt
	if _adult:
		_adult.nudge("Skull", nod)
		_adult.nudge("Rudder", wag)
		for side: int in [-1, 1]:
			_adult.nudge("Fan" + ("L" if side > 0 else "R"), Vector3(0, 0, side * spread * 0.7))
	else:
		_head.rotation += nod
		_tail.rotation += wag
		for i in 2:
			_wings[i].rotation.z += (-1.0 if i == 0 else 1.0) * spread * 0.7
			_ears[i].rotation.x += 0.45 * wag.x
	# Conservar el apoyo de la zancada con las piernas nuevas y no atravesar el suelo.
	var planted := _adult._lowest_sole() if _adult else _lowest_sole()
	var air := smoothstep(0.0, 1.0, _adult._air if _adult else _air)
	body.position.y += (sole - planted) * (1.0 - air) * free
	body.position.y = lerpf(body.position.y, maxf(body.position.y, -planted), total)
	_carry_plumes(previous, spread * 0.55)


# Brazo con la misma lectura en ambas familias: 0 cuelga y PI apunta arriba.
# En los GLB el reposo ya está abierto y cambia con la edad.
func _arm(side: int, weight: float, pitch: float, lift: float) -> void:
	var rest: float = AdultSkin.ARM_REST[_adult.form] if _adult else 0.0
	_limb("Arm", side, weight, pitch, 0.0, side * (lift - rest))


func _limb(part: String, side: int, weight: float, pitch: float, yaw: float, roll: float) -> void:
	if _adult:
		_adult._mix(part + ("L" if side > 0 else "R"), weight, -pitch, yaw, -roll)
	else:
		var idx := int(side > 0)
		var joint: Node3D = _arms[idx] if part == "Arm" else (_hips[idx] if part == "Haunch" else _knees[idx])
		joint.quaternion = joint.quaternion.slerp(Quaternion.from_euler(Vector3(pitch, yaw, roll)), weight)
