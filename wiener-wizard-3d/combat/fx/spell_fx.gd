extends Node3D

const R = preload("../rules.gd")
const Kit = preload("kit.gd")
const Book = preload("../spellbook.gd")
const Arsenal = preload("../arsenal.gd")
const Brush = preload("brush.gd")
const Plates = preload("plates.gd")
const Props = preload("../props/props.gd")
const FieldPool = preload("field_pool.gd")
const Discharge = preload("discharge.gd")
const ARC_LIFE = 0.27
const TRAIL_TIME = 0.08
const MAX_BURSTS = 56
const MAX_STATUS_STAMPS = 420 # Leaves most of the stamp batch to spells.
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
	var width := 0.74
	var gap := 0.0 # Start behind a solid prop, not through its nose.

class Burst:
	var kind:String
	var pos:Vector3
	var type:int
	var radius:float
	var target:Vector3
	var age := 0.0
	var life := 0.0
	var phase := 0.0
	var spell:int
	var hue:int
	var ground:Vector3
	var slope:Basis

var kit:Kit
var status_stamps := 0
var grounds := FieldPool.new()
var hearth := preload("hearth.gd").new()
var gore := preload("gore.gd").new()
var pulls := [] # Blood on its way into a sausage: from, to, side, age, life
var heads:Batch
var strips:Batch
var bolts:Batch
var coronas:Batch
var warm_discharge := true
var accents:Batch
var slashes:Batch
var brush := Brush.new()
var plates := Plates.new()
var props := Props.new()
var post := ColorRect.new()
var pulse := 0.0
var pulse_pos := Vector3.ZERO
var trails := {}
var bursts:Array[Burst] = []
var free_bursts:Array[Burst] = []
var dropped_bursts := 0
var clock := 0.0
var view := Basis.IDENTITY
var eye := Vector3.ZERO
var view_extent := Vector2.ZERO

func setup(shot_limit:int, field_limit:int):
	for i in MAX_BURSTS: free_bursts.append(Burst.new())
	kit = Kit.new()
	var ball := SphereMesh.new()
	ball.radial_segments = 7
	ball.rings = 3
	heads = Batch.new(ball,kit.material(preload("head.gdshader")),shot_limit)
	strips = Batch.new(QuadMesh.new(),kit.material(preload("ribbon.gdshader")),shot_limit*2)
	bolts = Batch.new(Discharge.new(),kit.material(preload("discharge.gdshader")),MAX_BURSTS)
	bolts.extra_cull_margin = 2.0
	var impact := kit.material(preload("discharge.gdshader"))
	impact.set_shader_parameter("contact",true)
	coronas = Batch.new(Discharge.new(true),impact,MAX_BURSTS)
	accents = Batch.new(QuadMesh.new(),kit.material(preload("accent.gdshader")),1024)
	var wake := kit.material(preload("slash.gdshader"))
	wake.set_shader_parameter("heel",Plates.HEEL)
	slashes = Batch.new(preload("slash.gd").new(),wake,MAX_BURSTS)
	brush.batch = Batch.new(QuadMesh.new(),kit.material(preload("stamp.gdshader")),1536)
	brush.fragments = Batch.new(preload("fragments.gd").new(),kit.material(preload("fragments.gdshader")),MAX_BURSTS*4)
	brush.fragments.material_override.render_priority = 4
	brush.plates = plates
	brush.hearth = hearth
	plates.brush = brush
	plates.props = props
	plates.slashes = slashes
	for node in [props,gore,grounds,hearth,heads,strips,bolts,coronas,accents,slashes,brush.batch,brush.fragments]: add_child(node)
	grounds.setup(kit,field_limit)
	hearth.setup(kit)
	gore.setup(kit,grounds.material_override)
	# One pass below the HUD, even if several heavy hits coincide.
	add_child(post)
	post.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post.material = ShaderMaterial.new()
	post.material.shader = preload("impact_post.gdshader")
	post.hide()

func burst(kind:String, pos:Vector3, type:int, radius:float, target:=Vector3.ZERO, spell:=-1):
	# A fresh contact takes priority over lingering smoke or falling drops.
	if free_bursts.is_empty() and bursts[0].age>=0.55:
		free_bursts.append(bursts.pop_front())
	if free_bursts.is_empty():
		dropped_bursts += 1
		return
	var b:Burst = free_bursts.pop_back()
	# The host resolves damage immediately. Offset only the visual beats
	# using the diminishing power already carried by each independent link.
	b.age = 0.0
	b.phase = fposmod(pos.x*0.71+pos.z*0.37,TAU)
	b.spell = type if spell<0 else spell
	b.hue = Kit.ramp(b.spell)
	if kind=="arc":
		b.age = -0.095*(1.0-radius)
		b.phase = fposmod(clock*17.9+pos.dot(Vector3(7.1,3.1,5.7)),TAU)
	b.kind = kind
	b.pos = pos
	b.type = type
	b.radius = radius
	b.target = target
	b.life = ARC_LIFE if kind=="arc" else brush.lifetime(b)
	bursts.append(b)

