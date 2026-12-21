extends Node3D
const R = preload("res://combat/rules.gd")
const Paint = preload("res://arena/paint.gd")
const Book = preload("res://combat/spellbook.gd")
const Arsenal = preload("arsenal.gd")
const INK = Color("321e42")
const WHITE = Color("fff6dc")
const RED = Color("ec2943")
const SUN = Color("ffcf39")
const MINT = Color("41fee1")
const DENIM = Color("264080")
const SHIRT = [Color("12b6bc"),RED,Color("9e4bc9"),Color("ff921b"),Color("eb3843"),WHITE]
const SKIN = [Color("ffb585"),Color("c87150"),Color("ffc696"),Color("975237")]
const HAIR = [Color("703243"),Color("422939"),Color("f98329"),Color("2b2032")]

enum { BOX, BALL, DISC, RING, SPIKE, LIGHT, WALKERS }
var director
var spell_fx := preload("fx/spell_fx.gd").new()
var batches:Array[MultiMesh] = []
var counts := PackedInt32Array()
var frame := Transform3D.IDENTITY
var clock := 0.0
var sparks := []
var caption_node:Label3D
var caption_age := 0.0

func setup(source):
	director = source
	add_child(spell_fx)
	spell_fx.setup(source.MAX_SHOTS,source.MAX_FIELDS)
	var sphere = SphereMesh.new()
	sphere.radial_segments = 10
	sphere.rings = 6
	var disc = CylinderMesh.new()
	disc.radial_segments = 24
	disc.height = 1
	var hoop = TorusMesh.new()
	hoop.inner_radius = 0.925
	hoop.outer_radius = 1.0
	hoop.rings = 36
	hoop.ring_segments = 6
	var spike = CylinderMesh.new()
	spike.top_radius = 0
	spike.radial_segments = 6
	spike.height = 1
	var meshes = [BoxMesh.new(),sphere,disc,hoop,spike,BoxMesh.new()]
	var cap:int = source.MAX_MOBS
	var caps = [640,3*cap+512,64,2*cap+192,4*cap+384,10*cap+1152]
	var walker_material = ShaderMaterial.new()
	walker_material.shader = preload("res://combat/crowd.gdshader")
	for t in R.BILL:
		meshes.append(_walker_mesh(t))
		caps.append(cap)
	for i in meshes.size():
		var node = MultiMeshInstance3D.new()
		var mat = StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = 0.8
		if i in [RING,LIGHT]:
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		node.material_override = mat
		if i>=WALKERS: node.material_override = walker_material
		elif i not in [BOX,BALL]: node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var batch = MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = true
		batch.use_custom_data = i>=WALKERS
		batch.mesh = meshes[i]
		batch.instance_count = caps[i]
		# Compatibility multiplies vertex colors (including limb tags) by this tint.
		if i>=WALKERS:
			for j in cap: batch.set_instance_color(j,Color.WHITE)
		batch.visible_instance_count = 0
		node.multimesh = batch
		add_child(node)
		batches.append(batch)
		counts.append(0)
	caption_node = Label3D.new()
	caption_node.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	caption_node.font_size = 48
	caption_node.outline_size = 14
	caption_node.outline_modulate = INK
	caption_node.modulate = SUN
	caption_node.pixel_size = 0.012
	caption_node.visible = false
	add_child(caption_node)

func _part(kind:int,loc:Vector3,size:Vector3,color:Color,rot:=Basis.IDENTITY):
	var index = counts[kind]
	var batch = batches[kind]
	if index>=batch.instance_count: return
	batch.set_instance_transform(index,frame*Transform3D(rot.scaled_local(size),loc))
	batch.set_instance_color(index,color)
	counts[kind] += 1

func _line(a:Vector3,b:Vector3,width:float,color:Color,kind:=LIGHT):
	var d = b-a
	if d.length_squared()<0.0001: return
	var up = Vector3.RIGHT if absf(d.normalized().y)>0.98 else Vector3.UP
	_part(kind,(a+b)*0.5,Vector3(width,width,d.length()),color,Basis.looking_at(d,up))

func _ring(p:Vector3,r:float,color:Color):
	_part(RING,p,Vector3(r,0.68,r),color)

