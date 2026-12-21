extends Node3D

const R = preload("../rules.gd")
const Kit = preload("kit.gd")
const FieldPool = preload("field_pool.gd")
const Discharge = preload("discharge.gd")
const ARC_LIFE = 0.27
const TRAIL_TIME = 0.08
const MAX_BURSTS = 56
const DETAIL_RANGE_SQ = 32.0*32.0
const FLAT = Basis(Vector3.RIGHT,-PI/2)

class Batch extends MultiMeshInstance3D:
	var count := 0
	var peak := 0
	var dropped := 0

	func _init(source:Mesh, mat:ShaderMaterial, capacity:int):
		material_override = mat
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		multimesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_custom_data = true
		multimesh.mesh = source
		multimesh.instance_count = capacity
		multimesh.visible_instance_count = 0

	func put(pos:Vector3, basis:Basis, style:Color):
		if count>=multimesh.instance_count:
			dropped += 1
			return
		multimesh.set_instance_transform(count,Transform3D(basis,pos))
		multimesh.set_instance_custom_data(count,style)
		count += 1

	func finish(time:float):
		material_override.set_shader_parameter("clock",time)
		multimesh.visible_instance_count = count
		peak = maxi(peak,count)
		count = 0

class Trail:
	var type:int
	var tip:Vector3
	var length := 0.0
	var axis:Vector3
	var spent := 0.0

class Burst:
	var kind:String
	var pos:Vector3
	var type:int
	var radius:float
	var target:Vector3
	var age := 0.0
	var phase := 0.0

var grounds := FieldPool.new()
var heads:Batch
var strips:Batch
var bolts:Batch
var coronas:Batch
var warm_discharge := true
var accents:Batch
var trails := {}
var bursts:Array[Burst] = []
var free_bursts:Array[Burst] = []
var dropped_bursts := 0
var clock := 0.0
var view := Basis.IDENTITY
var eye := Vector3.ZERO

func setup(shot_limit:int, field_limit:int):
	for i in MAX_BURSTS: free_bursts.append(Burst.new())
	var kit := Kit.new()
	var ball := SphereMesh.new()
	ball.radial_segments = 12
	ball.rings = 6
	heads = Batch.new(ball,kit.material(preload("head.gdshader")),shot_limit)
	strips = Batch.new(QuadMesh.new(),kit.material(preload("ribbon.gdshader")),shot_limit*2)
	bolts = Batch.new(Discharge.new(),kit.material(preload("discharge.gdshader")),MAX_BURSTS)
	bolts.extra_cull_margin = 2.0
	var impact := kit.material(preload("discharge.gdshader"))
	impact.set_shader_parameter("contact",true)
	coronas = Batch.new(Discharge.new(true),impact,MAX_BURSTS)
	accents = Batch.new(QuadMesh.new(),kit.material(preload("accent.gdshader")),1024)
	for node in [grounds,heads,strips,bolts,coronas,accents]: add_child(node)
	grounds.setup(kit,field_limit)

func burst(kind:String, pos:Vector3, type:int, radius:float, target:=Vector3.ZERO):
	if free_bursts.is_empty():
		dropped_bursts += 1
		return
	var b:Burst = free_bursts.pop_back()
	# The host resolves damage immediately. Offset only the visual beats
	# using the diminishing power already carried by each independent link.
	b.age = 0.0
	if kind=="arc":
		b.age = -0.095*(1.0-radius)
		b.phase = fposmod(clock*17.9+pos.dot(Vector3(7.1,3.1,5.7)),TAU)
	b.kind = kind
	b.pos = pos
	b.type = type
	b.radius = radius
	b.target = target
	bursts.append(b)

func _ignite(pos:Vector3, radius:float):
	burst("ignite",pos+Vector3.UP*0.13,R.FIRE,radius)

func begin_frame(dt:float):
	clock += dt
	var camera := get_viewport().get_camera_3d()
	if camera:
		view = camera.global_basis
		eye = camera.global_position