# No blood follows the party to the next stage.
func mop():
	gore.reset()
	pulls.clear()

# Blood runs in from every pool a sausage drinks.
func drink(at:Vector3):
	var from:Array = gore.drink(at)
	var count := mini(36,from.size()*6)
	for i in count:
		var pool = from[i%from.size()]
		var out:Vector3 = pool[0]+Vector3.RIGHT.rotated(Vector3.UP,i*2.4)*pool[1]*(0.35+0.6*fposmod(i*0.618,1.0))
		pulls.append([out,at,1.0 if i%2 else -1.0,-0.02*(i%7),0.4+0.06*out.distance_to(at)])
	if pulls.size()>108: pulls = pulls.slice(pulls.size()-108)

func _pull(row, u:float) -> Vector3:
	var span:Vector3 = row[1]-row[0]
	var side:Vector3 = span.cross(Vector3.UP).limit_length(0.8)*row[2]
	return row[0]+span*u*u+side*sin(u*PI)+Vector3.UP*(0.16+0.7*u*u*u)

func _draw_pulls(dt:float):
	for row in pulls:
		row[3] += dt
		var u:float = row[3]/row[4]
		if u<=0 or u>=1 or not _in_view(row[0],6.0): continue
		var tip := _pull(row,u)
		var tail := _pull(row,maxf(0,u-0.2))
		var lean := (tip-tail)*view
		brush._stamp(brush.DROP,Kit.BLOOD,(tip+tail)*0.5,0.36,0.36+lean.length(),0,1,0.5,atan2(-lean.x,lean.y))
	pulls = pulls.filter(func(row): return row[3]<row[4])

func _ignite(pos:Vector3, radius:float):
	burst("ignite",pos+Vector3.UP*0.13,R.FIRE,radius)

func begin_frame(dt:float):
	clock += dt
	pulse = maxf(0,pulse-dt/0.26)
	var camera := get_viewport().get_camera_3d()
	view_extent = Vector2.ZERO
	if camera:
		view = camera.global_basis
		eye = camera.global_position
		var size := get_viewport().get_visible_rect().size
		var span := size.y if camera.keep_aspect==Camera3D.KEEP_HEIGHT else size.x
		view_extent = size*tan(deg_to_rad(camera.fov)*0.5)/maxf(span,1.0)
	brush.begin(view,eye,clock)
	status_stamps = 0

func _in_view(pos:Vector3, margin:float) -> bool:
	if view_extent==Vector2.ZERO: return true
	var offset := (pos-eye)*view
	var depth := margin-offset.z
	return depth>0 and absf(offset.x)<depth*view_extent.x+margin and absf(offset.y)<depth*view_extent.y+margin

func _place_impact(director,b:Burst):
	b.ground = b.pos
	b.ground.y = director._height(b.pos)+0.11
	b.slope = FLAT
	if b.radius>1.2 and director.terrain.is_valid():
		var foot := Vector3(b.pos.x,b.ground.y-0.11,b.pos.z)
		b.slope = director.Grounds.tilt(foot,director.terrain)*FLAT
	if pulse<=0 and b.kind=="blast" and b.radius>1.2 and (b.spell<=R.GAS or Book.SPELLS[b.spell].kind in ["Strike","Explosive"]):
		var camera := get_viewport().get_camera_3d()
		if camera and eye.distance_squared_to(b.pos)<24*24 and camera.is_position_in_frustum(b.pos):
			pulse_pos = b.pos
			pulse = 1.0

func _finish_post():
	var camera := get_viewport().get_camera_3d()
	post.visible = camera!=null
	if not post.visible: return
	# Work on the chunky pixels of a retro 3D view. Smoothly scaled views have no grid.
	var view3d := get_viewport()
	var chunky := view3d.scaling_3d_mode==Viewport.SCALING_3D_MODE_NEAREST
	post.material.set_shader_parameter("cell",maxf(1.0,roundf(1.0/view3d.scaling_3d_scale)) if chunky else 1.0)
	if pulse<=0 or camera.is_position_behind(pulse_pos):
		post.material.set_shader_parameter("strength",0.0)
		return
	var uv := camera.unproject_position(pulse_pos)/get_viewport().get_visible_rect().size
	post.material.set_shader_parameter("origin",uv)
	post.material.set_shader_parameter("strength",pulse)

