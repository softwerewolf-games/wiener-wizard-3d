extends Node3D
const R = preload("res://combat/rules.gd")
const Book = preload("res://combat/spellbook.gd")
const Arsenal = preload("arsenal.gd")
const INK = Color("321e42")
const WHITE = Color("fff6dc")
const GRAVY = Color("8a4a1c")
const RED = Color("ec2943")
const SUN = Color("ffcf39")
const MINT = Color("41fee1")
var crowd := preload("crowd/crowd.gd").new()
var familiars := preload("familiars/familiars.gd").new()

enum { BOX, BALL, RING, SPIKE, LIGHT }
var director
var spell_fx := preload("fx/spell_fx.gd").new()
var batches:Array[MultiMesh] = []
var counts := PackedInt32Array()
var frame := Transform3D.IDENTITY
var clock := 0.0
var levels := {} # last surface height under each enemy
var climbs := {} # displayed height while crossing a wall
var sparks := []
const MAX_NUMBERS := 48
const NUMBER_LIFE := 0.7
var numbers := []
var caption_node:Label3D
var caption_age := 0.0

func setup(source):
	director = source
	add_child(crowd)
	crowd.setup(source.MAX_MOBS)
	add_child(familiars)
	add_child(spell_fx)
	spell_fx.setup(source.MAX_SHOTS,source.MAX_FIELDS)
	crowd.dress(spell_fx.kit.noise)
	var sphere = SphereMesh.new()
	sphere.radial_segments = 10
	sphere.rings = 6
	var hoop = TorusMesh.new()
	hoop.inner_radius = 0.925
	hoop.outer_radius = 1.0
	hoop.rings = 36
	hoop.ring_segments = 6
	var spike = CylinderMesh.new()
	spike.top_radius = 0
	spike.radial_segments = 6
	spike.height = 1
	var meshes = [BoxMesh.new(),sphere,hoop,spike,BoxMesh.new()]
	var cap:int = source.MAX_MOBS
	var caps = [640,3*cap+512,2*cap+192,4*cap+384,10*cap+1152]
	for i in meshes.size():
		var node = MultiMeshInstance3D.new()
		var mat = StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = 0.8
		if i in [RING,LIGHT]:
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		node.material_override = mat
		if i not in [BOX,BALL]: node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var batch = MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = true
		batch.mesh = meshes[i]
		batch.instance_count = caps[i]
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
	var index := counts[kind]
	var batch := batches[kind]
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
	if familiars.has(spell):
		_ring(pos,0.4*f.radius/4.0,MINT)
		return
	# SpellFx draws the models. These rings mark how far a construct reaches.
	match entry.kind:
		"Trap": _ring(pos,1.8,color)
		"Deployable": _ring(pos,f.radius,color)
		"Summon": _ring(pos,0.81*(1.65 if spell==Book.GRISTLE_TANK else f.radius/4.0),MINT)

