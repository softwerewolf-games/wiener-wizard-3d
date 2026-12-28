extends Node3D

const Grounds = preload("res://arena/grounds.gd")
const Paint = preload("res://arena/paint.gd")
const Tiles = preload("res://arena/tiles.gd")
const Blocks = preload("res://arena/blocks.gd")
const Scenery = preload("res://arena/scenery.gd")
const Props = preload("res://arena/props.gd")
const UP := Vector3.UP
const WALLS := 128
const HAZE := Color("e3b57c")
const PAD_LIFT := 23.0
const LIP_SPEED := 42.0 # jump ramps keep the ring road quick
const STRIKER_REACH := 2.4

var grounds := Grounds.new(0)
var current_seed := -1
var art := Paint.new()
var solid: StaticBody3D
var paint := ShaderMaterial.new()
var foliage := ShaderMaterial.new()
var models := {} # meshes that do not depend on the layout, for scenery.gd
var paths:Array[Vector4] = [] # trodden ways, as x and z of both ends
var lights: MultiMeshInstance3D
var pads: Array[Vector3] = []
var scenery: Node3D
var layout_root: Node3D
const MAP_LAYER := 20
var map_texture:ViewportTexture
var timer := 0.0
# Haze, ambient, sun colour and sun strength, sky tint: dusk, night, then grease fire.
const MOODS := [[HAZE,Color("a9a6e8"),Color("ffe0a6"),0.68,Color.WHITE],
	[Color("6a62a8"),Color("8f9cf0"),Color("b4c8ff"),0.55,Color("5b62b8")],
	[Color("c4513c"),Color("d49ab8"),Color("ffb070"),0.72,Color("e8785e")]]
var env: Environment
var sun: DirectionalLight3D
var backdrop: ShaderMaterial
var jump_frames: Array[Transform3D] = []
var strikers: Array = []

func _ready():
	paint.shader = preload("res://arena/prop.gdshader")
	foliage.shader = preload("res://arena/foliage.gdshader")
	for material in [paint,foliage]: material.set_shader_parameter("tiles",Tiles.SHEET)
	paint.render_priority = 1 # Drawn after the wizards, for the ink.
	foliage.render_priority = Material.RENDER_PRIORITY_MIN+1 # Just after the ink.
	art.material = paint
	_dusk()
	_ink()
	rebuild(0)

# Joined players pass the host's plan. Everyone else draws one from the seed.
func rebuild(seed_value: int, plan := {}):
	if current_seed == seed_value and is_instance_valid(layout_root):
		return
	current_seed = seed_value
	if is_instance_valid(layout_root):
		remove_child(layout_root)
		layout_root.queue_free()
	layout_root = Node3D.new()
	layout_root.name = "Layout"
	add_child(layout_root)

	grounds = Grounds.new(seed_value,plan)
	grounds.enclose()
	jump_frames = grounds.jump_frames
	strikers = grounds.strikers
	pads = grounds.pads.duplicate()

	solid = StaticBody3D.new()
	solid.name = "Midway"
	solid.collision_layer = 1
	solid.collision_mask = 2
	layout_root.add_child(solid)

	art = Paint.new()
	art.material = paint
	_land()
	_fence()
	_kickers()
	_strikers()
	_springs()
	scenery = Scenery.new()
	layout_root.add_child(scenery)
	scenery.build(self)
	if DisplayServer.get_name() != "headless": _capture_map()

# How much of the world the map shows, in metres.
static func map_width() -> float: return Grounds.fence*2+12

# One north-up render per layout. Only the park is on this camera layer,
# so the texture never bakes in players, combat effects or hidden stations.
func _capture_map():
	for visual in layout_root.find_children("*","VisualInstance3D",true,false):
		visual.set_layer_mask_value(MAP_LAYER,true)
	var view := SubViewport.new()
	view.size = Vector2i.ONE*roundi(map_width())
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	layout_root.add_child(view)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = map_width()
	camera.cull_mask = 1 << (MAP_LAYER-1)
	camera.position = UP*120
	camera.rotation.x = -PI/2
	camera.environment = get_world_3d().environment.duplicate()
	camera.environment.fog_enabled = false
	camera.environment.ambient_light_color = Color("fff1de")
	camera.environment.ambient_light_energy = 0.92
	view.add_child(camera)
	map_texture = view.get_texture()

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
	if is_instance_valid(lights):
		lights.position.y = 0.24+0.16*sin(timer*4.6)

