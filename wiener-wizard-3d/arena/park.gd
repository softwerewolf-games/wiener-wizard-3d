extends Node3D

const Grounds = preload("res://arena/grounds.gd")
const Paint = preload("res://arena/paint.gd")
const Tiles = preload("res://arena/tiles.gd")
const Blocks = preload("res://arena/blocks.gd")
const Scenery = preload("res://arena/scenery.gd")
const UP := Vector3.UP
const WALLS := 128
const HAZE := Color("e3b57c")
const PAD_LIFT := 23.0
const LIP_SPEED := 42.0 # jump ramps keep the ring road quick
# High strikers lob a wizard from the midway onto a hilltop.
const STRIKERS := [
	[Vector3(-44,0,-8),Grounds.BIG_TOP,Vector3(-14,0,8)],
	[Vector3(26,0,-34),Grounds.BIG_WHEEL,Vector3(-14,0,6)],
	[Vector3(12,0,40),Grounds.COASTER,Vector3(18,0,2)],
	[Vector3(-36,0,28),Grounds.HELTER,Vector3(12,0,6)],
]
const STRIKER_REACH := 2.4

var grounds := Grounds.new()
var art := Paint.new()
var solid := StaticBody3D.new()
var paint := ShaderMaterial.new()
var lights: MultiMeshInstance3D
var pads: Array[Vector3] = []
var scenery: Node3D
var timer := 0.0
var jump_frames := Grounds.kicker_frames()

func _ready():
	var tiles := Tiles.build()
	paint.shader = preload("res://arena/prop.gdshader")
	art.material = paint
	_dusk()
	solid.name = "Midway"
	solid.collision_layer = 1
	solid.collision_mask = 2
	add_child(solid)
	_land(tiles)
	_fence()
	_kickers()
	_strikers()
	_springs()
	_ink()
	scenery = Scenery.new()
	add_child(scenery)
	scenery.build(self)

# A screen-filling quad, drawn first among transparent things so spells and
# warnings stay clear of it.
func _ink():
	var lines := ShaderMaterial.new()
	lines.shader = preload("res://arena/ink.gdshader")
	lines.render_priority = Material.RENDER_PRIORITY_MIN
	var screen := MeshInstance3D.new()
	screen.name = "Ink"
	screen.mesh = QuadMesh.new()
	screen.material_override = lines
	screen.custom_aabb = AABB(Vector3.ONE*-1000,Vector3.ONE*2000)
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(screen)

func _process(dt: float):
	timer += dt
	lights.position.y = 0.24+0.16*sin(timer*4.6)

func _dusk():
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.radiance_size = Sky.RADIANCE_SIZE_32
	var backdrop := ShaderMaterial.new()
	backdrop.shader = preload("res://arena/sky.gdshader")
	backdrop.set_shader_parameter("haze",HAZE)
	env.sky.sky_material = backdrop
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	# Leave headroom for the spell ramps and white enemy tells.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("a9a6e8")
	env.ambient_light_energy = 0.50
	# Haze hides the far hills and gives each landmark a clean silhouette.
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = HAZE
	env.fog_sky_affect = 0.0
	env.fog_depth_begin = 95
	env.fog_depth_end = 470
	env.fog_depth_curve = 1.0
	env.fog_density = 0.55
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("ffe0a6")
	sun.light_energy = 0.68
	sun.rotation_degrees = Vector3(-43,-38,0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 76
	# One zone. With two, tall stands behind the camera dropped out of the near
	# one and their shadows were cut along the seam.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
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

func _land(tiles:Texture2DArray):
	var floor_paint := ShaderMaterial.new()
	floor_paint.shader = preload("res://arena/ground.gdshader")
	var spots:Array[Vector4] = []
	var grass:Array[Color] = []
	var paths:Array[Vector4] = []
	for i in Grounds.STANDS.size():
		var stand:Dictionary = Grounds.STANDS[i]
		spots.append(Vector4(stand.at.x,stand.at.z,stand.spread,0))
		grass.append(stand.grass)
	# Trodden paths: plaza to the four stands, then out to the ring road.
	for i in 4: paths.append(Vector4(0,0,spots[i].x,spots[i].y))
	for angle in [2.75,1.05,-0.45,-1.75]:
		var out := _rad(angle)
		paths.append(Vector4(out.x*30,out.z*30,out.x*Grounds.RING,out.z*Grounds.RING))
	floor_paint.set_shader_parameter("stands",spots)
	floor_paint.set_shader_parameter("grass",grass.map(func(c): return Vector3(c.r,c.g,c.b)))
	floor_paint.set_shader_parameter("paths",paths)
	floor_paint.set_shader_parameter("ring",Vector2(Grounds.RING,Grounds.RING_HALF))
	floor_paint.set_shader_parameter("plaza",Grounds.PLAZA)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(620,620)
	ground.mesh = plane
	ground.material_override = floor_paint
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)
	var wood := ShaderMaterial.new()
	wood.shader = preload("res://arena/block.gdshader")
	# One mesh for each stand and each run, so those out of view are skipped.
	var groups := {}
	for piece in grounds.pieces:
		var key := [piece.hue,piece.whole if piece.bend or piece.start else 0.0]
		if not groups.has(key): groups[key] = []
		groups[key].append(piece)
	for group in groups.values():
		var blocks := MeshInstance3D.new()
		blocks.name = "Stand"
		blocks.mesh = Blocks.new().build(group)
		blocks.material_override = wood
		add_child(blocks)
	for paint_job in [floor_paint,wood]: paint_job.set_shader_parameter("tiles",tiles)
	# Drawn after the wizards, so only visible arena pixels are marked for ink.
	for material in [floor_paint,wood,paint]: material.render_priority = 1
	for entry in grounds.colliders():
		var node := CollisionShape3D.new()
		node.shape = entry[0]
		node.transform = entry[1]
		solid.add_child(node)

