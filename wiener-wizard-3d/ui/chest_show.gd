extends Control

# The chest-opening show, drawn behind the board. A see-through 3D stage holds the
# park's own chest and everything it throws. Glows, rays and sparks are drawn flat
# around it. The whole show is a function of time, so skipping ahead just works.
const Paint = preload("res://arena/paint.gd")
const Props = preload("res://arena/props.gd")
const Tiles = preload("res://arena/tiles.gd")
const PrizeStage = preload("res://ui/prize_stage.gd")
# Standard, Deluxe, Premium, Signature. Every tier keeps what the last one had.
const TIERS := [
	{"rise":0.45,"rays":0,"reach":0.0,"coins":0,"scraps":16,"sparks":10,"motes":0,"shake":0.0,"flash":0.0},
	{"rise":0.55,"rays":10,"reach":330.0,"coins":12,"scraps":34,"sparks":20,"motes":10,"shake":4.0,"flash":0.0},
	{"rise":0.65,"rays":14,"reach":470.0,"coins":30,"scraps":64,"sparks":32,"motes":20,"shake":11.0,"flash":0.3},
	{"rise":0.95,"rays":18,"reach":680.0,"coins":56,"scraps":120,"sparks":48,"motes":34,"shake":20.0,"flash":0.55},
]
# The chest knocks once for every tier it reaches, taking on that tier's color.
const FIRST_KNOCK := 0.22
const KNOCK := 0.42
const HINGE := Vector3(0,1.04,-0.67)
const LID_OPEN := -1.95
const FOV := 30.0
const HEIGHT := 810.0 # Board height at which the camera sees exactly FOV.
const PULL := 9.0
const PRIZE := 215.0 # Board size the turning prize is drawn sharp enough for.
const PLUME := 0.95 # height of the fog above the lip
const FIREWORK := 0.8 # seconds between rockets
const PLUM := Color("210f26")
var no_uv := PackedVector2Array()

var colors := []
var stage := SubViewport.new()
var picture := TextureRect.new()
var prize := PrizeStage.new() # The board draws its picture on the card.
var bonus_prize := PrizeStage.new()
var back := Control.new() # light, added to what is behind it
var front := Control.new()
var camera := Camera3D.new()
var chest := Node3D.new()
var lid := Node3D.new()
var base_mesh := MeshInstance3D.new()
var lid_mesh := MeshInstance3D.new()
var coins:MultiMeshInstance3D
var scraps:MultiMeshInstance3D
var fog := [] # Inside the chest, then the plume above it.
var plume:MeshInstance3D
var meshes := [] # The prize chest, then the gold one, as a base and a lid.
var flights := [] # Speed, spin axis, spin rate and size of each thrown piece.
var tier := 0
var anim := 0.0

static func opens_at(rarity:int) -> float:
	return FIRST_KNOCK+KNOCK*(rarity+1)

static func settles_at(rarity:int) -> float:
	return opens_at(rarity)+TIERS[rarity].rise

func _init():
	show_behind_parent = true
	for item in [self,back,picture,front]:
		item.mouse_filter = MOUSE_FILTER_IGNORE
		item.set_anchors_preset(PRESET_FULL_RECT)
	hide()

func _ready():
	stage.own_world_3d = true
	stage.transparent_bg = true
	stage.msaa_3d = Viewport.MSAA_4X
	add_child(stage)
	_build_stage()
	var light := CanvasItemMaterial.new()
	light.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	back.material = light
	add_child(back)
	back.draw.connect(_draw_back)
	# A transparent viewport comes back with its alpha already multiplied in.
	var blend := CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	picture.material = blend
	picture.texture = stage.get_texture()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(picture)
	add_child(front)
	front.draw.connect(_draw_front)
	add_child(prize)
	add_child(bonus_prize)
	prize.warm_up()
	# One small frame now, so the first chest does not wait for shaders.
	stage.size = Vector2i(64,64)
	stage.render_target_update_mode = SubViewport.UPDATE_ONCE

