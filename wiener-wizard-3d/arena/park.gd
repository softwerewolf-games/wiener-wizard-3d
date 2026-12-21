extends Node3D

const Paint = preload("res://arena/paint.gd")
const INK := Color("382756")
const PLUM := Color("6f42ad")
const CHERRY := Color("f0374a")
const ROSE := Color("ff6897")
const CREAM := Color("fff1cc")
const GOLD := Color("ffba23")
const LEMON := Color("ffe868")
const TEAL := Color("079da8")
const MINT := Color("4be2c9")
const BLUE := Color("2667bb")
const CAROUSEL := [CHERRY, GOLD, MINT, PLUM, ROSE, BLUE]
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const FLAT := Basis(Vector3.RIGHT,-PI/2)
const SPOKES := 14
const WHEEL_RADIUS := 10.7
const WALLS := 64
const LONG_TRACK := Vector4(0.12,29,19,3.55) # angle, radius, half-length, height
const SHORT_TRACK := Vector4(1.16,24,8,1.95)

var art := Paint.new()
var random := RandomNumberGenerator.new()
var solid := StaticBody3D.new()
var wheel: MeshInstance3D
var cars := MultiMesh.new()
var lights: MeshInstance3D
var zeppelin: MeshInstance3D
var timer := 0.0

func _ready():
	random.seed = 51249
	_daylight()
	solid.name = "Midway"
	solid.collision_layer = 1
	solid.collision_mask = 2
	add_child(solid)
	_court()
	_routes()
	_ferris()
	_midway()
	_skyline()
	_process(0.0)

func _process(dt: float):
	timer += dt
	wheel.rotation.z = timer*0.135
	for i in SPOKES:
		var a := TAU*i/SPOKES+wheel.rotation.z
		var p := Vector3(cos(a),sin(a),0)*WHEEL_RADIUS
		cars.set_instance_transform(i,Transform3D(Basis(Z,0.056*sin(timer*2.0+i)),p))
	lights.position.y = 0.24+0.16*sin(timer*4.6)
	zeppelin.position.y = 25+1.4*sin(timer*0.39)
	zeppelin.rotation.y = 0.28+timer*0.022

func _daylight():
	var world := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_paint := ProceduralSkyMaterial.new()
	sky_paint.sky_top_color = Color("159be9")
	sky_paint.sky_horizon_color = Color("f6f5dc")
	sky_paint.sky_curve = 0.12
	sky_paint.ground_horizon_color = sky_paint.sky_horizon_color
	sky_paint.ground_bottom_color = Color("9768cb")
	sky.sky_material = sky_paint
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d2c7ff")
	env.ambient_light_energy = 0.53
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 30
	env.fog_depth_end = 174
	env.fog_depth_curve = 1.35
	env.fog_density = 0.57
	env.fog_light_color = Color("fee3df")
	env.fog_light_energy = 0.70
	env.fog_sky_affect = 0.0
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.name = "Lemonade"
	sun.light_color = Color("fff2da")
	sun.light_energy = 0.62
	sun.rotation_degrees = Vector3(-49,-38,0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 76
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_normal_bias = 1.4
	add_child(sun)

func _rad(a: float) -> Vector3:
	return Vector3(sin(a),0,cos(a))

func _collider(owner_node: Node3D, shape: Shape3D, pos := Vector3.ZERO, angle := 0.0):
	var c := CollisionShape3D.new()
	c.shape = shape
	c.position = pos
	c.rotation.y = angle
	owner_node.add_child(c)

func _court():
	var base := CylinderShape3D.new()
	base.radius = 65
	base.height = 2
	_collider(solid,base,-UP)
	var ground := MeshInstance3D.new()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://arena/plaza.gdshader")
	ground.mesh = PlaneMesh.new()
	ground.mesh.size = Vector2(250,250)
	ground.material_override = mat
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)
	var guard := BoxShape3D.new()
	guard.size = Vector3(125.0*tan(PI/WALLS),48,1)
	for i in WALLS:
		var a := TAU*i/WALLS
		_collider(solid,guard,_rad(a)*62.5+UP*22,a)
		art.place(_rad(a)*62.52,a)
		var w := guard.size.x
		art.box(UP*0.52,Vector3(w,1.04,0.92),INK)
		art.box(UP*0.57-Z*0.45,Vector3(w,0.65,0.12),TEAL if i%2 else CHERRY)
		art.box(UP*1.06,Vector3(w,0.16,1.05),CREAM)
		for j in 4:
			art.star(Vector3((j-1.5)*w/4.0,0.56,-0.53),0.29,LEMON,Basis(UP,PI))
	art.place()
	art.star(UP*0.013,4.85,Color("b4522c"),FLAT)
	art.star(UP*0.022,4.38,Color("ffc53f"),FLAT)
	art.star(UP*0.032,3.55,Color("ffe891"),FLAT)
	for i in 16:
		art.star(_rad(TAU*i/16)*7.24+UP*0.014,0.7,Color("e6c58e"),FLAT)
	for i in 1400:
		var pos := _rad(random.randf()*TAU)*sqrt(random.randf_range(150,3170))
		var color: Color = CAROUSEL[i%6].lerp(CREAM,0.28)
		var rot := Basis(UP,TAU*random.randf())
		var center := pos+UP*0.012
		var u := rot.x*random.randf_range(0.065,0.17)
		var v := rot.z*0.047
		art.quad(center-u+v,center+u+v,center+u-v,center-u-v,color)
	art.flush(self,"Confetti",false)