func _fence():
	var guard := BoxShape3D.new()
	var fence := Grounds.RADIUS+0.5
	var width := 2*fence*tan(PI/WALLS)
	guard.size = Vector3(width,72,1)
	for i in WALLS:
		var a := TAU*i/WALLS
		_collider(solid,guard,_rad(a)*fence+UP*32,a)
		art.place(_rad(a)*fence,a)
		var board:Color = [Color("d8432f"),Color("f2d79a"),Color("139aa6"),Color("f2d79a")][i%4]
		art.box(UP*0.7,Vector3(width,3.4,0.5),board)
		art.box(UP*2.5,Vector3(width,0.3,0.8),Color("2b1a2e"))
	art.flush(self,"Boundary",false)

# Surface height for systems that move on XZ without a physics body.
func ground_height(pos: Vector3) -> float:
	return grounds.height(pos)

# Which way the surface leans, for standing a wizard square to a slope.
func ground_normal(pos: Vector3) -> Vector3:
	const E := 0.2
	var n := Vector3(ground_height(pos-Vector3(E,0,0))-ground_height(pos+Vector3(E,0,0)),E*2,
		ground_height(pos-Vector3(0,0,E))-ground_height(pos+Vector3(0,0,E))).normalized()
	return n if n.y>0.45 else UP # an edge, not a slope

func _kickers():
	for frame in jump_frames:
		_lip(frame)
		art.frame = frame
		# Painted chevrons point at the lip and read from down the road.
		for k in 3:
			var along := 3.5+k*4.6
			for side in [-1,1]:
				var a := _on_kick(0,along+2.6)
				var b := _on_kick(side*3.6,along)
				var c := _on_kick(side*3.6,along+1.5)
				var d := _on_kick(0,along+4.1)
				if side<0: art.quad(a,d,c,b,Color("ffd02b"))
				else: art.quad(a,b,c,d,Color("ffd02b"))
	art.flush(self,"Jump ramps",false)

func _on_kick(side:float, along:float) -> Vector3:
	var part := along/Grounds.KICK_LENGTH
	return Vector3(side,Grounds.KICK_HEIGHT*pow(part,1.5)+0.09,-along)

# The controller hugs the floor, so a sprung lip supplies the take-off and
# gives back the speed lost on the climb. Faster approaches fly further.
func _lip(frame:Transform3D):
	var area := _trigger()
	var box := BoxShape3D.new()
	box.size = Vector3(Grounds.KICK_HALF*2+1,3,2.4)
	_collider(area,box)
	area.transform = frame*Transform3D(Basis.IDENTITY,Vector3(0,Grounds.KICK_HEIGHT+0.8,-Grounds.KICK_LENGTH+1.0))
	var forward := -frame.basis.z
	area.body_entered.connect(func(body):
		if not _is_wizard(body): return
		var speed:float = body.velocity.dot(forward)
		if speed<5: return
		body.velocity += forward*maxf(0,LIP_SPEED-speed)
		body.velocity.y = clampf(speed*0.4,15,24)) # steeper than the lip
	add_child(area)

