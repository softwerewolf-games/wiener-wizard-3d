extends Node3D

const Models = preload("models.gd")
const R = preload("../rules.gd")
const POSES = [Models.KID, Models.PUNK, Models.GREEN, Models.RED, Models.BILL, Models.COOK]
# Half the crowd wears the second look for its type. Bosses have their own.
const REGULARS = [Models.STICKY, Models.KAREN, Models.FAN, Models.BRO]

var batches:Array[MultiMesh] = []
var counts := PackedInt32Array()
var _planes:Array[Plane] = []
var ice:MultiMesh
var ice_count := 0
var spans:Array[Vector3] = [] # Half width, height and half depth of each pose.
var chunks := []
var paints:Array[ShaderMaterial] = []
const MAX_CHUNKS = 96

func setup(cap:int):
	for pose in Models.SCENES.size():
		var mesh := Models.merge(pose)
		var box := mesh.get_aabb()
		spans.append(Vector3(box.size.x*0.5,box.end.y,box.size.z*0.5))
		paints.append(mesh.surface_get_material(0))
		_batch(mesh,cap)
	_batch(_block(),cap+MAX_CHUNKS)
	ice = batches.pop_back()
	counts.remove_at(counts.size()-1)
	paints.append(ice.mesh.surface_get_material(0))

# Called once the shared noise exists.
func dress(cloud:Texture2D):
	for paint in paints: paint.set_shader_parameter("cloud",cloud)

# A rough seven-sided block, one unit wide and tall, with its base at zero.
func _block() -> ArrayMesh:
	const SIDES = 7
	const LEVELS = [Vector2(1.02,-0.03),Vector2(1.12,0.42),Vector2(0.96,0.86),Vector2(0.5,1.1)]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var point := func(level:int,i:int) -> Vector3:
		i %= SIDES
		var wobble := 1.0+0.1*sin(i*4.1+level*2.3)
		var angle := (i+0.35*sin(level*5.0+i*1.9))*TAU/SIDES
		return Vector3(cos(angle)*LEVELS[level].x*wobble,LEVELS[level].y+0.05*sin(i*2.7+level),sin(angle)*LEVELS[level].x*wobble)
	for level in LEVELS.size()-1:
		for i in SIDES:
			for corner in [[0,0],[0,1],[1,0],[0,1],[1,1],[1,0]]: tool.add_vertex(point.call(level+corner[0],i+corner[1]))
	for i in SIDES:
		tool.add_vertex(point.call(LEVELS.size()-1,i))
		tool.add_vertex(point.call(LEVELS.size()-1,i+1))
		tool.add_vertex(Vector3(0,1.16,0))
	var mesh := tool.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("ice.gdshader")
	mat.render_priority = 1
	mesh.surface_set_material(0,mat)
	return mesh

func _put_ice(where:Transform3D,opacity:float,seed_value:float):
	if ice_count>=ice.instance_count: return
	ice.set_instance_transform(ice_count,where)
	ice.set_instance_custom_data(ice_count,Color(opacity,seed_value,0,0))
	ice_count += 1

# The block bursts into tumbling pieces.
func shatter(pos:Vector3):
	for i in 8:
		if chunks.size()>=MAX_CHUNKS: chunks.pop_front()
		var out := Vector3.RIGHT.rotated(Vector3.UP,i*2.4+pos.x)
		chunks.append({"pos":pos+out*0.5+Vector3.UP*(0.2+i*0.16),"vel":out*(3.5+i%3)+Vector3.UP*(3.0+i%4),
			"floor":pos.y-0.95,"axis":Vector3(sin(i*2.1),0.4,cos(i*1.3)).normalized(),"size":0.24+0.09*(i%3),"age":0.0,"seed":i*0.31})

func _tumble(dt:float):
	for i in range(chunks.size()-1,-1,-1):
		var c = chunks[i]
		c.age += dt
		if c.age>=0.9:
			chunks.remove_at(i)
			continue
		c.vel.y -= dt*19
		c.pos += c.vel*dt
		if c.pos.y<c.floor:
			c.pos.y = c.floor
			c.vel = Vector3(c.vel.x*0.5,absf(c.vel.y)*0.3,c.vel.z*0.5)
		var turn := Basis(c.axis,c.age*9+c.seed*7)
		_put_ice(Transform3D(turn.scaled_local(Vector3.ONE*c.size*(1-c.age*0.5)),c.pos),1.0-smoothstep(0.5,0.9,c.age),c.seed)