func _routes():
	var faces := PackedVector3Array()
	for i in 3:
		_track(faces,TAU*i/3,LONG_TRACK,[TEAL,PLUM,CHERRY][i])
		_track(faces,TAU*i/3,SHORT_TRACK,[CHERRY,TEAL,PLUM][i])
	var track := ConcavePolygonShape3D.new()
	track.set_faces(faces)
	_collider(solid,track)
	art.flush(self,"Raceways")
	var pads: Array[Vector3] = []
	for i in 3:
		pads.append(_rad(TAU*i/3+SHORT_TRACK.x)*14.2)
		pads.append(_rad(TAU*i/3+LONG_TRACK.x)*41)
		pads.append(_rad(TAU*i/3+SHORT_TRACK.x)*36)
	for p in pads:
		_pad(p)
	art.flush(self,"Springs")
	for p in pads:
		art.place(p)
		for i in 8:
			var d := _rad(TAU*i/8)
			var h := UP*(0.3 if i%2 else 0.0)
			art.oval(d*1.85+h,Vector3(0.10,0.19,0.10),LEMON,5,2)
	lights = art.flush(self,"Sparks",false)

# Fast height estimate for systems that move on XZ without a physics body.
func ground_height(pos: Vector3) -> float:
	var radius := Vector2(pos.x,pos.z).length()
	if radius<18 or radius>38: return 0.0
	var angle := atan2(pos.x,pos.z)
	for track: Vector4 in [LONG_TRACK, SHORT_TRACK]:
		var arc := absf(wrapf(angle-track.x,-PI/3,PI/3))*track.y
		if arc>=track.z: continue
		var side := maxf(0.0,absf(radius-track.y)-2.6)
		var plateau := maxf(0.0,track.w-side/1.72)
		return plateau*minf(1.0,(1.0-arc/track.z)*1.55)
	return 0.0