func _construct(f):
	var spell:int = f.type-Arsenal.OBJECT
	var entry = Book.SPELLS[spell]
	var color:Color = R.HUE[entry.style]
	var pos:Vector3 = f.pos+Vector3.UP*0.16
	match entry.kind:
		"Beam": return # The pulses themselves use the FX ribbon batch.
		"Orbit":
			_ring(pos,0.62,SUN)
			_ring(pos,0.47,WHITE)
		"Drift":
			for i in 6:
				var radius := 0.6+i*0.49
				_ring(pos+Vector3.UP*i*0.48,radius,color)
				_part(BALL,pos+Vector3.UP*i*0.48+Vector3.RIGHT.rotated(Vector3.UP,clock*7+i)*radius,Vector3.ONE*0.4,WHITE)
		"Trap":
			_ring(pos,1.8,color)
			for i in 8:
				_part(SPIKE,pos+Vector3.RIGHT.rotated(Vector3.UP,i*PI/4)*1.6,Vector3(0.42,0.68,0.42),color)
		"Deployable":
			_part(BOX,pos+Vector3.UP*0.4,Vector3(1.35,1,1),INK)
			_part(DISC,pos+Vector3.UP,Vector3(1.45,0.35,1.45),color)
			_ring(pos,f.radius,color)
		"Summon":
			var scale := 1.65 if spell==Book.GRISTLE_TANK else 1.0
			pos.y += scale*(0.9+sin(clock*5+f.id)*0.14)
			_part(BALL,pos,Vector3(1.2,1.35,1.2)*scale,color)
			_part(SPIKE,pos+Vector3.UP*scale*0.76,Vector3(1.1,0.9,1.1)*scale,INK)
			for side in [-1,1]:
				_part(BALL,pos+Vector3(0.21*side,0.13,0.54)*scale,Vector3.ONE*0.23*scale,WHITE)
			_ring(pos-Vector3.UP*scale*0.45,0.81*scale,MINT)

func draw_frame(dt:float):
	clock += dt
	counts.fill(0)
	spell_fx.begin_frame(dt)
	for e in director.enemies.values(): _human(e)
	frame = Transform3D.IDENTITY
	for f in director.fields.values():
		if f.type>=Arsenal.OBJECT: _construct(f)
		elif f.type==R.FIRE_WAVE:
			frame = Transform3D(Basis(Vector3.UP,f.face),f.pos)
			_wave(f.radius,true)
			frame = Transform3D.IDENTITY
	spell_fx.draw_frame(director,dt)
	for s in director.shots.values():
		if s.type>R.GAS: _missile(s)
	for item in director.drops.values(): _loot(item)
	_particles(dt)
	for i in batches.size(): batches[i].visible_instance_count = counts[i]

# Bake once per archetype. The shader animates tagged vertices, so a
# whole walker takes one transform regardless of how many limbs it has.
func _walker_mesh(t:int) -> ArrayMesh:
	var art = Paint.new()
	var width := 1.33 if t==R.BRUTE else 1.0
	var shirt:Color = SHIRT[t]
	if t==R.GRUNT: shirt.a = 0.6 # palette swap
	var leg := Color(DENIM,0.2)
	var arm := Color(SKIN[0],0.4)
	var face := Color(SKIN[0],0.8)
	art.oval(Vector3(0,0.91,0),Vector3(0.41*width,0.49,0.36*width),shirt,8,4)
	art.pipe(Vector3(0,0.42,0),Vector3(0,0.65,0),0.31*width,DENIM,8,0.36*width)
	for side in [-1,1]:
		var x:float = side*0.186*width
		art.box(Vector3(x,0.35,0),Vector3(0.21,0.49,0.21),leg)
		art.box(Vector3(x,0.115,-0.06),Vector3(0.30,0.23,0.44),Color(INK,0.2))
		var shoulder := Vector3(2*x,1.12,0)
		var hand := shoulder+Vector3(0.10*side,0.07,-0.54)
		art.oval(shoulder,Vector3.ONE*0.18,shirt,6,3)
		art.pipe(shoulder,hand,0.10,arm,5,0.09,false)
		art.oval(hand,Vector3.ONE*(0.18 if t==R.BRUTE else 0.14),arm,6,3)
	var head := Vector3(0,1.48,-0.08)
	art.oval(head,Vector3(0.43,0.44,0.41),face,8,4)
	art.oval(head+Vector3(0,0.235,0.05),Vector3(0.45,0.24,0.42),HAIR[1],8,3)
	var mouth := head+Vector3(0,-0.144,-0.35)
	art.oval(mouth,Vector3(0.24,0.17,0.08),INK,8,4)
	art.box(mouth+Vector3(0,0.08,-0.065),Vector3(0.283,0.067,0.044),WHITE)
	art.box(mouth+Vector3(0,-0.085,-0.064),Vector3(0.19,0.06,0.04),RED)
	for side in [-1,1]:
		var eye := head+Vector3(0.139*side,0.074,-0.36)
		art.oval(eye,Vector3(0.12,0.13,0.072),WHITE,6,4)
		art.box(eye+Vector3(-side*0.023,0,-0.061),Vector3(0.085,0.13,0.048),INK)
		art.box(eye+Vector3(0,0.105,-0.05),Vector3(0.244,0.057,0.052),INK,Basis(Vector3.BACK,side*0.24))
	match t:
		R.GRUNT:
			art.pipe(head+Vector3.UP*0.26,head+Vector3.UP*0.43,0.435,shirt,8,0.37)
			art.box(head+Vector3(0,0.273,-0.377),Vector3(0.66,0.054,0.39),SUN)
		R.CHARGER:
			art.oval(head+Vector3.UP*0.27,Vector3(0.51,0.32,0.49),RED,8,4)
			art.box(head+Vector3.UP*0.417,Vector3(0.16,0.3,0.83),WHITE)
			for side in [-1,1]:
				art.box(head+Vector3(side*0.407,0,0),Vector3(0.19,0.41,0.34),RED)
		R.SPITTER:
			for i in 4:
				var base := head+Vector3(0,0.27,i*0.16-0.24)
				art.pipe(base,base+Vector3.UP*0.46,0.14,Color("b4ff43"),5,0)
			art.oval(mouth+Vector3.FORWARD*0.12,Vector3.ONE*0.125,R.HUE[R.GLOB],6,3)
		R.BRUTE:
			art.pipe(head+Vector3.UP*0.155,head+Vector3.UP*0.335,0.53,SUN,8)
			art.oval(head+Vector3.UP*0.32,Vector3(0.45,0.22,0.45),SUN,8,3)
	return art.bake()