func _build_stage():
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("cfc4f0")
	env.ambient_light_energy = 0.62
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	world.environment = env
	stage.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("ffe6bc")
	sun.light_energy = 0.8
	sun.rotation_degrees = Vector3(-38,-32,0)
	stage.add_child(sun)
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.rotation_degrees.x = -17
	camera.position = Vector3(0,0.75,0)+camera.basis.z*PULL
	stage.add_child(camera)
	stage.add_child(chest)
	chest.add_child(base_mesh)
	chest.add_child(lid)
	lid.position = HINGE
	lid.add_child(lid_mesh)
	lid_mesh.position = -HINGE
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://arena/prop.gdshader")
	paint.set_shader_parameter("tiles",Tiles.SHEET)
	paint.render_priority = 1
	_fog(Vector3(-0.86,0.2,-0.59),Vector3(0.86,1.058,0.59),true)
	plume = _fog(Vector3(-1.0,1.06,-0.62),Vector3(1.0,1.06+PLUME,0.80),false)
	for body in [Props.PRIZE_CHEST,Props.GOLD_CHEST]:
		var pair := []
		for part in [Props.chest_base,Props.chest_lid]:
			var art := Paint.new()
			art.material = paint
			part.call(art,body,Props.CHEST_TRIM)
			if part==Props.chest_base:
				# A lip around the opening, which the lid covers in the park.
				for side in [-1,1]:
					art.box(Vector3(side*0.90,1.03,0),Vector3(0.10,0.12,1.38),body.darkened(0.25))
					art.box(Vector3(0,1.03,side*0.64),Vector3(1.90,0.12,0.10),body.darkened(0.25))
			pair.append(art.bake())
		meshes.append(pair)
	base_mesh.mesh = meshes[0][0]
	lid_mesh.mesh = meshes[0][1]
	# The park's ink lines.
	var lines := ShaderMaterial.new()
	lines.shader = preload("res://arena/ink.gdshader")
	lines.render_priority = Material.RENDER_PRIORITY_MIN
	var ink := MeshInstance3D.new()
	ink.mesh = QuadMesh.new()
	ink.material_override = lines
	ink.custom_aabb = AABB(Vector3.ONE*-1000,Vector3.ONE*2000)
	stage.add_child(ink)
	var coin := CylinderMesh.new()
	coin.top_radius = 0.11
	coin.bottom_radius = 0.11
	coin.height = 0.035
	coin.radial_segments = 10
	coin.rings = 0
	coins = _batch(coin,TIERS[-1].coins)
	var scrap := BoxMesh.new()
	scrap.size = Vector3(0.15,0.012,0.09)
	scraps = _batch(scrap,TIERS[-1].scraps)

# The fog takes the color of the tier.
func _fog(low:Vector3,high:Vector3,inside:bool) -> MeshInstance3D:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://ui/chest_fog.gdshader")
	paint.set_shader_parameter("low",low)
	paint.set_shader_parameter("high",high)
	paint.set_shader_parameter("inside",inside)
	paint.render_priority = 2 if inside else 3
	var item := MeshInstance3D.new()
	var middle := (low+high)/2
	if inside:
		# Only the opening is drawn. The shader looks down through it.
		var opening := PlaneMesh.new()
		opening.size = Vector2(high.x-low.x,high.z-low.z)
		opening.center_offset = Vector3(middle.x,high.y,middle.z)
		item.mesh = opening
	else:
		# Its corners are the box's own, so the mesh is already in chest space.
		var art := Paint.new()
		art.box(middle,high-low,Color.WHITE)
		item.mesh = art.bake()
	item.material_override = paint
	chest.add_child(item)
	fog.append(paint)
	return item

func _batch(mesh:Mesh,most:int) -> MultiMeshInstance3D:
	var flat := StandardMaterial3D.new()
	flat.vertex_color_use_as_albedo = true
	flat.vertex_color_is_srgb = true
	flat.roughness = 1.0
	flat.emission_enabled = true # Keeps faces turned from the sun bright.
	flat.emission = Color(0.12,0.1,0.12)
	var item := MultiMeshInstance3D.new()
	item.multimesh = MultiMesh.new()
	item.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	item.multimesh.use_colors = true
	item.multimesh.mesh = mesh
	item.multimesh.instance_count = most
	item.material_override = flat
	# Fixed bounds, or the first frame skips the empty batch and its shader waits for the burst.
	item.custom_aabb = AABB(Vector3.ONE*-20,Vector3.ONE*40)
	stage.add_child(item)
	return item