func set_mood(stage:int):
	var mood:Array = MOODS[stage-1]
	backdrop.set_shader_parameter("haze",mood[0])
	env.fog_light_color = mood[0]
	env.ambient_light_color = mood[1]
	sun.light_color = mood[2]
	sun.light_energy = mood[3]
	var tint:Color = mood[4]
	backdrop.set_shader_parameter("tint",Vector3(tint.r,tint.g,tint.b))

func _dusk():
	var world := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.radiance_size = Sky.RADIANCE_SIZE_32
	backdrop = ShaderMaterial.new()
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
	sun = DirectionalLight3D.new()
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

func _land():
	var floor_paint := ShaderMaterial.new()
	floor_paint.shader = preload("res://arena/ground.gdshader")
	var spots:Array[Vector4] = []
	var grass:Array[Color] = []
	for i in grounds.stands.size():
		var stand:Dictionary = grounds.stands[i]
		spots.append(Vector4(stand.at.x,stand.at.z,stand.spread,0))
		grass.append(stand.grass)
	# The shader reads six. A park may have fewer hills, so push the rest out of sight.
	spots.resize(mini(spots.size(),6))
	grass.resize(spots.size())
	for i in range(spots.size(),6):
		spots.append(Vector4(9999,9999,1,0))
		grass.append(Color.BLACK)
	paths.clear()
	# Trodden paths: plaza to the four stands, then out to the ring road.
	for i in 4: paths.append(Vector4(0,0,spots[i].x,spots[i].y))
	for angle in grounds.path_angles:
		var out := _rad(angle)
		paths.append(Vector4(out.x*30,out.z*30,out.x*grounds.ring,out.z*grounds.ring))
	floor_paint.set_shader_parameter("stands",spots)
	floor_paint.set_shader_parameter("grass",grass.map(func(c): return Vector3(c.r,c.g,c.b)))
	floor_paint.set_shader_parameter("paths",paths)
	floor_paint.set_shader_parameter("ring",Vector2(grounds.ring,Grounds.RING_HALF))
	floor_paint.set_shader_parameter("plaza",Grounds.PLAZA)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE*(grounds.radius*2+120)
	ground.mesh = plane
	ground.material_override = floor_paint
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layout_root.add_child(ground)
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
		layout_root.add_child(blocks)
	for paint_job in [floor_paint,wood]: paint_job.set_shader_parameter("tiles",Tiles.SHEET)
	# Drawn after the wizards, so only visible arena pixels are marked for ink.
	for material in [floor_paint,wood]: material.render_priority = 1
	for entry in grounds.colliders():
		var node := CollisionShape3D.new()
		node.shape = entry[0]
		node.transform = entry[1]
		solid.add_child(node)

func _fence():
	var guard := BoxShape3D.new()
	var fence:float = grounds.radius+0.5
	var walls := roundi(WALLS*grounds.radius/Grounds.CLASSIC/16)*16
	var width := 2*fence*tan(PI/walls)
	guard.size = Vector3(width,72,1)
	for i in walls:
		var a := TAU*i/walls
		_collider(solid,guard,_rad(a)*fence+UP*32,a)
		var board:Color = [Props.BRICK,Props.CREAM,Props.TEAL,Props.CREAM][i%4]
		# Local +z faces out, so the show side is at -z.
		art.place(_rad(a)*fence,a)
		var x := width/2
		art.use(Tiles.GRAIN)
		art.box(UP*0.9,Vector3(width,3.0,0.3),board)
		art.box(Vector3(0,2.5,-0.05),Vector3(width,0.26,0.55),Props.INK)
		art.box(Vector3(0,0.35,-0.2),Vector3(width,0.30,0.14),board.darkened(0.35))
		for k in 3: art.tri(Vector3(x-width*(k+1)/3.0,2.6,-0.05),Vector3(x-width*(k+0.5)/3.0,3.35,-0.05),Vector3(x-width*k/3.0,2.6,-0.05),board)
		art.box(Vector3(x,1.6,-0.15),Vector3(0.6,3.8,0.6),Props.TIMBER)
		art.use(Tiles.STONE)
		art.box(Vector3(x,0.2,-0.15),Vector3(0.95,0.8,0.8),Color("a98a96"))
		art.use(Tiles.PAINTED)
		if i%2: art.oval(Vector3(x,3.8,-0.15),Vector3.ONE*0.42,Props.GOLD,6,4)
		else: Props.lantern(art,Vector3(x,3.4,-0.15),1.0)
		if i%4==1: art.sign(Vector3(0,1.55,-0.18),6.2,(i/4)%8,Basis(UP,PI))
		elif i%4==3:
			for side in [-1,1]:
				var c := Vector3(side*3.0,1.5,-0.17)
				art.picture(c+Vector3(0.7,-0.93,0),c+Vector3(-0.7,-0.93,0),c+Vector3(-0.7,0.93,0),c+Vector3(0.7,0.93,0),Tiles.POSTER_DOG+(i/4+side)%4)
		else: art.disc(Vector3(0,1.5,-0.18),0.85,Tiles.GAUGE,Props.TARGET,12,Basis(Vector3.RIGHT,-PI/2))
		# In lengths, so those out of view are skipped.
		if i%16==15: art.flush(layout_root,"Boundary",false)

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
		# Lamps up both edges and a flag either side of the lip.
		for side in [-1,1]:
			for k in 7: art.bulb(_on_kick(side*(Grounds.KICK_HALF-0.2),1.5+k*2.6)+UP*0.08,0.16)
			var post := _on_kick(side*(Grounds.KICK_HALF+0.15),Grounds.KICK_LENGTH-0.3)
			art.frame = Transform3D(Basis.IDENTITY,frame*post)
			Props.flag(art,-UP,4.2,Props.BRICK if side<0 else Props.TEAL,1.7)
			art.frame = frame
	art.flush(layout_root,"Jump ramps",false)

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
	layout_root.add_child(area)