func _human(e):
	var t:int = e.type
	var scale_factor:float = R.SIZE[t]
	var pivot = Basis(Vector3.UP,e.face)
	frame = Transform3D(pivot,e.pos)
	var frozen = e.ice>0
	var winding = e.wind>0
	if winding: _warning(e)
	var beat:float = e.id*1.9+clock*(10.5 if t==R.CHARGER else 7.4)
	var stride = 0.0 if frozen or winding else sin(beat)
	frame.basis = pivot.scaled_local(Vector3.ONE*scale_factor)
	if t<R.BILL:
		var kind = WALKERS+t
		var index = counts[kind]
		batches[kind].set_instance_transform(index,frame)
		var tint = 2 if e.flash>0 else (1 if frozen else 0)
		batches[kind].set_instance_custom_data(index,Color(stride,float(winding),tint,(e.id>>1)%4))
		counts[kind] += 1
	else:
		_boss(e,t,stride,winding,frozen)
	_status(e,frozen)

func _boss(e,t:int,stride:float,winding:bool,frozen:bool):
	var bob = 0.08*absf(stride)
	var width = 1.33
	var shirt:Color = SHIRT[t]
	var skin:Color = SKIN[(e.id>>1)%4]
	var hair:Color = HAIR[(e.id>>1)%4]
	if t==R.BILL: hair = INK
	if e.flash>0:
		shirt = WHITE
		skin = WHITE
	elif frozen:
		shirt = R.HUE[R.WATER]
		skin = R.HUE[R.SNOW]
	var lean = 0.2 if e.action==R.RUSH else 0.0
	var y = bob+0.91
	var head = Vector3(0,y+0.57,-0.08-lean)
	_part(BALL,Vector3(0,y,-lean*0.5),Vector3(0.76*width,0.92,0.67*width),shirt)
	_part(BALL,Vector3(0,0.575+bob,0),Vector3(0.69*width,0.37,0.58),DENIM)
	for side in [-1,1]:
		var x = side*0.186*width
		var shoe = Vector3(x,0.125+maxf(0,stride*side)*0.18,0.3*stride*side)
		_line(Vector3(x,0.56+bob,0),shoe,0.21,DENIM,BOX)
		_part(BALL,shoe+Vector3.FORWARD*0.06,Vector3(0.3,0.235,0.44),INK)
		var shoulder = Vector3(x*2,y+0.21,0)
		var hand = shoulder+Vector3(0.1*side,0.07+stride*side*0.16,-0.54-lean)
		if winding: hand += Vector3(0.12*side,0.52,0.22)
		_line(shoulder,hand,0.16,skin,BOX)
		_part(BALL,shoulder,Vector3.ONE*0.31,shirt)
		_part(BALL,hand,Vector3.ONE*0.34,skin)
		if side==1: _spatula(hand)
	_part(BALL,head,Vector3(0.81,0.83,0.76),skin)
	_part(BALL,head+Vector3(0,0.235,0.05),Vector3(0.87,0.45,0.81),hair)
	# The open jaws and tiny tongue stay visible at a distance.
	var mouth = head+Vector3(0,-0.144,-0.338)
	_part(BALL,mouth,Vector3(0.44,0.32+0.045*stride,0.135),INK)
	_part(BOX,mouth+Vector3(0,0.08,-0.065),Vector3(0.283,0.067,0.044),WHITE)
	_part(BALL,mouth+Vector3(0,-0.092,-0.064),Vector3(0.225,0.079,0.088),Color("fe5074"))
	for side in [-1,1]:
		var eye = head+Vector3(0.139*side,0.074,-0.351)
		_part(BALL,eye,Vector3(0.207,0.229,0.105),WHITE)
		_part(BALL,eye+Vector3(-side*0.023,0,-0.045),Vector3(0.102,0.145,0.068),INK)
		_part(BOX,eye+Vector3(0,0.105,-0.05),Vector3(0.244,0.057,0.052),hair,Basis(Vector3.BACK,side*0.24))
	var bib = Vector3(0,y,-0.42)
	_part(BOX,bib,Vector3(0.65,0.8,0.14),INK if t==R.BILL else RED)
	_part(BALL,bib+Vector3.FORWARD*0.07,Vector3(0.23,0.37,0.08),SUN)
	for side in [-1,1]:
		_part(BALL,mouth+Vector3(side*0.14,0.105,-0.11),Vector3(0.32,0.15,0.15),INK,Basis(Vector3.BACK,side*0.28))
	if t==R.COOK:
		_part(DISC,head+Vector3.UP*0.46,Vector3(0.84,0.46,0.82),WHITE)
		for i in 3: _part(BALL,head+Vector3(0.26*(i-1),0.7,0),Vector3(0.59,0.53,0.84),WHITE)
	else:
		_part(DISC,head+Vector3.UP*0.29,Vector3(1.36,0.08,1.28),INK)
		_part(DISC,head+Vector3.UP*0.456,Vector3(0.84,0.32,0.84),INK)
		_part(DISC,head+Vector3.UP*0.41,Vector3(0.86,0.096,0.86),RED)