# Get ready for one reward. The same reward always puts on the same show.
func arm(rarity:int,gold:bool,item:="",bonus:=""):
	tier = rarity
	prize.arm(item)
	bonus_prize.arm(bonus)
	var pair:Array = meshes[1 if gold else 0]
	base_mesh.mesh = pair[0]
	lid_mesh.mesh = pair[1]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7+tier
	flights.clear()
	var row:Dictionary = TIERS[tier]
	coins.multimesh.visible_instance_count = row.coins
	scraps.multimesh.visible_instance_count = row.scraps
	for i in row.coins+row.scraps:
		var turn := rng.randf()*TAU
		var out := rng.randf_range(0.4,1.6+0.75*tier)
		var up := rng.randf_range(4.2,6.0+0.9*tier)
		flights.append([Vector3(sin(turn)*out,up,cos(turn)*out*0.45),
			Vector3(rng.randf_range(-1,1),rng.randf_range(-1,1),rng.randf_range(0.2,1)).normalized(),
			rng.randf_range(5,13),rng.randf_range(0.8,1.35),rng.randf()*0.3*tier/3.0])
		if i<row.coins: coins.multimesh.set_instance_color(i,Color("ffc52e") if i%3 else Color("ffe27a"))
		else:
			# Plain chests throw paper in their own color. The best throws every color.
			var hue:Color = colors[i%colors.size()] if tier==3 else (colors[tier] if i%3 else Color("fff3cb"))
			scraps.multimesh.set_instance_color(i-row.coins,hue)

func stop():
	hide()
	prize.stop()
	bonus_prize.stop()
	stage.render_target_update_mode = SubViewport.UPDATE_DISABLED

func play(at:float):
	anim = at
	if not visible:
		show()
		stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var zoom := get_global_transform_with_canvas().get_scale()*get_viewport().get_final_transform().get_scale()
	var pixels := Vector2i((size*zoom).ceil()).clamp(Vector2i(64,64),Vector2i(3840,2160))
	if stage.size!=pixels: stage.size = pixels
	# The chest keeps its size on screen when the board grows taller.
	camera.fov = rad_to_deg(2*atan(tan(deg_to_rad(FOV/2))*size.y/HEIGHT))
	var after := maxf(0,_since_open())
	var extent := ceili(PRIZE*zoom.y)
	prize.play(after,extent)
	bonus_prize.play(after,extent)
	_pose()
	_throw()
	position = shake()
	back.queue_redraw()
	front.queue_redraw()

func _since_open() -> float:
	return anim-opens_at(tier)

# Which knock this is, from 0, and how far through it. -1 before the first.
func _knock() -> Vector2:
	var into := anim-FIRST_KNOCK
	if into<0: return Vector2(-1,0)
	var n := mini(tier,floori(into/KNOCK))
	return Vector2(n,into/KNOCK-n)

func glow() -> Color:
	return colors[maxi(0,int(_knock().x))]

func _pose():
	var after := _since_open()
	var at := Vector3(0,-0.35,0)
	var turn := Vector3(0,-0.32,0)
	var grow := Vector3.ONE
	var ajar := 0.0
	if after<0:
		var k := _knock()
		var drop := clampf(anim/FIRST_KNOCK,0,1)
		at.y += 3.6*(1-drop*drop)
		if k.x>=0:
			var force := 0.55+0.25*k.x
			var hop := maxf(0,sin(k.y*PI*1.6))*exp(-k.y*1.5)
			at.y += hop*0.42*force
			turn.z = sin(k.y*30)*0.10*force*exp(-k.y*4.5)
			turn.x = -hop*0.10*force
			ajar = hop*0.34*force
			var squash := 0.20*force*exp(-k.y*11)
			# Crouch before the lid goes.
			if k.x==tier: squash += 0.20*smoothstep(0.55,1.0,k.y)
			grow = Vector3(1+squash*0.5,1-squash,1+squash*0.5)
	else:
		var pop := clampf(after/0.28,0,1)
		ajar = 1-pow(1-pop,3)+0.16*sin(minf(after*11,TAU))*exp(-after*4)
		var stretch := 0.24*exp(-after*7)*cos(after*17)
		grow = Vector3(1-stretch*0.4,1+stretch,1-stretch*0.4)
		var leap := clampf(after/0.6,0,1)
		if tier>=2: at.y += sin(leap*PI)*(0.45 if tier==2 else 0.95)
		if tier==3: turn.y += TAU*(1-pow(1-leap,3))
		# Come forward and sink, so the open chest frames the card.
		var near := smoothstep(0.15,TIERS[tier].rise,after)
		at += Vector3(0,-0.72,1.5)*near
		turn.y += 0.32*near
		grow *= 1+0.22*near
		if after>TIERS[tier].rise: at.y += 0.015*tier*sin(anim*3.2)
	chest.position = at
	chest.rotation = turn
	chest.scale = grow
	lid.rotation.x = LID_OPEN*ajar
	# The plume grows with the gap and billows as the lid goes.
	var loose := clampf(ajar,0,1)*(1+0.5*exp(-maxf(0,after)*3))
	plume.visible = loose>0.02
	plume.scale.y = loose*(0.7+0.15*tier)
	plume.position.y = 1.06*(1-plume.scale.y) # Stays on the lip.
	for paint in fog:
		paint.set_shader_parameter("hue",glow())
		paint.set_shader_parameter("clock",anim)
		paint.set_shader_parameter("thick",0.9+0.3*tier)