# Curved tabletop jumps with banked shoulders. The same vertices generate
# the visual mesh and walkable surface so all four sides are approachable.
func _track(faces: PackedVector3Array, sector: float, track: Vector4, color: Color):
	var center := sector+track.x
	var radius := track.y
	var half := track.z
	var height := track.w
	var widths: Array[float] = [-2.6-height*1.72,-2.6,-2.35,-2.06,-1.96,1.96,2.06,2.35,2.6,2.6+height*1.72]
	var steps := 32 if half>10 else 16
	var prev := PackedVector3Array()
	for i in steps+1:
		var f := 2.0*i/steps-1.0
		var d := _rad(center+f*half/radius)
		var y := height*clampf((1.0-absf(f))*1.55,0,1)+0.008
		var row := PackedVector3Array()
		for j in widths.size():
			var edge := j==0 or j==widths.size()-1
			var pos := d*(radius+widths[j])+UP*(-0.02 if edge or i==0 or i==steps else y)
			row.append(pos)
			if i==0 or j==0: continue
			var paint: Color = [color.darkened(0.25),GOLD,color,CREAM,color,CREAM,color,GOLD,color.darkened(0.25)][j-1]
			if j in [2,8] and i%2: paint = CREAM
			if j==5 and i%2: paint = color.lightened(0.045)
			if j in [1,9] and i%4<2: paint = color.darkened(0.32)
			var a := prev[j-1]
			var b := prev[j]
			var c := row[j-1]
			art.tri(a,b,pos,paint)
			art.tri(a,pos,c,paint)
			faces.append_array(PackedVector3Array([a,pos,b,a,c,pos]))
		prev = row
	for signum: int in [-1,1]:
		for i in 3:
			var t := signum*(0.70*half+i*0.86)/radius
			var offset := _rad(center+t)*radius
			offset.y = height*(1.0-absf(t)*radius/half)*1.55+0.04
			var forward := (-_rad(center+t+PI*0.5)+UP*height*1.55/half*signum)*signum
			var side := _rad(center+t)*signum*1.38
			for s: int in [-1,1]:
				var v := side*s
				var tip := offset+forward*0.55
				var tail := offset+v
				if s<0: art.quad(tail,tail+forward*0.32,tip+forward*0.32,tip,LEMON)
				else: art.quad(tip,tip+forward*0.32,tail+forward*0.32,tail,LEMON)

func _pad(p: Vector3):
	var area := Area3D.new()
	area.position = p
	area.collision_layer = 0
	area.collision_mask = 2
	var shape := CylinderShape3D.new()
	shape.radius = 1.8
	shape.height = 0.62
	_collider(area,shape,UP*0.22)
	area.body_entered.connect(_launch)
	add_child(area)
	art.place(p)
	art.pipe(-UP*0.04,UP*0.12,2.22,INK,32,2.08)
	art.pipe(UP*0.12,UP*0.18,2.08,MINT,32,1.84)
	art.pipe(UP*0.18,UP*0.20,1.68,BLUE,32)
	art.star(UP*0.215,1.46,LEMON,FLAT)
	for i in 12:
		var a := TAU*i/12
		art.box(_rad(a)*1.92+UP*0.17,Vector3(0.25,0.06,0.22),CREAM,Basis(UP,a))

func _launch(body: Node3D):
	if body is CharacterBody3D and body.is_in_group("wizard"):
		body.velocity.y = 23.0