func _status(e,frozen:bool):
	if frozen:
		for i in 4:
			var loc = Vector3(0.48,0.43,0).rotated(Vector3.UP,i*PI*0.5)
			_part(SPIKE,loc,Vector3(0.5,1.4,0.48),R.HUE[R.SNOW])
	if e.burn>0 or e.toxic>0 or e.wet>0 or e.oil>0: spell_fx.status(e,R.SIZE[e.type])

func _spatula(hand:Vector3):
	_part(BOX,hand+Vector3.UP*0.31,Vector3(0.082,0.93,0.091),INK)
	var blade = hand+Vector3.UP*0.96
	_part(BOX,blade,Vector3(0.4,0.58,0.078),Color("dae9f7"))
	for i in 3:
		_part(BOX,blade+Vector3(0.105*(i-1),0,0),Vector3(0.055,0.396,0.09),INK)

# Ground markers use local XZ coordinates. Follow the surface along
# long warnings, and approximate a small circle with its local slope.
func _ground_point(point:Vector3) -> Vector3:
	point.y += director._height(frame*point)-frame.origin.y
	return point

func _path(a:Vector3,b:Vector3,width:float,color:Color):
	var count := ceili(a.distance_to(b)/3.0)
	var last := _ground_point(a)
	for i in range(1,count+1):
		var point := _ground_point(a.lerp(b,float(i)/count))
		_line(last,point,width,color)
		last = point

func _slope(p:Vector3) -> Basis:
	var x := Vector3.RIGHT
	var z := Vector3.BACK
	x.y = (director._height(p+x)-director._height(p-x))*0.5
	z.y = (director._height(p+z)-director._height(p-z))*0.5
	return Basis(x,Vector3.UP,z)