func draw_frame(director, dt:float):
	grounds.sync(director.fields,director.terrain,clock,_ignite)
	for shot in director.shots.values():
		if shot.type<=R.GAS: _projectile(shot,dt)
	for id in trails.keys():
		if director.shots.has(id): continue
		var trail:Trail = trails[id]
		trail.spent += dt/TRAIL_TIME
		if trail.spent>=1.0: trails.erase(id)
		else: _tail(trail)
	for i in range(bursts.size()-1,-1,-1):
		var b := bursts[i]
		if b.age>=0: _impact(b)
		b.age += dt
		if b.age >= (ARC_LIFE if b.kind=="arc" else (0.2 if b.kind=="ray" else 0.55)):
			free_bursts.append(b)
			bursts.remove_at(i)
	for f in director.fields.values():
		if grounds.active.has(f.id) and eye.distance_squared_to(f.pos)<DETAIL_RANGE_SQ:
			_ambient(f,grounds.anchors.get(f.id, PackedVector3Array()))
	# GL compiles the material on its first visible draw. Prepare it on the
	# first rendered frame with one fully faded instance if no bolt is live.
	if warm_discharge and get_viewport().get_camera_3d():
		warm_discharge = false
		if bolts.count==0:
			bolts.put(eye-view.z,view.scaled(Vector3.ONE*0.01),Color(R.SHOCK,1,1,0))
	for batch in [heads,strips,bolts,coronas,accents]: batch.finish(clock)

# Called from the crowd pass, before draw_frame flushes the accent batch.
func status(e, size:float):
	if eye.distance_squared_to(e.pos)>DETAIL_RANGE_SQ: return
	if e.burn>0: _orbit(e,size,R.FIRE,0.71)
	if e.toxic>0: _orbit(e,size,R.GAS,0.5)
	if e.wet>0: _orbit(e,size,R.WATER,0.32)
	if e.oil>0: _orbit(e,size,R.GREASE,0.12)

func _orbit(e, size:float, type:int, height:float):
	for i in 2:
		var t := fposmod(clock*1.5+i*0.5+e.id*0.13,1.0)
		var direction := Vector3.RIGHT.rotated(Vector3.UP,i*PI+clock*3+type)
		var offset := direction*0.52+Vector3.UP*(height+0.53*t)
		_sprite(e.pos+offset*size,type,Kit.STYLES[type].shape,0.33*size,0.54*size,t)

func _sprite(pos:Vector3,type:int,shape:int,w:float,h:float,t:float,spin:=0.0,seed_value:=0.0):
	var basis := view
	if spin!=0.0: basis = view*Basis(Vector3.BACK,spin)
	accents.put(pos,basis.scaled_local(Vector3(w,h,1)),Color(type,shape,t,seed_value))

func _projectile(s,dt:float):
	var axis:Vector3 = s.vel.normalized()
	if axis==Vector3.ZERO: return
	var up := Vector3.RIGHT if absf(axis.y)>0.98 else Vector3.UP
	var facing := Basis.looking_at(axis,up)
	heads.put(s.pos,facing.scaled_local(Vector3(0.56,0.56,0.66)),Color(s.type,(s.id%31)*0.1,0))
	var style = Kit.STYLES[s.type]
	for side in [-1,1]:
		var offset := facing*Vector3(0.30*side,0,0).rotated(Vector3.BACK,clock*8)
		_sprite(s.pos+offset-axis*0.11,s.type,style.shape,0.32,0.60,0.0,clock*8)
	# Shots fly straight. Store the length actually observed on this peer
	# instead of allocating point arrays or projecting beyond the muzzle.
	var trail:Trail = trails.get(s.id)
	var distance:float = s.vel.length()*TRAIL_TIME
	if not trail or trail.spent>0 or trail.type!=s.type or trail.tip.distance_to(s.pos)>maxf(5,dt*80):
		if trails.size()>=heads.multimesh.instance_count*2 and not trail: return
		trail = Trail.new()
		trails[s.id] = trail
		trail.type = s.type
	else:
		trail.length = minf(distance,trail.length+maxf(0,axis.dot(s.pos-trail.tip)))
	trail.axis = axis
	trail.tip = s.pos
	_tail(trail)

func _tail(trail:Trail):
	var end := trail.tip-trail.axis*trail.length*(1.0-trail.spent)
	_strip(trail.tip,end,0.49,Color(trail.type,trail.spent,0))

func _strip(a:Vector3,b:Vector3,width:float,style:Color):
	var length := a.distance_to(b)
	if length<0.01: return
	var axis := (b-a)/length
	var side := axis.cross(eye-a).normalized()
	if side.length_squared()<0.5: side = axis.cross(view.x).normalized()
	if side.length_squared()<0.5: side = axis.cross(view.y).normalized()
	strips.put((a+b)*0.5,Basis(axis*length,side*width,axis.cross(side)),style)