func draw_frame(dt:float):
	clock += dt
	while not numbers.is_empty() and clock-numbers.front().start>=NUMBER_LIFE:
		numbers.pop_front()
	counts.fill(0)
	spell_fx.begin_frame(dt)
	var enemies = director.enemies.values()
	crowd.begin()
	for e in enemies:
		var at:Vector3 = e.pos
		e.pos.y = _climb(e,dt)
		# Reject distant offscreen bodies before stride, status and mesh work.
		# The margin includes the tallest bounce and a charger's lunge. Keep
		# warnings, bosses, ice blocks and elite markers even behind the camera.
		if e.type<R.BILL and e.wind<=0 and not e.cube and not e.elite and not spell_fx._in_view(e.pos,4.0*R.SIZE[e.type]):
			e.stride_pos = e.pos
			e.stride_speed = 0.0
			e.pos = at
			continue
		var status := spell_fx.mask(e)
		crowd.draw_enemy(e,dt,status)
		_enemy(e)
		if e.elite: _skull(e)
		if status or e.ice>0: spell_fx.status(e,R.SIZE[e.type])
		e.pos = at
	if levels.size()>enemies.size():
		for id in levels.keys():
			if director.enemies.has(id): continue
			levels.erase(id)
			climbs.erase(id)
	crowd.finish(clock,dt)
	frame = Transform3D.IDENTITY
	familiars.draw_frame(director,dt)
	for f in director.fields.values():
		if f.type>=Arsenal.OBJECT: _construct(f)
		elif f.type==R.MARK:
			frame = Transform3D(director.Grounds.tilt(f.pos,director._height),f.pos)
			_ring(Vector3.UP*0.1,R.LEAP_BLAST,WHITE if f.radius>R.LEAP_BLAST*0.8 else RED)
			_ring(Vector3.UP*0.1,f.radius,SUN)
			spell_fx.landing_mark(frame,f.radius)
			frame = Transform3D.IDENTITY
	for id in director.game.players:
		var p = director.game.players[id]
		var ail = p.get("ail")
		var at:Vector3 = p.shown(Engine.get_physics_interpolation_fraction()) if p is Node3D else p.position
		var body := {"pos":at,"id":id%97,"burn":ail&1,"wet":ail&2,"oil":ail&4,"shock":ail&8,"ice":ail&16,"toxic":ail&32} if ail else {}
		if ail: spell_fx.status(body,0.8)
		spell_fx.gore.drag(id,at,p.get("sliding")==true,dt,director._height,director.ground.standing,director.ground.bloody)
		# The costume alone. Dash sparks and the landing ring are also children of the wizard.
		if p is Node3D and p._costume: spell_fx.dress(p._costume,body)
	spell_fx.draw_frame(director,dt)
	for s in director.shots.values():
		if s.type==R.GLOB: _missile(s)
	for item in director.drops.values(): _loot(item)
	_particles(dt)
	for i in batches.size(): batches[i].visible_instance_count = counts[i]

# Smooth sudden drops and large corrections between snapshots.
func _climb(e,dt:float) -> float:
	var y:float = e.pos.y
	if climbs.has(e.id):
		y = move_toward(climbs[e.id],y,dt*30)
		if y==e.pos.y: climbs.erase(e.id)
		else: climbs[e.id] = y
	elif levels.has(e.id) and absf(levels[e.id]-y)>1.5:
		y = levels[e.id]
		climbs[e.id] = y
	levels[e.id] = e.pos.y
	return y

func _enemy(e):
	if e.type==R.BILL and e.action==R.RUSH and e.wind<=0: spell_fx.rush(e)
	# Only warnings and ice spikes need a local frame. Long attacks can
	# still reach into view when their caster is behind the camera.
	if e.wind>0:
		frame = Transform3D(Basis(Vector3.UP,e.face),e.pos)
		_warning(e)
	if e.cube:
		frame = Transform3D(Basis(Vector3.UP,e.face).scaled_local(Vector3.ONE*R.SIZE[e.type]),e.pos)
		for i in 4:
			var loc = Vector3(0.52,0.5,0).rotated(Vector3.UP,i*PI*0.5+0.4)
			_part(SPIKE,loc,Vector3(0.62,1.5+0.35*(i%2),0.6),R.HUE[R.SNOW],Basis(Vector3.BACK.rotated(Vector3.UP,i*PI*0.5+0.4),0.16))

# A skull bobs over each elite and always faces the camera. It grows with
# distance so a pack still reads from across the park.
const SKULL := 0.62
const SKULL_NEAR := 14.0
const SKULL_GROWTH := 2.4