func draw_frame(director, dt:float):
	gore.advance(clock)
	grounds.sync(director.fields,director.terrain,clock,dt,_ignite)
	hearth.sync(director.fields,grounds.active,clock)
	for shot in director.shots.values():
		if shot.type<=R.GAS: _projectile(shot,dt)
		elif shot.type==R.PAN and _in_view(shot.pos,2.0): plates.blade(shot)
	for id in trails.keys():
		if director.shots.has(id): continue
		var trail:Trail = trails[id]
		trail.spent += dt/TRAIL_TIME
		if trail.spent>=1.0: trails.erase(id)
		else: _tail(trail)
	for i in range(bursts.size()-1,-1,-1):
		var b := bursts[i]
		if b.age==0 and b.kind in ["blast","shard","ignite"]: _place_impact(director,b)
		# Keep aging offscreen contacts. Beams can cross the entire view.
		if b.age>=0 and (b.kind not in ["blast","ignite","shard"] or _in_view(b.pos,b.radius*1.5+2.0)):
			_impact(b)
		b.age += dt
		if b.age>=b.life:
			free_bursts.append(b)
			bursts.remove_at(i)
	_draw_pulls(dt)
	hearth.draw(brush,_in_view,DETAIL_RANGE_SQ)
	for f in director.fields.values():
		# The wall can cross the view even when its centre is offscreen.
		if f.type==R.FIRE_WAVE:
			_wall(director,f)
			continue
		if not _in_view(f.pos,f.radius+2.0): continue
		if f.type>=Arsenal.OBJECT: plates.construct(f,f.type-Arsenal.OBJECT)
		elif grounds.active.has(f.id) and eye.distance_squared_to(f.pos)<DETAIL_RANGE_SQ:
			_ambient(f,grounds.active[f.id].anchors)
	# GL compiles the material on its first visible draw. Prepare it on the
	# first rendered frame with one fully faded instance if no bolt is live.
	if warm_discharge and get_viewport().get_camera_3d():
		warm_discharge = false
		if bolts.count==0:
			bolts.put(eye-view.z,view.scaled(Vector3.ONE*0.01),Color(R.SHOCK,1,1,0))
	for batch in [heads,strips,bolts,coronas,accents,slashes,brush.batch,brush.fragments]: batch.finish(clock)
	props.finish()
	_finish_post()

func _wall(director,f):
	var side := Vector3.RIGHT.rotated(Vector3.UP,f.face)
	for i in range(-25,26):
		var along := i*R.WALL/25
		if R.gap(along,f.radius): continue
		var foot:Vector3 = f.pos+side*along
		foot.y = director.Grounds.drape(f.pos,foot,director._height(foot))
		if not _in_view(foot,3.0): continue
		var phase := fposmod(clock*1.5+i*0.37,1.0)
		var h := 2.2+0.4*sin(clock*13+i*4)
		brush._stamp(Brush.FLAME,R.FIRE,foot+Vector3.UP*h*0.45,2.8,h,phase)
		brush._stamp(Brush.FLAME,R.FIRE,foot+Vector3.UP*0.42,2.6,1.1,fposmod(phase+0.5,1.0),1,1.25)

func rush(e):
	if not _in_view(e.pos,6.0): return
	var facing := Basis(Vector3.UP,e.face)
	for side in [-1,1]:
		for i in 4:
			var phase := fposmod(clock*2.0+i*0.31,1.0)
			var at:Vector3 = e.pos+facing*Vector3(side*1.55,0.8,0.95*i)
			brush._stamp(Brush.FLAME,R.FIRE,at,2.0,2.4-i*0.4,phase,1-i*0.2)

func landing_mark(frame:Transform3D,radius:float):
	if not _in_view(frame.origin,R.LEAP_BLAST*2): return
	var tilt := frame.basis*FLAT*Basis(Vector3.BACK,clock*5)
	for i in 2:
		brush._floor(Brush.SWIPE,Kit.GRISTLE,frame*(Vector3.UP*0.12),radius*2,0,0.9,tilt*Basis(Vector3.BACK,i*PI))

# One number for the body shaders, bit for bit as status.gdshaderinc reads it.
static func mask(e) -> int:
	return int(e.burn>0) | int(e.wet>0)<<1 | int(e.oil>0)<<2 | int(e.toxic>0)<<3 \
		| int(e.shock>0)<<4 | int(e.get("goo",0)>0 or e.get("stuck",0)>0)<<5