func _ferris():
	var ride := Node3D.new()
	ride.name = "The Big Dipper"
	add_child(ride)
	ride.position = Vector3(9,12.35,-44.9)
	ride.scale = Vector3.ONE*0.94
	ride.rotation.y = -0.24
	art.place()
	for side: int in [-1,1]:
		for foot: int in [-1,1]:
			var p := Vector3(foot*6,-13.14,side*2.25)
			var q := Z*side*0.84
			art.pipe(p,q,0.57,TEAL,8,0.32)
			art.pipe(p,p+UP*1.22,0.88,CHERRY,8,0.73)
			art.pipe(p+UP*1.22,p+UP*1.43,0.76,CREAM)
	art.pipe(-Z*1.25,Z*1.25,0.67,INK,16)
	art.flush(ride,"Trestle")

	# A single rotating mesh for the nested rims and all the spokes.
	for i in SPOKES:
		var a := TAU*i/SPOKES
		var b := TAU*(i+1)/SPOKES
		var u := Vector3(cos(a),sin(a),0)
		var v := Vector3(cos(b),sin(b),0)
		var p := u*WHEEL_RADIUS
		var q := v*WHEEL_RADIUS
		for s: int in [-1,1]:
			var z := Z*s*0.55
			art.pipe(z,p+z,0.13,CHERRY,6,0.083,false)
			art.pipe(z+u*2,p.lerp(q,0.5)+z,0.073,CREAM,5,-1,false)
			art.pipe(p+z,q+z,0.21,CHERRY,8)
			art.pipe(p*0.88+z,q*0.88+z,0.102,GOLD,6)
			art.pipe(p*0.50+z,q*0.50+z,0.09,TEAL,6)
			art.pipe(p+z,p.lerp(q,0.5)*0.88+z,0.085,CREAM,6)
			art.pipe(p.lerp(q,0.5)*0.88+z,q+z,0.085,CREAM,6)
			for j in 5:
				art.oval(p.lerp(q,j/5.0)+z*1.35,Vector3.ONE*0.144,LEMON,6,4)
		art.pipe(p-Z*0.92,p+Z*0.92,0.16,INK)
		art.pipe(u*1.8,u*3.1,0.44,CHERRY,8,0.04)
	art.pipe(-Z*1.43,Z*1.43,2.14,CHERRY,28)
	art.pipe(-Z*1.49,Z*1.49,1.82,LEMON,28)
	art.pipe(-Z*1.54,Z*1.54,1.59,TEAL,28)
	art.star(Z*1.55,1.42,CREAM)
	art.star(-Z*1.55,1.42,CREAM,Basis(UP,PI))
	wheel = art.flush(ride,"Pinwheel")

	for s: int in [-1,1]:
		art.pipe(Vector3(0,0,s*0.79),Vector3(0,-0.52,s*0.79),0.048,INK,5)
		for j in 2:
			art.pipe(Vector3(s*0.74,-0.52,j-0.5),Vector3(s*0.74,-1.6,j-0.5),0.051,CREAM,5)
	art.pipe(-0.54*UP,-0.22*UP,1.27,CREAM,12,0.45)
	art.pipe(-0.7*UP,-0.53*UP,1.26,GOLD,12)
	art.pipe(-2.09*UP,-1.42*UP,0.78,CREAM,10,1.14)
	art.pipe(-1.58*UP,-1.4*UP,1.12,GOLD,10,1.15)
	art.pipe(-2.15*UP,-2.04*UP,0.7,INK,10,0.78)
	cars.transform_format = MultiMesh.TRANSFORM_3D
	cars.use_colors = true
	cars.mesh = art.bake()
	cars.instance_count = SPOKES
	for i in SPOKES:
		cars.set_instance_color(i,CAROUSEL[i%6].lightened(0.12))
	var gondolas := MultiMeshInstance3D.new()
	gondolas.multimesh = cars
	gondolas.name = "Buckets"
	ride.add_child(gondolas)

func _midway():
	# Group by sector so the camera can cull the stands behind it.
	for i in 32:
		var angle := TAU*(i+0.5)/32
		var color: Color = [CHERRY,TEAL,ROSE,PLUM,GOLD,BLUE][i%6]
		art.place(_rad(angle)*67.5,angle+PI)
		_booth(color,i)
		art.place(_rad(angle-PI/32)*63.7,angle+PI)
		var h := 7.8 if i%2 else 9.2
		art.pipe(Vector3.ZERO,UP*h,0.13,TEAL,8,0.085)
		art.pipe(UP*(h-0.35),UP*h,0.21,GOLD)
		art.oval(UP*(h+0.24),Vector3.ONE*0.32,LEMON,8,4)
		var last := UP*(h-0.45)
		for j in range(1,13):
			var f := j/12.0
			var p := Vector3(-12.43*f,lerpf(h,17.0-h,f)-0.45-sin(f*PI)*1.92,1.22*f)
			art.pipe(last,p,0.044,INK,4,-1,false)
			var point := (last+p)*0.5-UP*1.04
			var flag: Color = CAROUSEL[(i+j)%6]
			art.tri(last,last.lerp(p,0.88),point,flag)
			art.tri(point,last.lerp(p,0.88),last,flag)
			last = p
		if i%4==3: art.flush(self,"Stalls%d"%i)