func _batch(mesh:Mesh,cap:int):
	var node := MultiMeshInstance3D.new()
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = mesh
	batch.instance_count = cap
	batch.visible_instance_count = 0
	node.multimesh = batch
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	batches.append(batch)
	counts.append(0)

func begin():
	counts.fill(0)
	ice_count = 0
	var camera = get_viewport().get_camera_3d()
	if camera:
		_planes = camera.get_frustum()
	else:
		_planes.clear()

func finish(clock:float,dt:float):
	_tumble(dt)
	for i in batches.size(): batches[i].visible_instance_count = counts[i]
	ice.visible_instance_count = ice_count
	for paint in paints: paint.set_shader_parameter("clock",clock)

static func pose_for(e) -> int:
	# Wind and action are shared by the host and interpolated peers.
	# So are IDs, which pick the look without another byte on the wire. Two bits
	# keep spawners that cycle through the types from repeating one look each.
	var regular:bool = e.type<R.BILL and (e.id^(e.id>>2))&1==1
	if e.type==R.CHARGER and e.action==R.RUSH and e.wind<=0:
		return Models.KAREN_LUNGE if regular else Models.LUNGE
	return REGULARS[e.type] if regular else POSES[e.type]

# Top of the taller look for a type, so markers hold still through a lunge.
func crown(type:int) -> float:
	var tall := spans[POSES[type]].y
	if type<REGULARS.size(): tall = maxf(tall,spans[REGULARS[type]].y)
	return tall*R.SIZE[type]

static func stretch(e,dt:float) -> float:
	var delta:Vector3 = e.pos - e.get("stride_pos",e.pos)
	e.stride_pos = e.pos
	if e.cube or e.wind>0 or e.action in [R.RUSH,R.LEAP]:
		e.stride_speed = 0.0
		return 1.0
	# Smooth 60 Hz position steps before measuring cadence. At high render
	# rates most frames have no movement, even during a full-speed chase.
	var travel:float = Vector2(delta.x,delta.z).length()/R.SIZE[e.type]
	var speed := lerpf(e.get("stride_speed",0.0),travel/maxf(dt,0.0001),1.0-exp(-dt*22.0))
	e.stride_speed = speed
	var phase:float = e.get("stride_phase",e.id*2.4)
	phase = fmod(phase + minf(speed*4.0,19.0)*dt,TAU)
	e.stride_phase = phase
	return 1.0 + 0.22*smoothstep(0.12,1.5,speed)*sin(phase)

func draw_enemy(e,dt:float,status:int):
	var pose := pose_for(e)
	var height := stretch(e,dt)
	var width := 1.0/sqrt(height)
	var size:float = R.SIZE[e.type]
	var scale3 := Vector3(width,height,width)*size
	# MultiMesh only culls whole batches. Reject offscreen bodies individually.
	var hop:float = e.get("hop",0.0)
	var foot:Vector3 = e.pos + Vector3.UP*R.LEAP_HEIGHT*4*hop*(1-hop)
	var center:Vector3 = foot + Vector3.UP*0.95*scale3.y
	var radius:float = (2.6 if pose in [Models.LUNGE,Models.KAREN_LUNGE] else 1.55)*size
	for plane in _planes:
		if plane.distance_to(center)>radius: return
	var transform3 := Transform3D(Basis(Vector3.UP,e.face+PI).scaled_local(scale3),foot)
	var data := Color(float(e.flash>0),1.0 if e.cube else (0.5 if e.ice else 0.0),status,fposmod(e.id*0.37,5.0))
	var batch = batches[pose]
	var index = counts[pose]
	batch.set_instance_transform(index,transform3)
	batch.set_instance_custom_data(index,data)
	counts[pose] += 1
	if e.cube:
		var span := spans[pose]*size
		_put_ice(Transform3D(Basis(Vector3.UP,e.face+PI).scaled_local(Vector3(maxf(span.x*0.82,span.z*0.8),span.y*1.02,maxf(span.z,span.x*0.6))),foot),1.0,data.a)