func _trigger() -> Area3D:
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = 2
	return area

func _is_wizard(body:Node3D) -> bool:
	return body is CharacterBody3D and body.is_in_group("wizard")

func _strikers():
	for i in STRIKERS.size():
		var from:Vector3 = STRIKERS[i][0]
		var to:Vector3 = Grounds.stand(STRIKERS[i][1])*STRIKERS[i][2]
		from.y = ground_height(from)
		to.y = ground_height(to)
		var area := _trigger()
		var shape := CylinderShape3D.new()
		shape.radius = STRIKER_REACH
		shape.height = 1.2
		_collider(area,shape,UP*0.4)
		area.position = from
		area.body_entered.connect(func(body):
			if _is_wizard(body): body.velocity = lob(body.position,to))
		add_child(area)
		# The tower stands behind the plate, facing the hill it aims for.
		var hue:Color = [Color("d8432f"),Color("139aa6"),Color("f0a41c"),Color("8b43b0")][i]
		art.place(from,atan2(from.x-to.x,from.z-to.z))
		art.pipe(-UP*0.5,UP*0.16,STRIKER_REACH+0.4,Color("2b1a2e"),12)
		art.pipe(UP*0.1,UP*0.3,STRIKER_REACH,hue,12)
		art.pipe(UP*0.25,UP*0.36,1.1,Color("ffe9a8"),12)
		var post := Vector3(0,0,4.2)
		art.box(post+UP*6.5,Vector3(1.7,14,0.7),hue)
		for rung in 9:
			art.box(post+Vector3(0,1.6+rung*1.25,-0.4),Vector3(1.1,0.55,0.15),Color("ffe9a8") if rung%2 else Color("34203a"))
		art.box(post+UP*13.6,Vector3(3.2,0.8,1.1),Color("34203a"))
		art.oval(post+UP*14.9,Vector3.ONE*1.15,Color("ffd02b"),8,5)
		var tower := BoxShape3D.new()
		tower.size = Vector3(1.8,14,1)
		var spot := art.frame*post
		_collider(solid,tower,spot+UP*6.5,atan2(from.x-to.x,from.z-to.z))
	art.flush(self,"High strikers")

# Launch velocity that lands on the target under the controller's gravity.
static func lob(from:Vector3, to:Vector3) -> Vector3:
	const GRAVITY := 26.0
	var flat := Vector3(to.x-from.x,0,to.z-from.z)
	var seconds := clampf(flat.length()/33.0,2.6,3.6)
	return flat/seconds+UP*((to.y-from.y+0.6)/seconds+GRAVITY*0.5*seconds)

func _springs():
	for i in 4: pads.append(_rad(PI/4+TAU*i/4+0.62)*20)
	# Beside walls that a ramp does not serve, then between ring ramps.
	for spot in [Vector3(10,0,-135),Vector3(38,0,-138),Vector3(64,0,-60),Vector3(74,0,18),Vector3(-90,0,-6),
			Vector3(-62,0,84),Vector3(-34,0,150),Vector3(66,0,148),Vector3(104,0,24),Vector3(-190,0,22)]:
		pads.append(spot)
	for i in Grounds.KICKERS: pads.append(_rad(Grounds.KICKER_START+TAU*(i+0.55)/Grounds.KICKERS)*(Grounds.RING+13))
	for i in pads.size():
		pads[i].y = ground_height(pads[i])
		var area := _trigger()
		area.position = pads[i]
		var shape := CylinderShape3D.new()
		shape.radius = 1.8
		shape.height = 0.62
		_collider(area,shape,UP*0.22)
		area.body_entered.connect(_launch)
		add_child(area)
	art.pipe(-UP*0.3,UP*0.1,2.05,Color("2b1a2e"),12)
	art.pipe(-UP*0.04,UP*0.16,1.75,Color("19c9bd"),12)
	_repeat("Springs")
	for i in 8:
		var d := _rad(TAU*i/8)
		art.oval(d*1.85+UP*(0.3 if i%2 else 0.0),Vector3(0.12,0.19,0.12),Color("ffe04a"),4,2)
	lights = _repeat("Sparks")

func _repeat(label:String) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.name = label
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = art.bake()
	batch.instance_count = pads.size()
	for i in pads.size():
		batch.set_instance_transform(i,Transform3D(Basis.IDENTITY,pads[i]))
	node.multimesh = batch
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

func _launch(body: Node3D):
	if _is_wizard(body): body.velocity.y = PAD_LIFT