func _booth(color: Color, variant: int):
	art.box(UP*1.8,Vector3(10.5,3.6,4.1),color.darkened(0.24))
	art.box(Vector3(0,2.16,2.08),Vector3(9.4,2.25,0.12),INK)
	art.box(Vector3(0,1.11,2.36),Vector3(10.63,0.25,1),CREAM)
	for j in 11:
		var x := j-5.0
		var paint := color if j%2==0 else CREAM
		art.box(Vector3(x,4.15,0),Vector3(1,0.24,6.4),paint,Basis(X,0.32))
		art.box(Vector3(x,3.01,2.97),Vector3(1,0.47,0.23),paint)
		art.pipe(Vector3(x,2.81,2.86),Vector3(x,2.81,3.08),0.50,paint,10)
		art.box(Vector3(x,0.49,2.12),Vector3(1,0.98,0.23),paint)
		art.oval(Vector3(x,3.05,3.14),Vector3.ONE*0.114,LEMON,6,4)
		if j>0 and j<10:
			art.oval(Vector3(x,1.64,2.28),Vector3(0.33,0.43,0.31),CAROUSEL[(variant+j)%6],6,4)
	for s: int in [-1,1]:
		art.pipe(Vector3(s*5,0,2.64),Vector3(s*5,3.67,2.64),0.13,GOLD)
	var center := UP*5.2
	match variant%4:
		0:
			_dog(center,0.82)
		1:
			for j in 8:
				var dx := (j-3.5)*0.38
				art.box(center+Vector3(dx,1.84+sin(j*4)*0.32,0),Vector3(0.34,2.3,0.35),LEMON if j%2 else GOLD,Basis(Z,-dx*0.28))
			art.pipe(center-UP*0.4,center+1.36*UP,1.13,CHERRY,8,1.65)
			art.star(center+UP*0.52+Z*1.5,0.8,LEMON)
		2:
			art.pipe(center-UP*0.72,center+1.74*UP,0.16,GOLD,12,1.18)
			art.oval(center+1.96*UP,Vector3.ONE*1.32,ROSE)
			art.oval(center+3.25*UP,Vector3.ONE*0.35,CHERRY)
		3:
			art.pipe(center-UP*0.48,center+2.27*UP,1.02,TEAL,12,1.34)
			art.pipe(center+2.27*UP,center+2.56*UP,1.49,CREAM,12,1.36)
			art.pipe(center+2.56*UP,center+3.64*UP+X*0.5,0.13,CHERRY)
			art.star(center+UP*0.92+Z*1.34,0.89,LEMON)

func _dog(center: Vector3, size: float):
	var old := art.frame
	art.frame = old*Transform3D(Basis(Z,0.21).scaled(Vector3.ONE*size),center)
	art.oval(UP*0.84,Vector3(4.26,0.8,0.76),CHERRY,20,10)
	for s: int in [-1,1]:
		art.oval(Z*s*0.75,Vector3(3.46,1.06,0.81),Color("ed9539"),20,10)
		var last := Vector3(-2.97,1.05,0.59*s)
		for j in range(1,26):
			var p := Vector3(-2.97+j*0.2376,1.23+0.22*sin(j*1.18),0.61*s)
			art.pipe(last,p,0.116,LEMON,6)
			last = p
	art.frame = old

