extends Node3D

# The rig faces -Z. All dimensions are in metres, with the root at the soles.
const INK := Color("291637")
const IVORY := Color("fff7dd")
const KETCHUP := Color("e83532")
const FRANK := Color("f04b35")
const BUN := Color("ec862c")
const TOAST := Color("a44322")
const CRUMB := Color("ffca68")
const MUSTARD := Color("ffcc15")
const INDIGO := Color("39228d")
const VIOLET := Color("7240ee")
const MINT := Color("18dbc5")
const MAGIC := [Color("ff6134"), Color("ffb736"), Color("41defc"), Color("fff23c"), Color("b7ffff"), Color("98f23d")]

var squash := 0.0
var hurt := 0.0
var _menu: bool
var _accent: Color
var _time := 0.0
var _step := 0.0
var _stride := 0.0
var _duck := 0.0
var _down := 0.0
var _reach := 0.0
var _materials := {}
var _trunk: Node3D
var _hat: Node3D
var _arms: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _eyes: Array[Node3D] = []
var _wand: Node3D
var _star: Node3D
var _jewel: MeshInstance3D
var _tail: Node3D

func _pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var joint := Node3D.new()
	parent.add_child(joint)
	joint.position = pos
	return joint

func _paint(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 0.53
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 0.2
		if _menu and color in [IVORY, FRANK, Color("ff8353"), Color("ff9282")]:
			mat.disable_receive_shadows = true
		_materials[color] = mat
	return _materials[color]

func _part(parent: Node3D, mesh: Mesh, pos: Vector3, color: Color) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = _paint(color)
	parent.add_child(piece)
	piece.position = pos
	return piece

func _oval(parent: Node3D, pos: Vector3, radii: Vector3, color: Color) -> MeshInstance3D:
	var ball := SphereMesh.new()
	ball.radial_segments = 16
	ball.rings = 9
	var part := _part(parent, ball, pos, color)
	part.scale = radii * 2
	return part

func _rod(parent: Node3D, a: Vector3, b: Vector3, radius: float, color: Color, top := -1.0) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 12
	mesh.top_radius = radius if top < 0 else top
	mesh.bottom_radius = radius
	mesh.height = a.distance_to(b)
	var part := _part(parent, mesh, (a + b) * 0.5, color)
	part.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
	return part

func _stroke(parent: Node3D, points: PackedVector3Array, radius: float, color: Color) -> void:
	# Smooth continuous tube for icing, facial details and gold trim.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var normal := Vector3.BACK
	for i in points.size():
		var tangent := (points[mini(i+1,points.size()-1)] - points[maxi(i-1,0)]).normalized()
		normal = normal.slide(tangent).normalized()
		var side := tangent.cross(normal)
		for j in 8:
			var angle := TAU * j / 8.0
			var n := normal * cos(angle) + side * sin(angle)
			surface.set_normal(n)
			surface.add_vertex(points[i] + n * radius)
			if i > 0:
				var a := (i-1)*8+j
				var b := (i-1)*8+(j+1)%8
				for v in [a,a+8,b,b,a+8,b+8]:
					surface.add_index(v)
	_part(parent, surface.commit(), Vector3.ZERO, color)

func _badge(parent: Node3D, pos: Vector3, radius: float, color: Color) -> Node3D:
	# Raised five-point star, with a faceted front and back.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face in [-1,1]:
		for i in 10:
			surface.add_vertex(Vector3(0,0,face * radius * 0.31))
			for j in [i, i + face]:
				var a: float = j * TAU / 10.0
				surface.add_vertex(Vector3(sin(a), cos(a), 0) * radius * (1 if j%2 == 0 else 0.48))
	surface.generate_normals()
	return _part(parent, surface.commit(), pos, color)

func build(accent: Color, menu: bool) -> void:
	_menu = menu
	_accent = accent
	if menu:
		# Stage the enlarged model a little farther up the plaza so both
		# boots clear the bottom of the menu camera's frame.
		position = Vector3(0.53, 0, -1.78)
		scale = Vector3.ONE * 2.81
	_trunk = _pivot(self, Vector3.ZERO)
	# Seared casing between two golden rolls, with a pale split and sesame.
	_oval(_trunk, Vector3(0,1.04,0.10), Vector3(0.49,0.65,0.30), TOAST)
	_oval(_trunk, Vector3(0,1.17,-0.095), Vector3(0.362,0.83,0.345), FRANK)
	for side in [-1,1]:
		var bread := _pivot(_trunk, Vector3(side*0.317,1.01,0))
		bread.rotation.z = -side*0.084
		_oval(bread, Vector3.ZERO, Vector3(0.238,0.642,0.354), BUN)
		_oval(bread, Vector3(-side*0.037,0,-0.074), Vector3(0.201,0.605,0.335), CRUMB)
		_oval(bread, Vector3(0,0,0.089), Vector3(0.217,0.58,0.29), Color("f99f39"))
		for i in 6:
			var t: float = i*1.83 + side
			var y := -0.37 + i*0.148
			var x := sin(t)*0.105
			var z := 0.089 + 0.29*sqrt(1.0-pow(x/0.217,2)-pow(y/0.58,2))
			_oval(bread, Vector3(x,y,z), Vector3(0.021,0.046,0.014), IVORY).rotation.z = sin(t)*1.2
	_make_face()
	var sauce := PackedVector3Array()
	for i in 41:
		var y := 0.567 + 0.594 * i/40.0
		var x := 0.122 * sin(i*0.382)
		var z := -0.095 - 0.345 * sqrt(1.0 - pow((y-1.17)/0.83,2) - pow(x/0.362,2))
		sauce.append(Vector3(x,y,z-0.012))
	_stroke(_trunk, sauce, 0.043, MUSTARD)
	for end in [sauce[0],sauce[-1]]:
		_oval(_trunk, end, Vector3.ONE * 0.043, MUSTARD)
	# Scarf knot and a flapping pennant carry the player's color from behind.
	_oval(_trunk, Vector3(0,1.39,0.265), Vector3(0.405,0.137,0.18), _accent)
	_tail = _pivot(_trunk, Vector3(0,1.40,0.395))
	for side in [-1,1]:
		var flap := _pivot(_tail, Vector3.ZERO)
		flap.rotation.z = side * 0.42
		_oval(flap, Vector3(0,-0.30,0.04), Vector3(0.122,0.38,0.049), _accent)
		_oval(flap, Vector3(0,-0.5,0.048), Vector3(0.112,0.046,0.052), IVORY)
	_badge(_trunk, Vector3(0,1.38,0.465), 0.143, INDIGO)
	_make_hat()
	_make_limbs()

func _make_face() -> void:
	for side in [-1,1]:
		var eye := _pivot(_trunk, Vector3(side*0.125,1.526,-0.383))
		eye.rotation.y = -0.34 * side
		_eyes.append(eye)
		_oval(eye, Vector3.ZERO, Vector3(0.084,0.132,0.04), IVORY)
		_oval(eye, Vector3(-side*0.009,0,-0.032), Vector3(0.052,0.095,0.028), INK)
		_oval(eye, Vector3(0.008,0.04,-0.057), Vector3.ONE * 0.019, Color.WHITE)
		_oval(_trunk, Vector3(side*0.128,1.688,-0.342), Vector3(0.088,0.026,0.028), INK).rotation.z = side*0.23
		_oval(_trunk, Vector3(side*0.22,1.389,-0.362), Vector3(0.056,0.035,0.018), Color("ff9282")).rotation.y = -side*0.6
	_oval(_trunk, Vector3(0,1.308,-0.429), Vector3(0.106,0.074,0.022), INK)
	_oval(_trunk, Vector3(0,1.273,-0.447), Vector3(0.068,0.029,0.012), Color("ff7893"))
	# Curled white wizard moustache.
	for side in [-1,1]:
		_oval(_trunk, Vector3(side*0.085,1.377,-0.435), Vector3(0.104,0.044,0.044), IVORY).rotation.z = -side*0.17
		_rod(_trunk, Vector3(side*0.149,1.358,-0.429), Vector3(side*0.212,1.406,-0.428), 0.028, IVORY, 0.003)
	_oval(_trunk, Vector3(0,1.429,-0.447), Vector3(0.063,0.048,0.053), Color("ff8353"))

func _fabric(rings: Array, color: Color) -> void:
	# Each ring specifies a crooked centre, elevation, radius and brim wave.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 32
	for i in rings.size():
		var r: Vector4 = rings[i]
		for j in N:
			var a := TAU*j/N
			surface.add_vertex(Vector3(r.x + r.z*cos(a), r.y + r.w*sin(2*a+0.6), r.z*sin(a)*0.89))
			if i > 0:
				var l := (i-1)*N+j
				var h := (i-1)*N+(j+1)%N
				for index in [l,h,l+N,h,h+N,l+N]:
					surface.add_index(index)
	surface.generate_normals()
	_part(_hat, surface.commit(), Vector3.ZERO, color)

func _make_hat() -> void:
	_hat = _pivot(_trunk, Vector3(0,1.79,-0.035))
	_fabric([Vector4(0,-0.055,0.01,0),Vector4(0,-0.04,0.47,0.015),Vector4(0,0.021,0.804,0.076)], INDIGO)
	_fabric([Vector4(0,0.021,0.804,0.076),Vector4(0,0.060,0.81,0.076),Vector4(0,0.074,0.767,0.067)], _accent)
	_fabric([Vector4(0,0.074,0.767,0.067),Vector4(0,0.046,0.515,0.024),Vector4(0,0.073,0.486,0.01),
		Vector4(-0.015,0.31,0.387,0.01),Vector4(-0.023,0.55,0.274,0.018),
		Vector4(0.051,0.772,0.179,0.01),Vector4(0.228,0.896,0.108,0.01),
		Vector4(0.376,0.905,0.052,0),Vector4(0.485,0.838,0.002,0)], VIOLET)
	_fabric([Vector4(0,0.08,0.495,0.013), Vector4(-0.012,0.258,0.425,0.017)], INDIGO)
	_fabric([Vector4(0,0.105,0.491,0.013), Vector4(-0.012,0.23,0.445,0.017)], _accent)
	_oval(_hat, Vector3(0,0.174,-0.432), Vector3(0.156,0.144,0.054), INK)
	_badge(_hat, Vector3(0,0.175,-0.492), 0.158, MUSTARD)
	for i in 8:
		var a := i*PI/4.0
		var y := 0.39 + 0.18*(i%2)
		var r := 0.37 - 0.09*(i%2)
		var star := _badge(_hat, Vector3(-0.024+sin(a)*r,y,cos(a)*r*0.89), 0.083, IVORY if i%2 else MUSTARD)
		star.rotation = Vector3(-0.46,a,0.27*i)
	_rod(_hat, Vector3(0.466,0.856,0), Vector3(0.488,0.716,0), 0.012, MUSTARD)
	_badge(_hat, Vector3(0.49,0.664,0),0.108,MUSTARD)

func _make_limbs() -> void:
	for side in [-1,1]:
		var leg := _pivot(self, Vector3(side*0.208,0.488,0))
		_legs.append(leg)
		_rod(leg, Vector3.ZERO, Vector3(0,-0.30,0), 0.074, INK)
		_oval(leg, Vector3(0,-0.236,0), Vector3(0.128,0.07,0.129), _accent)
		_oval(leg, Vector3(0,-0.349,-0.047), Vector3(0.157,0.139,0.222), INDIGO)
		_oval(leg, Vector3(0,-0.41,-0.074), Vector3(0.158,0.076,0.226), INK)
		_oval(leg, Vector3(0,-0.339,-0.154), Vector3(0.15,0.115,0.154), VIOLET)
		var arm := _pivot(_trunk, Vector3(side*0.48,1.203,0))
		_arms.append(arm)
		_rod(arm, Vector3.ZERO, Vector3(0,-0.34,0), 0.086, INDIGO, 0.133)
		_oval(arm, Vector3(0,-0.323,0), Vector3(0.146,0.067,0.146), _accent)
		var hand := _pivot(arm, Vector3(0,-0.45,-0.054))
		_oval(hand, Vector3.ZERO, Vector3(0.129,0.149,0.124), IVORY)
		_oval(hand, Vector3(-side*0.092,0.042,-0.04), Vector3(0.071,0.084,0.081), IVORY)
		if side == 1:
			_wand = _pivot(hand, Vector3(side*0.048,0,0))
			_rod(_wand, Vector3(0,-0.23,0), Vector3(0,0.73,0), 0.042, INK)
			for j in 5:
				_rod(_wand,Vector3(0,0.15+0.11*j,0),Vector3(0,0.21+0.11*j,0),0.045,KETCHUP if j%2 else IVORY)
			_oval(_wand, Vector3(0,-0.227,0), Vector3.ONE*0.065, MUSTARD)
			_star = _pivot(_wand, Vector3(0,0.816,0))
			_badge(_star,Vector3.ZERO,0.251,MUSTARD)
			_jewel = _oval(_star, Vector3.ZERO, Vector3.ONE*0.106, MINT)

func wand_tip() -> Vector3:
	return _star.global_position

func animate(dt: float, facing: float, direction: Vector3, motion: Vector3, slide: bool, casting: bool, down: bool, spell: int) -> void:
	_time += dt
	var follow := 1 - exp(-14*dt)
	var flat := Vector2(motion.x,motion.z).length()
	var local_motion := motion.rotated(Vector3.UP,-facing)
	var air := clampf(absf(motion.y)*0.35,0,1)
	_stride = lerpf(_stride,minf(flat*0.12,1)*(1-air),follow)
	_step += dt * minf(23, 5+flat)
	_duck = lerpf(_duck,float(slide),follow)
	_down = lerpf(_down,float(down),follow)
	_reach = lerpf(_reach,float(casting),follow)
	squash = move_toward(squash,0,dt*5.5)
	hurt = move_toward(hurt,0,dt*4.8)
	rotation.y = facing + (sin(_time*1.42)*0.16 if _menu else 0.0)
	var stride := sin(_step)*_stride
	var wave := sin(_time*3.5)
	_trunk.position.y = 0.023*wave + 0.09*absf(stride) - _duck*0.146 + _down*0.34
	_trunk.rotation.z = -local_motion.x*0.009 + stride*0.065 + hurt*0.22 + 1.32*_down
	_trunk.rotation.x = clampf(local_motion.z*0.015,-0.35,0.13) + _duck*0.84
	_trunk.scale.y = 1.0 - squash*0.16 + 0.042*air
	_hat.rotation.z = 0.042*wave - stride*0.095 + 0.11*hurt
	_hat.rotation.x = (0.062 if _menu else -0.074) + squash*0.22 - clampf(motion.y*0.009,-0.15,0.15)
	_tail.rotation.x = -0.22 - minf(flat*0.052,1) + 0.15*wave
	_tail.rotation.z = 0.14*sin(_time*7)
	for eye in _eyes:
		eye.scale.y = 0.08 if down or hurt > 0.55 or fmod(_time,3.73) > 3.59 else 1.0
	for i in 2:
		var side := 2*i-1
		_legs[i].rotation.x = side * (stride*0.92 + 0.71*air) + _duck * 1.03
		_legs[i].rotation.z = side * (0.09 + 0.22*air)
		_arms[i].rotation.z = side*(0.44 + 0.12*wave + 0.83*air)
		_arms[i].rotation.x = -side*stride*0.86
	if _menu:
		_arms[0].rotation.z = -2.08 + sin(_time*5.7)*0.34
	var wand_arm := _arms[1]
	wand_arm.rotation.x = 0.87 - stride*0.29 + _reach*0.44
	wand_arm.rotation.z = 0.82 + 0.09*wave - _reach*0.39
	_wand.rotation = Vector3(-wand_arm.rotation.x-0.35 + asin(clampf(direction.y,-1,1)) - _reach*0.78,
		0,-wand_arm.rotation.z-0.26)
	_star.rotation.z = _time*1.8
	_star.scale = Vector3.ONE*(1.0+0.12*wave+_reach*(0.15+0.18*sin(_time*24)))
	_jewel.material_override = _paint(MAGIC[spell])