# Local X spans the two hit positions. Displace the channel in its two
# perpendicular directions, independent of the camera and gameplay RNG.
func _arc(b:Burst):
	var t := b.age/ARC_LIFE
	var delta := b.target-b.pos
	if delta.length_squared()>0.000001:
		bolts.put(b.pos,Discharge.basis_for(delta,b.phase),Color(b.type,t,b.radius,b.phase))
	if eye.distance_squared_to(b.target)>DETAIL_RANGE_SQ: return
	var shell := Basis(Vector3.UP,b.phase+t*1.8).scaled(Vector3.ONE*(0.73+0.63*t))
	coronas.put(b.target,shell,Color(b.type,t,b.radius,b.phase))
	# Sparks travel in world space. Only their cross-section faces the eye.
	var size := (3.7+0.8*b.radius)*(1.0-t*t)
	_sprite(b.target,b.type,Kit.GLOW,size,size,t)
	if b.radius>0.99:
		_sprite(b.pos,b.type,Kit.GLOW,size*0.42,size*0.42,t)
	for i in 11:
		var angle := b.phase+i*2.4
		var direction := Vector3(cos(angle),sin(b.phase*3+i*1.8)+0.25,sin(angle)).normalized()
		var reach := 1.0+0.32*(i%4)
		var point := b.target+direction*(0.62+reach*t*(2.0-t))+Vector3.DOWN*0.64*t*t
		var motion := direction*reach*(1.0-t)+Vector3.DOWN*0.64*t
		var up := motion.normalized()
		var side := up.cross(eye-point).normalized()
		if side.length_squared()<0.5: continue
		var width := 0.142*(1.0-t*t)
		var basis := Basis(side*width,up*width*(2.1+motion.length()*1.7),side.cross(up))
		accents.put(point,basis,Color(b.type,Kit.SPARK,t))

func _impact(b:Burst):
	if b.kind=="ray":
		var fade := b.age/0.20
		if fade<1.0:
			var style := Color(b.type,fade,0)
			_strip(b.pos,b.target,b.radius*(1-fade),style)
			_strip(b.target,b.pos,b.radius*(1-fade),style)
		return
	if b.kind=="arc":
		_arc(b)
		return
	var t := b.age/0.55
	var seed_value := fposmod(b.pos.x+b.pos.z,1)
	if b.kind!="shard":
		if b.age<0.08 and b.kind!="ignite":
			var size := minf(3.0,b.radius*0.92)*(1.0+b.age*5.0)
			_sprite(b.pos,b.type,Kit.FLASH,size,size,b.age/0.08,seed_value)
		if b.kind=="ignite" and b.age<0.28 and eye.distance_squared_to(b.pos)<DETAIL_RANGE_SQ:
			var reach := b.radius*(1.0-pow(1.0-b.age/0.28,2))
			for i in 8:
				var point := b.pos+Vector3.RIGHT.rotated(Vector3.UP,i*PI/4)*reach
				_sprite(point+Vector3.UP*0.57,R.FIRE,Kit.FLAME,1.5,2.0,b.age/0.28,0,i*0.2)
		if b.age<0.25:
			var progress := b.age/0.25
			var width := 2*b.radius*(1.0-pow(1.0-progress,3))
			if width>0:
				accents.put(b.pos,FLAT.scaled_local(Vector3(width,width,1)),Color(b.type,Kit.RING,progress,seed_value))
	if b.kind=="ignite" or eye.distance_squared_to(b.pos)>DETAIL_RANGE_SQ: return
	var style = Kit.STYLES[b.type]
	var shape:int = Kit.SHARD if b.kind=="shard" else style.shape
	for i in 10:
		var angle := i*2.4+seed_value
		var offset := Vector3(cos(angle),0,sin(angle))*b.radius*(0.54+0.12*(i%4))*t*(2-t)
		offset.y = t*(2.8+i%3+style.drift)-4.9*t*t
		var size := (0.77+0.18*(i%3))*(1.0-0.8*t)
		_sprite(b.pos+offset,b.type,shape,size*0.67,size,t,angle+t*2,angle)

func _ambient(f, points:PackedVector3Array):
	var type:int = R.FIRE if f.type==R.INFERNO else f.type
	for i in points.size():
		var pos := points[i]
		var phase := fposmod(clock*1.35+i*0.31+f.id*0.17,1.0)
		var scale := maxf(0.01,sin(phase*PI))
		if type==R.FIRE:
			var h := 0.6+1.40*scale
			_sprite(pos+Vector3.UP*h*0.36,type,Kit.FLAME,1.32,h,phase*0.6,0,i*0.19)
		elif type==R.GAS:
			_sprite(pos+Vector3.UP*(0.25+phase*1.5),type,Kit.BUBBLE,scale*0.69,scale*0.69,phase)
		else:
			_sprite(pos+Vector3.UP*0.16,type,Kit.STAR,0.56*scale,0.29*scale,phase)