func _skyline():
	for i in 8:
		var a := TAU*i/8+0.33
		art.place(_rad(a)*82,a+PI)
		_tent(10.0+3.0*(i%3),CAROUSEL[i%6])
		for j in 7:
			var pos := Vector3(random.randf_range(-40,40),0,-random.randf_range(22,42))
			var h := random.randf_range(9,21)
			var color: Color = [TEAL,PLUM,BLUE][j%3].lightened(0.22)
			art.box(pos+UP*h/2,Vector3(9,h,9),color)
			art.box(pos+UP*h,Vector3(6,4,6),color)
			if j%2: art.pipe(pos+UP*h,pos+UP*(h+7),0.96,CREAM,6,0)
		for j in 3:
			var pos := Vector3(j*25-30,random.randf_range(19,57),-26)
			for k in 5:
				art.oval(pos+X*(k-2)*4.4,Vector3(7,random.randf_range(2,6),6),CREAM,10,6)
		art.flush(self,"Sky%d"%i,false)
	_coaster()
	art.place(Vector3(0,0,-78))
	_dog(Vector3.ZERO,2.15)
	art.box(-UP*3.3,Vector3(3,1.62,2.4),TEAL)
	for s: int in [-1,1]:
		art.pipe(Vector3(s,-3,0),Vector3(s*3,0,0),0.1,INK)
	zeppelin = art.flush(self,"Flying Frank",false)

func _tent(radius: float, color: Color):
	var high := UP*radius*1.26
	for j in 24:
		var a := _rad(TAU*j/24.0)
		var b := _rad(TAU*(j+1)/24.0)
		var eave := UP*radius*0.52
		var shoulder := UP*radius*0.76
		var paint := color if j%2 else CREAM
		var p := a*radius+eave
		var q := b*radius+eave
		var u := shoulder+a*radius*0.45
		var v := shoulder+b*radius*0.45
		art.quad(a*radius,b*radius,q,p,paint)
		art.quad(p,q,v,u,paint)
		art.tri(u,v,high,paint)
	art.pipe(high,high+UP*4.5,0.12,GOLD)
	var tip := high+UP*3.35+X*5
	art.tri(high+UP*2,tip,high+UP*4.4,CHERRY)
	art.tri(high+UP*4.4,tip,high+UP*2,CHERRY)

func _coaster():
	# Scenic rails around the outer edge, with two vertical loops.
	for sector in 8:
		for j in 30:
			var i := sector*30+j
			var a := TAU*i/240.0
			var b := TAU*(i+1)/240.0
			var p := _rad(a)*86+UP*(15+sin(5*a)*6+cos(8*a)*3)
			var q := _rad(b)*86+UP*(15+sin(5*b)*6+cos(8*b)*3)
			art.pipe(p,q,0.62,CHERRY,6,-1,false)
			art.pipe(p,p+UP*0.83,0.24,GOLD,5,-1,false)
			art.pipe(p+UP*0.83,q+UP*0.83,0.19,GOLD,6,-1,false)
			if i%3==0:
				art.pipe(p,p-UP*p.y,0.45,TEAL,6,-1,false)
				art.pipe(p,p-UP*p.y+_rad(a+PI/2)*6.7,0.2,TEAL,5,-1,false)
		art.flush(self,"Coaster%d"%sector,false)
	for angle: float in [1.23,3.85]:
		art.place(_rad(angle)*80,angle+PI)
		for s: int in [-1,1]:
			var z := 2.4-2.4*s
			var joint := Vector3(12*s,17,z+1.2*s)
			art.pipe(joint,Vector3(12*s,0,z),0.42,TEAL)
			art.pipe(joint,Vector3(4*s,0,z),0.29,TEAL)
			art.pipe(Vector3(0,5,z),Vector3(28*s,5,z-5),0.65,CHERRY)
		var prev := Vector3(0,5,0)
		for i in range(1,61):
			var t := TAU*i/60
			var p := Vector3(12*sin(t),17-12*cos(t),0.08*i)
			var offset := Vector3(sin(t),-cos(t),0)*1.6
			art.pipe(prev,p,0.66,CHERRY,8,-1,false)
			art.pipe(p,p+offset,0.18,TEAL,6,-1,false)
			art.pipe(prev+offset,p+offset,0.31,GOLD,8)
			prev = p
		art.flush(self,"Loop",false)