func _skull(e):
	var size:float = SKULL*sqrt(R.SIZE[e.type])
	var at:Vector3 = e.pos+Vector3.UP*crowd.crown(e.type)
	size *= clampf(spell_fx.eye.distance_to(at)/SKULL_NEAR,1.0,SKULL_GROWTH)
	# Rest the chin above an ice block, which stands taller than the body.
	at.y += 0.35+size*0.55+0.08*sin(clock*3.0+e.id)
	if not spell_fx._in_view(at,size): return
	var away:Vector3 = spell_fx.eye-at
	# Lean partway to the camera so the face survives a steep view.
	away.y *= 0.6
	if Vector2(away.x,away.z).length_squared()<0.01: away = Vector3.BACK
	var turn := Basis.looking_at(away,Vector3.UP,true)*Basis(Vector3.UP,0.16*sin(clock*2.0+e.id))
	spell_fx.props.put("skull",at,turn.scaled_local(Vector3.ONE*size))

func _ground_point(point:Vector3) -> Vector3:
	var world := frame*point
	point.y += director.Grounds.drape(frame.origin,world,director._height(world))-frame.origin.y
	return point

func _path(a:Vector3,b:Vector3,width:float,color:Color):
	var count := ceili(a.distance_to(b)/3.0)
	var last := _ground_point(a)
	for i in range(1,count+1):
		var point := _ground_point(a.lerp(b,float(i)/count))
		_line(last,point,width,color)
		last = point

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
			# The sheet rises behind him and rolls the way he faces.
			var back:Vector3 = ground+Vector3.BACK*R.WALL_BEHIND
			_path(back+Vector3.LEFT*R.WALL*progress,back+Vector3.RIGHT*R.WALL*progress,0.2,c)
			for side in [-12,0,12]:
				var tip:Vector3 = back+Vector3(side,0,-3-5*progress)
				_path(back+Vector3.RIGHT*side,tip,0.12,SUN)
		R.SLAM,R.BITE:
			var radius := R.reach(e.type,e.action)
			if not spell_fx._in_view(e.pos,radius*2.5): return # Allow for tilted rings.
			frame.basis = director.Grounds.tilt(e.pos,director._height)
			_ring(ground,radius,c)
			_ring(ground,radius*maxf(0.05,progress),SUN)
		R.SPIT,R.FAN:
			for i in range(-R.BLADES,R.BLADES+1) if e.action==R.FAN else [0]:
				_path(ground,ground+Vector3.FORWARD.rotated(Vector3.UP,R.BLADE_STEP*i)*14,0.095,c)

func _missile(s):
	var p:Vector3 = s.pos
	var c:Color = R.HUE[s.type]
	var d:Vector3 = s.vel.normalized()
	_part(BALL,p,Vector3.ONE*0.73,c)
	_line(p,p-d*1.44,0.16,c)
	_line(p-d*1.45,p-d*2.2,0.063,WHITE)

func _loot(item):
	if not spell_fx._in_view(item.pos,0.6): return
	var angle:float = clock*3.5+item.id
	var p:Vector3 = item.pos+Vector3.UP*0.13*sin(angle)
	if item.type==R.HEART:
		_part(BALL,p,Vector3.ONE*0.68,RED)
		for v in [Vector3(0.44,0.14,0.69),Vector3(0.14,0.44,0.69)]:
			_part(LIGHT,p,v,WHITE,Basis(Vector3.UP,angle))
	else:
		var rot = Basis(Vector3.UP,angle)*Basis(Vector3.BACK,PI*0.25)
		_part(BOX,p,Vector3(0.36,0.36,0.19),MINT,rot)
		_part(LIGHT,p,Vector3(0.21,0.21,0.208),WHITE,rot)

# Every peer paints its own blood.
func spill(e):
	spell_fx.gore.spill(e.pos,R.SIZE[e.type],director._height,director.ground.standing)

func damage_number(pos:Vector3,amount:float,lethal:bool):
	var shown := roundi(amount)
	if shown<=0: return
	if numbers.size()>=MAX_NUMBERS: numbers.pop_front()
	numbers.append({"pos":pos,"label":str(shown),"lethal":lethal,"start":clock,"rise":0.0})

func caption(message:String,pos:Vector3):
	caption_node.text = message
	caption_node.position = pos+Vector3.UP*2.1
	caption_node.visible = true
	caption_age = 0.85