func _warning(e):
	var progress = clampf(1-e.wind/R.WIND[e.action],0,1)
	var c = WHITE if progress>0.84 else RED
	var ground = Vector3.UP*0.092
	match e.action:
		R.RUSH:
			var reach = R.reach(e.type,e.action)
			var width = 2.5 if e.type==R.BILL else 1.15
			for sign_x in [-1,1]:
				var a = ground+Vector3.RIGHT*sign_x*width
				_path(a,a+Vector3.FORWARD*reach,0.12,c)
				var point = ground+Vector3.FORWARD*reach*progress
				_path(point,point+Vector3(sign_x*width,0,1.1),0.17,SUN)
		R.WAVE:
			_wave(3.0+progress*3.0,false)
			for direction in [-1,1]:
				_path(ground,ground+Vector3.FORWARD.rotated(Vector3.UP,R.GAP*direction)*18,0.16,MINT)
		R.SLAM,R.BITE:
			var radius = R.reach(e.type,e.action)
			frame.basis = _slope(e.pos)
			_ring(ground,radius,c)
			_ring(ground,radius*maxf(0.05,progress),SUN)
		R.SPIT,R.FAN:
			for i in range(-3,4) if e.action==R.FAN else [0]:
				_path(ground,ground+Vector3.FORWARD.rotated(Vector3.UP,0.215*i)*14,0.095,c)

func _wave(radius:float,active:bool):
	var count = maxi(24,int(radius*2.5))
	var step = (TAU-2*R.GAP)/count
	for i in count:
		var angle = R.GAP+i*step
		var start = Vector3(0,0.14,-radius).rotated(Vector3.UP,angle)
		var end := _ground_point(start.rotated(Vector3.UP,step))
		start = _ground_point(start)
		_line(start,end,0.32 if active else 0.18,SUN if active else RED)
		if active:
			var h = 1.2+0.5*sin(i*4+clock*17)
			_part(SPIKE,start+Vector3.UP*h*0.45,Vector3(1.34,h,1.3),R.HUE[R.FIRE])

func _missile(s):
	var p:Vector3 = s.pos
	var c:Color = R.HUE[s.type]
	if s.type==R.PAN:
		frame = Transform3D(Basis(Vector3.UP,clock*15)*Basis(Vector3.RIGHT,1.15),p)
		_spatula(Vector3.DOWN*0.4)
		frame = Transform3D.IDENTITY
		_ring(p,0.86,RED)
		return
	var d:Vector3 = s.vel.normalized()
	_part(BALL,p,Vector3.ONE*(0.73 if s.type==R.GLOB else 0.48),c)
	_line(p,p-d*1.44,0.16,c)
	_line(p-d*1.45,p-d*2.2,0.063,WHITE)

func _loot(item):
	var angle = clock*3.5+item.id
	var p = item.pos+Vector3.UP*0.13*sin(angle)
	if item.type==R.HEART:
		_part(BALL,p,Vector3.ONE*0.68,RED)
		for v in [Vector3(0.44,0.14,0.69),Vector3(0.14,0.44,0.69)]:
			_part(LIGHT,p,v,WHITE,Basis(Vector3.UP,angle))
	else:
		var rot = Basis(Vector3.UP,angle)*Basis(Vector3.BACK,PI*0.25)
		_part(BOX,p,Vector3(0.36,0.36,0.19),MINT,rot)
		_part(LIGHT,p,Vector3(0.21,0.21,0.208),WHITE,rot)

func caption(message:String,pos:Vector3):
	caption_node.text = message
	caption_node.position = pos+Vector3.UP*2.1
	caption_node.visible = true
	caption_age = 0.85

func burst(event:Array):
	# Prize chests use a four-item blast with a palette index, not a spell.
	if event.size()==5 and event[2]<=R.GAS and event[0] in ["blast","arc","shard","ray"]:
		spell_fx.burst(event[0],event[1],event[2],event[3],event[4])
	elif sparks.size()<56:
		sparks.append([event,0.0])

func _particles(dt:float):
	if caption_node.visible:
		caption_node.position.y += dt*1.25
		caption_age -= dt
		caption_node.visible = caption_age>0
	for index in range(sparks.size()-1,-1,-1):
		var pair = sparks[index]
		var data = pair[0]
		var kind = data[0]
		pair[1] += dt*(1.8 if kind=="pop" else 3.3)
		var t:float = pair[1]
		if t>=1:
			sparks.remove_at(index)
			continue
		var p:Vector3 = data[1]
		var c:Color = R.HUE[data[2]]
		var radius:float = data[3]
		if kind=="blast": _ring(p,radius*sqrt(t),c)
		for j in 9:
			var tint = c
			if j%3==0: tint = WHITE
			elif kind=="pop": tint = [SUN,RED,MINT][j%3]
			var delta = Vector3(cos(j*2.4),0,sin(j*2.4))*radius*t
			delta.y = t*(2.0+j%4)-t*t*4.7
			var shape = Vector3(0.12,0.31,0.12)*(1-t)
			_part(LIGHT,p+delta,shape,tint,Basis(Vector3.BACK,j*3+t*6))