func _trigger() -> Area3D:
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = 2
	return area

func _is_wizard(body:Node3D) -> bool:
	return body is CharacterBody3D and body.is_in_group("wizard")

func _strikers():
	for i in strikers.size():
		var from:Vector3 = strikers[i][0]
		var to:Vector3 = strikers[i][3]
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
		layout_root.add_child(area)
		# The tower stands behind the plate, facing the hill it aims for.
		var hue:Color = grounds.stands[strikers[i][1]].hue
		art.place(from,atan2(from.x-to.x,from.z-to.z))
		var post := Vector3(0,0,4.2)
		Props.striker(art,post,hue,STRIKER_REACH)
		var tower := BoxShape3D.new()
		tower.size = Vector3(1.8,14,1)
		var spot := art.frame*post
		_collider(solid,tower,spot+UP*6.5,atan2(from.x-to.x,from.z-to.z))
	art.flush(layout_root,"High strikers")

# Launch velocity that lands on the target under the controller's gravity.
static func lob(from:Vector3, to:Vector3) -> Vector3:
	const GRAVITY := 26.0
	var flat := Vector3(to.x-from.x,0,to.z-from.z)
	var seconds := clampf(flat.length()/33.0,2.6,3.6)
	return flat/seconds+UP*((to.y-from.y+0.6)/seconds+GRAVITY*0.5*seconds)

func _springs():
	for i in pads.size():
		pads[i].y = ground_height(pads[i])
		var area := _trigger()
		area.position = pads[i]
		var shape := CylinderShape3D.new()
		shape.radius = 1.8
		shape.height = 0.62
		_collider(area,shape,UP*0.22)
		area.body_entered.connect(_launch)
		layout_root.add_child(area)
	art.use(Tiles.METAL)
	art.lathe(Vector3.ZERO,[Vector2(2.2,-0.3),Vector2(2.2,0.02),Vector2(2.05,0.12),Vector2(1.72,0.12),Vector2(1.72,0.04)],Props.INK,16)
	for i in 8: art.box(_rad(TAU*(i+0.5)/8)*2.13+UP*0.02,Vector3(0.34,0.2,0.16),Props.GOLD,Basis(UP,TAU*(i+0.5)/8))
	art.disc(UP*0.16,1.74,Tiles.GAUGE,Props.TARGET,16)
	_repeat("Springs")
	for i in 8: art.bulb(_rad(TAU*i/8)*1.88+UP*(0.3 if i%2 else 0.0),0.17)
	for i in 3: art.hoop(UP*(0.9+i*0.45),1.05-i*0.28,0.05,[Props.GOLD,Props.CREAM,Color("7ff0e6")][i],12,3,Basis(Vector3.RIGHT,PI/2))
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
	layout_root.add_child(node)
	return node

func _launch(body: Node3D):
	if _is_wizard(body): body.velocity.y = PAD_LIFT