func burst(event:Array):
	if event[0]=="pop" and event.size()==6 and not director.game.host: spell_fx.gore.spare(event[1])
	if event[0]=="shard" and event[3]>=3: crowd.shatter(event[1])
	# Prize chests use a four-item blast with a palette index, not a spell.
	if event.size() in [5,6] and event[2]<=R.GAS and event[0] in ["blast","arc","shard","ray","sweep","spin","pour"]:
		spell_fx.burst(event[0],event[1],event[2],event[3],event[4],event[5] if event.size()==6 else event[2])
	elif sparks.size()<56:
		sparks.append([event,0.0])

func _particles(dt:float):
	if caption_node.visible:
		caption_node.position.y += dt*1.25
		caption_age -= dt
		caption_node.visible = caption_age>0
	for index in range(sparks.size()-1,-1,-1):
		var pair:Array = sparks[index]
		var data:Array = pair[0]
		var kind:String = data[0]
		pair[1] += dt*(1.8 if kind in ["pop","ticket","works","gravy"] else 3.3)
		var t:float = pair[1]
		if t>=1:
			sparks.remove_at(index)
			continue
		var p:Vector3 = data[1]
		var radius:float = data[3]
		# Age every burst, but skip all nine pieces if the entire arc is out of view.
		if not spell_fx._in_view(p,radius+3.0): continue
		var c:Color = R.HUE[data[2]]
		if kind=="ticket":
			# A full loyalty card: one gold ticket tumbles up off the body.
			var turn := Basis(Vector3.UP,sin(t*9)*0.7)*Basis(Vector3.BACK,0.35-t*0.6)
			var grow := minf(1,t*8)*minf(1,(1-t)*4)
			var above:Vector3 = p+Vector3.UP*(2.4+t*2.4)
			_part(LIGHT,above,Vector3(1.7,0.95,0.12)*grow,SUN,turn)
			_part(LIGHT,above,Vector3(1.15,0.45,0.16)*grow,RED,turn)
			continue
		if kind=="gravy":
			# A brown wave rolls out from the wizard, throwing globs ahead of it.
			var out := radius*(1-pow(1-t,2.5))
			_ring(p-Vector3.UP*0.7,out,GRAVY)
			_ring(p-Vector3.UP*0.5,out*0.8,GRAVY.lightened(0.25))
			for j in 18:
				var angle:float = j*2.4
				var far:float = out*(0.72+0.07*(j%5))
				var up:float = sin(t*PI)*(2.6+0.7*(j%4))-0.4
				_part(LIGHT,p+Vector3(cos(angle)*far,up,sin(angle)*far),Vector3(0.62,0.48,0.62)*(1-t*0.6),GRAVY.lightened(0.12*(j%3)),Basis(Vector3.UP,angle))
			continue
		if kind=="works":
			# The Works: ketchup, mustard, relish and onion ring the body, one
			# squirt for each status it carries.
			var grow := minf(1,t*7)*minf(1,(1-t)*4)
			for j in int(radius):
				var angle:float = j*TAU/radius+t*5
				var at := p+Vector3(cos(angle)*1.5,1.5+t*1.2,sin(angle)*1.5)
				_part(LIGHT,at,Vector3(0.42,0.42,0.42)*grow,[RED,SUN,MINT,WHITE][j%4],Basis(Vector3.UP,angle))
			continue
		if kind=="blast": _ring(p,radius*sqrt(t),c)
		var shape := Vector3(0.12,0.31,0.12)*(1-t)
		for j in 9:
			var tint := c
			if j%3==0: tint = WHITE
			elif kind=="pop": tint = RED if j%3==1 else MINT
			var delta := Vector3(cos(j*2.4),0,sin(j*2.4))*radius*t
			delta.y = t*(2.0+j%4)-t*t*4.7
			_part(LIGHT,p+delta,shape,tint,Basis(Vector3.BACK,j*3+t*6))