# Lay the same film over every mesh of a costume.
func dress(p:Node3D, body:Dictionary):
	if body.is_empty():
		if not p.has_meta("coat"): return
		for mesh in p.get_meta("coat")[1]:
			if is_instance_valid(mesh): mesh.material_overlay = null
		p.remove_meta("coat")
		return
	if not p.has_meta("coat") or not is_instance_valid(p.get_meta("coat")[1][0]):
		var film := kit.material(preload("coat.gdshader"))
		# The black outline shells stay clean. Each film costs a draw call.
		var meshes := p.find_children("*","MeshInstance3D",true,false).filter(func(m): return not m.name.ends_with("_Ink"))
		for mesh in meshes: mesh.material_overlay = film
		p.set_meta("coat",[film,meshes])
	var paint:ShaderMaterial = p.get_meta("coat")[0]
	paint.set_shader_parameter("mask",float(mask(body)|int(body.ice>0)<<6))
	paint.set_shader_parameter("foot",body.pos)
	paint.set_shader_parameter("clock",clock)

# Close-up detail around a body. The film on the body itself shows at any range.
# Called from the crowd pass, before draw_frame flushes the batches.
func status(e, size:float):
	if eye.distance_squared_to(e.pos)>DETAIL_RANGE_SQ or not _in_view(e.pos,size*2): return
	if e.toxic>0: _orbit(e,size,R.GAS,0.5)
	if e.get("ice",0)>0: _orbit(e,size,R.SNOW,0.6)
	if status_stamps>=MAX_STATUS_STAMPS: return
	# Bring the sprites round to the near side so the body does not hide them.
	var pos:Vector3 = e.pos
	var near := Vector3(eye.x-pos.x,0,eye.z-pos.z).normalized()*0.6*size
	var seed_value:float = e.id*0.37
	if e.burn>0:
		status_stamps += 5
		# Low licks that overlap across the body, over the charred film. Tall
		# ones would stand beside it like candles.
		for i in 5:
			var t := fposmod(clock*1.1+i*0.37+seed_value,1.0)
			var lick := 0.5+0.5*sin(clock*5.0+i*2.1+seed_value*9)
			var h := 0.62+0.3*lick
			var at := view.x*(i-2)*0.24+Vector3.UP*(0.12+0.5*(i%2)+0.42*h)
			brush._stamp(Brush.FLAME,R.FIRE,pos+near+at*size,1.75*size,h*size,t,1,0.62+0.1*lick)
	if e.wet>0:
		status_stamps += 2
		for i in 2: _drip(pos+near,size,R.WATER,seed_value+i*0.5,1.3)
	if e.oil>0:
		status_stamps += 2
		for i in 2: _drip(pos+near,size,R.GREASE,seed_value+0.25+i*0.5,0.6)
	if e.get("goo",0)>0 or e.get("stuck",0)>0:
		status_stamps += 4
		brush._floor(Brush.SPLAT,Kit.STICKY,pos+Vector3.UP*0.09,2.3*size,0,0.85)
		for i in 3:
			var out := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/3+seed_value)
			var pull := 0.75+0.12*sin(clock*4+i*2)
			brush._link(Brush.RIBBON,Kit.STICKY,pos+out*size+Vector3.UP*0.1,pos+(out*0.35+Vector3.UP*pull)*size,0.3*size,0,0.95)
	if e.get("shock",0)>0:
		status_stamps += 2
		var beat := floorf(clock*14)
		for i in 2:
			var turn := beat*2.4+i*PI+seed_value
			var from := Vector3(cos(turn)*0.75,0.3+0.35*i,sin(turn)*0.75)
			var to := Vector3(cos(turn+2.0)*0.7,1.75-0.3*i,sin(turn+2.0)*0.7)
			brush._link(Brush.BOLT,R.SHOCK,pos+near+from*size,pos+near+to*size,0.95*size,fposmod(beat*0.17,0.6),1)

