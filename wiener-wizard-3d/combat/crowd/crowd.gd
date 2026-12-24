extends Node3D

const Models = preload("models.gd")
const R = preload("../rules.gd")
const POSES = [Models.KID, Models.PUNK, Models.GREEN, Models.RED, Models.BILL, Models.COOK]
# Half the crowd wears the second look for its type. Bosses have their own.
const REGULARS = [Models.STICKY, Models.KAREN, Models.FAN, Models.BRO]

var batches:Array[MultiMesh] = []
var counts := PackedInt32Array()
var _planes:Array[Plane] = []

func setup(cap:int):
	for pose in Models.SCENES.size():
		_batch(Models.merge(pose),cap)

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
	var camera = get_viewport().get_camera_3d()
	if camera:
		_planes = camera.get_frustum()
	else:
		_planes.clear()

func finish():
	for i in batches.size(): batches[i].visible_instance_count = counts[i]

static func pose_for(e) -> int:
	# Wind and action are shared by the host and interpolated peers.
	# So are IDs, which pick the look without another byte on the wire. Two bits
	# keep spawners that cycle through the types from repeating one look each.
	var regular:bool = e.type<R.BILL and (e.id^(e.id>>2))&1==1
	if e.type==R.CHARGER and e.action==R.RUSH and e.wind<=0:
		return Models.KAREN_LUNGE if regular else Models.LUNGE
	return REGULARS[e.type] if regular else POSES[e.type]

static func stretch(e,dt:float) -> float:
	var delta:Vector3 = e.pos - e.get("stride_pos",e.pos)
	e.stride_pos = e.pos
	if e.ice>0 or e.wind>0 or e.action==R.RUSH:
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

func draw_enemy(e,dt:float):
	var pose := pose_for(e)
	var height := stretch(e,dt)
	var width := 1.0/sqrt(height)
	var size:float = R.SIZE[e.type]
	var scale3 := Vector3(width,height,width)*size
	# MultiMesh only culls whole batches. Reject offscreen bodies individually.
	var center:Vector3 = e.pos + Vector3.UP*0.95*scale3.y
	var radius:float = (2.6 if pose in [Models.LUNGE,Models.KAREN_LUNGE] else 1.55)*size
	for plane in _planes:
		if plane.distance_to(center)>radius: return
	var transform3 := Transform3D(Basis(Vector3.UP,e.face+PI).scaled_local(scale3),e.pos)
	var data := Color(float(e.flash>0),float(e.ice>0),0,0)
	var batch = batches[pose]
	var index = counts[pose]
	batch.set_instance_transform(index,transform3)
	batch.set_instance_custom_data(index,data)
	counts[pose] += 1
