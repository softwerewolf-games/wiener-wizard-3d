extends Node3D

const Grounds = preload("res://arena/grounds.gd")
const Paint = preload("res://arena/paint.gd")
const UP := Vector3.UP
const LEMON := Color("ffe868")
const WALLS := 128
const LONG_TRACK := Vector4(Grounds.SPOKE,29,19,3.55) # angle, radius, half-length, height
const SHORT_TRACK := Vector4(1.16,24,8,1.95)

var grounds := Grounds.new()
var art := Paint.new()
var solid := StaticBody3D.new()
var lights: MultiMeshInstance3D
var timer := 0.0

func _ready():
	_dusk()
	solid.name = "Midway"
	solid.collision_layer = 1
	solid.collision_mask = 2
	add_child(solid)
	_court()
	_routes()

func _process(dt: float):
	timer += dt
	lights.position.y = 0.24+0.16*sin(timer*4.6)

func _dusk():
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	# Leave headroom for the spell ramps and white enemy tells.
	env.background_color = Color("384469")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("abb5e3")
	env.ambient_light_energy = 0.48
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 0.54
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
	var ground := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("242940")
	mat.roughness = 1.0
	ground.mesh = grounds.build()
	solid.add_child(grounds.collider())
	ground.material_override = mat
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)
	var guard := BoxShape3D.new()
	var fence := Grounds.RADIUS+0.5
	guard.size = Vector3(2*fence*tan(PI/WALLS),48,1)
	for i in WALLS:
		var a := TAU*i/WALLS
		_collider(solid,guard,_rad(a)*fence+UP*22,a)
		art.place(_rad(a)*fence,a)
		art.box(UP*0.52,Vector3(guard.size.x,1.04,1),Color("484c52"))
	art.flush(self,"Boundary")

func _routes():
	var faces := PackedVector3Array()
	for i in 3:
		_track(faces,TAU*i/3,LONG_TRACK)
		_track(faces,TAU*i/3,SHORT_TRACK)
	var track := ConcavePolygonShape3D.new()
	track.set_faces(faces)
	_collider(solid,track)
	art.flush(self,"Raceways")
	var pads: Array[Vector3] = []
	for i in 3:
		pads.append(_rad(TAU*i/3+SHORT_TRACK.x)*14.2)
		pads.append(_rad(TAU*i/3+LONG_TRACK.x)*41)
		pads.append(_rad(TAU*i/3+SHORT_TRACK.x)*36)
	for ring in 4:
		var count := 6 if ring==0 else 12
		for i in count:
			var angle := Grounds.SPOKE+TAU*i/count
			pads.append(_rad(angle)*(Grounds.FIRST_LOOP+ring*Grounds.LOOP_STEP))
	for p in pads: _pad(p)
	_pad_mesh()
	_repeat("Springs",pads)
	for i in 8:
		var d := _rad(TAU*i/8)
		var h := UP*(0.3 if i%2 else 0.0)
		art.oval(d*1.85+h,Vector3(0.10,0.19,0.10),LEMON,5,2)
	lights = _repeat("Sparks",pads)

func _repeat(label:String,positions:Array[Vector3]) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.name = label
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = art.bake()
	batch.instance_count = positions.size()
	for i in positions.size():
		batch.set_instance_transform(i,Transform3D(Basis.IDENTITY,positions[i]))
	node.multimesh = batch
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

# Fast height estimate for systems that move on XZ without a physics body.
func ground_height(pos: Vector3) -> float:
	var radius := Vector2(pos.x,pos.z).length()
	if radius>Grounds.FIRST_LOOP: return grounds.height(pos)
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
func _track(faces: PackedVector3Array, sector: float, track: Vector4):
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
			var paint := Color("636580") if j in [1,9] else Color("454968")
			var a := prev[j-1]
			var b := prev[j]
			var c := row[j-1]
			art.tri(a,b,pos,paint)
			art.tri(a,pos,c,paint)
			faces.append_array(PackedVector3Array([a,pos,b,a,c,pos]))
		prev = row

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

func _pad_mesh():
	art.place()
	art.pipe(-UP*0.04,UP*0.12,1.8,Color("32c6b9"),24)

func _launch(body: Node3D):
	if body is CharacterBody3D and body.is_in_group("wizard"):
		body.velocity.y = 23.0