func _drip(pos:Vector3, size:float, hue:int, phase:float, speed:float):
	var t := fposmod(clock*speed+phase,1.0)
	var out := Vector3.RIGHT.rotated(Vector3.UP,floorf(clock*speed+phase)*2.4+phase*9)*0.62
	brush._stamp(Brush.DROP,hue,pos+(out+Vector3.UP*(1.35*(1-t*t)+0.08))*size,0.24*size,0.42*size,0,1,1.1)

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
	var spell:int = s.get("visual",s.get("spell",s.type))
	var hue := Kit.ramp(spell)
	if not Plates.SHOTS.has(spell):
		var up := Vector3.RIGHT if absf(axis.y)>0.98 else Vector3.UP
		heads.put(s.pos,Basis.looking_at(axis,up).scaled_local(Vector3(0.48,0.48,0.58)),Color(hue,(s.id%31)*0.1,0))
	if _in_view(s.pos,3.0): plates.projectile(s,spell,hue,axis)
	# Shots fly straight. Store the length actually observed on this peer
	# instead of allocating point arrays or projecting beyond the muzzle.
	var trail:Trail = trails.get(s.id)
	# Remote velocities carry unit directions only.
	var speed:float = s.vel.length() if s.has("caster") else (15.3 if spell==Book.BACKSPLASH else 36.0)
	var distance:float = speed*TRAIL_TIME
	if not trail or trail.spent>0 or trail.type!=hue or trail.tip.distance_to(s.pos)>maxf(5,dt*80):
		if trails.size()>=heads.multimesh.instance_count*2 and not trail: return
		trail = Trail.new()
		trails[s.id] = trail
		trail.type = hue
		trail.width = plates.streak(spell)*(0.7 if Plates.SHOTS.has(spell) else 1.0)
		trail.gap = 0.55 if Plates.SHOTS.has(spell) else 0.0
	else:
		trail.length = minf(distance,trail.length+maxf(0,axis.dot(s.pos-trail.tip)))
	trail.axis = axis
	trail.tip = s.pos
	_tail(trail)

func _tail(trail:Trail):
	if trail.width<=0: return
	var end := trail.tip-trail.axis*trail.length*(1.0-trail.spent)
	if trail.length*(1.0-trail.spent)<=trail.gap: return
	_strip(trail.tip-trail.axis*trail.gap,end,trail.width,Color(trail.type,trail.spent,0))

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
	brush.arc(b,t)
	var shell := Basis(Vector3.UP,b.phase+t*1.8).scaled(Vector3.ONE*(0.73+0.63*t))
	coronas.put(b.target,shell,Color(b.type,t,b.radius,b.phase))
	# Drops travel in world space. Only their cross-section faces the eye.
	var size := (3.7+0.8*b.radius)*(1.0-t*t)
	_sprite(b.target,b.type,Kit.GLOW,size,size,t)
	if b.radius>0.99:
		_sprite(b.pos,b.type,Kit.GLOW,size*0.42,size*0.42,t)
	# The bolt can cross the screen even when every spark is out of view.
	if not _in_view(b.target,4.0): return
	for i in 11:
		var angle := b.phase+i*2.4
		var direction := Vector3(cos(angle),sin(b.phase*3+i*1.8)+0.25,sin(angle)).normalized()
		var reach := 1.0+0.32*(i%4)
		var point := b.target+direction*(0.62+reach*t*(2.0-t))+Vector3.DOWN*0.64*t*t
		var motion := direction*reach*(1.0-t)+Vector3.DOWN*0.64*t
		var up := motion.normalized()
		var side := up.cross(eye-point).normalized()
		if side.length_squared()<0.5: continue
		# Gobs of mustard, a few of them big.
		var width := (0.2+0.05*(i%4))*(1.0-t*t)
		var basis := Basis(side*width,up*width*(1.4+motion.length()*0.6),side.cross(up))
		accents.put(point,basis,Color(b.type,Kit.DROP,t))

func _impact(b:Burst):
	if b.kind in ["ray","sweep","spin","pour"]:
		var fade := b.age/b.life
		if fade<1.0:
			var core := plates.line(b,fade)
			if core: _strip(b.pos,b.target,b.radius*(1-fade),Color(b.hue,fade,0))
		return
	if b.kind=="arc":
		_arc(b)
		return
	brush.impact(b)

func _ambient(f, points:PackedVector3Array):
	if f.type in [R.BLOOD,R.CRUST,R.INFERNO]: return # Fire is drawn by the hearth.
	var type:int = FieldPool.RAMP.get(f.type,f.type)
	for i in points.size():
		var pos := points[i]
		var phase := fposmod(clock*1.35+i*0.31+f.id*0.17,1.0)
		var scale := maxf(0.01,sin(phase*PI))
		if type==R.GAS:
			_sprite(pos+Vector3.UP*(0.25+phase*1.5),type,Kit.BUBBLE,scale*0.69,scale*0.69,phase)
		else:
			_sprite(pos+Vector3.UP*0.16,type,Kit.STAR,0.56*scale,0.29*scale,phase)