func _throw():
	var after := _since_open()
	coins.visible = after>=0
	scraps.visible = after>=0
	if after<0: return
	var count:int = TIERS[tier].coins
	for i in flights.size():
		var f:Array = flights[i]
		var age:float = maxf(0,after-f[4])
		var paper:bool = i>=count
		# Paper loses its speed and flutters down. Coins fall.
		var fly:Vector3 = f[0]*((1-exp(-age*1.7))/1.7 if paper else age)
		fly.y -= (1.1*age*age if paper else 5.2*age*age)
		if paper: fly.x += sin(age*3+i)*0.12*minf(age,1)
		var spot := Vector3(0,0.55,0)+fly
		var extent:float = 0.0 if after<f[4] or spot.y<-5 else f[3]
		var where := Transform3D(Basis(f[1],age*f[2]+i).scaled(Vector3.ONE*extent),spot)
		if paper: scraps.multimesh.set_instance_transform(i-count,where)
		else: coins.multimesh.set_instance_transform(i,where)

# Where a point on the chest lands on the board.
func _at(local:Vector3) -> Vector2:
	return camera.unproject_position(chest.to_global(local))*size/Vector2(stage.size)

func mouth() -> Vector2:
	return _at(Vector3(0,1.05,0))

func shake() -> Vector2:
	var after := _since_open()
	var power:float = TIERS[tier].shake*exp(-maxf(0,after)*6) if after>=0 else 0.0
	return Vector2(sin(anim*71),cos(anim*83))*power

func _halo(at:Vector2,radius:float,hue:Color,alpha:float):
	var points := PackedVector2Array()
	var edge := PackedColorArray()
	for i in 33:
		points.append(at+Vector2.from_angle(TAU*i/32)*radius)
		edge.append(Color(hue,0))
	for i in 32:
		back.draw_primitive(PackedVector2Array([at,points[i],points[i+1]]),PackedColorArray([Color(hue,alpha),edge[i],edge[i+1]]),no_uv)

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size).grow(60),Color(PLUM,0.72))

func _draw_back():
	var row:Dictionary = TIERS[tier]
	var after := _since_open()
	var tint := glow()
	var from := mouth()
	if after<0:
		var k := _knock()
		if k.x<0: return
		var pulse := exp(-k.y*3)
		_halo(from,190+45*k.x+70*pulse,tint,0.30+0.35*pulse)
		back.draw_arc(from,70+210*k.y,0,TAU,40,Color(tint,0.8*(1-k.y)),3+3*k.x)
		return
	var burst := smoothstep(0.0,0.35,after)
	var heart := from.lerp(size/2-Vector2(0,40),smoothstep(0.1,row.rise,after))
	if tier>=2: _beam(from,burst,after)
	for i in row.rays:
		var angle:float = anim*(0.18+0.07*tier)+TAU*i/row.rays
		var wide:float = TAU/row.rays*0.27
		var far:float = row.reach*burst*(1.0+0.10*sin(anim*2.6+i*2.4))
		var hue:Color = colors[i%colors.size()] if tier==3 else tint
		var bright := 0.75 if i%2 else 0.45
		back.draw_primitive(PackedVector2Array([heart,heart+Vector2.from_angle(angle-wide)*far,heart+Vector2.from_angle(angle+wide)*far]),
			PackedColorArray([Color(hue,bright),Color(hue,0),Color(hue,0)]),no_uv)
	_halo(heart,(250+70*tier)*burst,tint,0.38+0.06*sin(anim*4))
	# One shockwave, then an echo for each tier above it.
	for i in tier+1:
		var wave := (after-i*0.12)/0.55
		if wave>0 and wave<1: back.draw_arc(from,50+(300+110*tier)*wave,0,TAU,56,Color(tint.lightened(0.35),0.85*(1-wave)),15*(1-wave)+1)

func _beam(from:Vector2,burst:float,after:float):
	var half := (62+34*(tier-2))*burst*(1+0.06*sin(anim*9))+90*exp(-after*7)
	var tint:Color = colors[tier]
	for pair in [[1.7,tint,0.32],[0.7,Color("fff8e0"),0.42]]:
		var w:float = half*pair[0]
		var core := Color(pair[1],pair[2])
		var rim := Color(pair[1],0)
		for side in [-1,1]:
			back.draw_primitive(PackedVector2Array([from,Vector2(from.x,-60),Vector2(from.x+side*w*1.5,-60),from+Vector2(side*w,0)]),
				PackedColorArray([core,core,rim,rim]),no_uv)

func _star(at:Vector2,d:float,col:Color):
	if d<0.8: return
	var points := PackedVector2Array()
	for i in 8: points.append(at+Vector2.UP.rotated(i*PI/4)*d*(1.0 if i%2==0 else 0.32))
	front.draw_colored_polygon(points,col)

# Fixed noise from 0 to 1.
func _dice(i:int,salt:float) -> float:
	return fposmod(sin(i*127.1+salt*311.7)*43758.5453,1.0)

func _draw_front():
	var row:Dictionary = TIERS[tier]
	var after := _since_open()
	var from := mouth()
	if after<0:
		var k := _knock()
		if k.x<0: return
		# Each knock spits out more light than the last.
		var count := 6+4*int(k.x)
		for i in count:
			var way := Vector2.from_angle(TAU*i/count+k.x*0.4)
			_star(from+way*Vector2(1.35,0.8)*(70+150*sqrt(k.y)),(11+3*k.x)*(1-k.y),glow() if i%2 else Color.WHITE)
		return
	var life := after/(0.75+0.15*tier)
	if life<1:
		for i in row.sparks:
			var way := Vector2.from_angle(TAU*(i+_dice(i,1))/row.sparks)
			var reach:float = (170+130*tier)*(0.45+0.55*_dice(i,2))*(1-pow(1-life,2.2))
			var hue:Color = Color.WHITE if i%3==0 else colors[i%4 if tier==3 else tier]
			_star(from+way*reach+Vector2(0,60*life*life),(12+10*_dice(i,3))*(1-life),hue)
	# Motes keep rising around the card.
	for i in row.motes:
		var age := fposmod(anim*(0.16+0.12*_dice(i,4))+_dice(i,5),1.0)
		var x:float = size.x/2+(_dice(i,6)-0.5)*(620+150*tier)+sin(anim*1.4+i)*16
		_star(Vector2(x,size.y*(0.98-0.92*age)),(5+7*_dice(i,7))*sin(age*PI)*minf(1,after*2),Color(colors[i%4 if tier==3 else tier],0.9))
	if tier==3: _fireworks(after-0.35)
	if row.flash>0: front.draw_rect(Rect2(Vector2.ZERO,size).grow(60),Color(Color("fff8e0"),row.flash*exp(-after*7)))

# Rockets on both sides of the card for as long as it stays up.
func _fireworks(clock:float):
	if clock<0: return
	var newest := floori(clock/FIREWORK)
	for n in range(maxi(0,newest-1),newest+1):
		var age := clock-n*FIREWORK
		var side := -1 if n%2 else 1
		var x:float = size.x/2+side*(330+(size.x/2-420)*_dice(n,8))
		var peak := Vector2(x,size.y*(0.16+0.34*_dice(n,9)))
		var hue:Color = colors[n%4]
		if age<0.3:
			var climb := 1-pow(1-age/0.3,2)
			_star(Vector2(x,lerpf(size.y,peak.y,climb)),8,Color("fff3cb"))
			continue
		var life := (age-0.3)/1.0
		if life>=1: continue
		var spread := 1-pow(1-life,3)
		for i in 22:
			var inner := i%2==1
			var way := Vector2.from_angle(TAU*i/22)*(85.0 if inner else 145.0)*spread
			_star(peak+way+Vector2(0,70*life*life),(9 if inner else 13)*(1-life),Color.WHITE if inner else hue)
