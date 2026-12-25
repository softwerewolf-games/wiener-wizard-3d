extends Node3D

# Landmarks and dressing. Anything a wizard could hit at speed is either
# overhead, thin, soft, or a big obvious shape with a matching collider.
const Paint = preload("res://arena/paint.gd")
const Props = preload("res://arena/props.gd")
const Tiles = preload("res://arena/tiles.gd")
const Grounds = preload("res://arena/grounds.gd")
const U := Vector3.UP
const BRICK := Props.BRICK
const CREAM := Props.CREAM
const TEAL := Props.TEAL
const MUSTARD := Props.MUSTARD
const PLUM := Props.PLUM
const SAGE := Props.SAGE
const INK := Props.INK
const WOOD := Props.WOOD
const TIMBER := Props.TIMBER
const WHEEL_HUB := 30.0
const WHEEL_SIZE := 24.0
const CABINS := 12
const CARS := 5
const TRACK := [Vector3(-62,30,98),Vector3(-22,42,132),Vector3(36,33,140),Vector3(88,42,132),
	Vector3(112,28,100),Vector3(82,34,82),Vector3(40,29,96),Vector3(0,37,84),Vector3(-36,28,78)]
const TREES := 34 # of each of three kinds
const TUFTS := 2600 # in the open, plus those along the walls
const PILES := 14
const PLOT := 62.0 # metres to a batch of grass, or half a batch of anything bigger

var park
var art := Paint.new()
var wheel := Node3D.new()
var cabins := MultiMesh.new()
var cars := MultiMesh.new()
var rail := Curve3D.new()
var clock := 0.0
var meadow := Color(0.55,0.62,0.22)
var tucked:Array[Vector3] = []

func build(owner_park):
	park = owner_park
	art.material = park.paint
	_big_top(park.grounds.stand_transform(Grounds.BIG_TOP).origin)
	_helter_skelter(park.grounds.stand_transform(Grounds.HELTER).origin)
	_big_wheel(park.grounds.stand_transform(Grounds.BIG_WHEEL).origin)
	_coaster()
	_midway()
	_walls()
	_plant()
	_skyline()
	_process(0)

func _process(dt:float):
	clock += dt
	wheel.rotation.z = clock*0.11
	for i in CABINS:
		var a := TAU*i/CABINS+wheel.rotation.z
		cabins.set_instance_transform(i,Transform3D(Basis(Vector3.BACK,0.06*sin(clock*1.3+i*2)),Vector3(cos(a),sin(a),0)*WHEEL_SIZE))
	var length := rail.get_baked_length()
	for i in CARS:
		var at := fposmod(clock*19-i*3.7,length)
		var pos := rail.sample_baked(at)
		var ahead := rail.sample_baked(fposmod(at+1.5,length))
		cars.set_instance_transform(i,Transform3D(Basis.looking_at(ahead-pos,U),pos))

func _ground(p:Vector3) -> Vector3:
	return Vector3(p.x,park.ground_height(p),p.z)

func _post(p:Vector3, radius:float, height:float):
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	park._collider(park.solid,shape,p+U*height*0.5)

# Bake a model once. The park keeps it for the next layout.
func _model(label:String, draw:Callable) -> ArrayMesh:
	if not park.models.has(label):
		draw.call()
		park.models[label] = art.bake()
	park.models[label].surface_set_material(0,art.material)
	return park.models[label]

# Open sides: ride straight through and out onto any of the four routes.
func _big_top(at:Vector3):
	var yaw := atan2(-at.x,-at.z)
	at = _ground(at)
	art.place(at,yaw)
	const EDGE := 19.0
	const EAVE := 10.0
	# The canvas sags between the eave and the king pole.
	var fall := [Vector2(EDGE,EAVE),Vector2(13.6,11.9),Vector2(8,15.3),Vector2(3.4,19.8),Vector2(0.5,24.2)]
	for i in 24:
		var a:Vector3 = park._rad(TAU*i/24)
		var b:Vector3 = park._rad(TAU*(i+1)/24)
		var hue := BRICK if i%2 else CREAM
		art.use(Tiles.CANVAS)
		for k in 4:
			var lo:Vector2 = fall[k]
			var hi:Vector2 = fall[k+1]
			art.quad(a*lo.x+U*lo.y,b*lo.x+U*lo.y,b*hi.x+U*hi.y,a*hi.x+U*hi.y,hue)
		Props.scallops(art,a*EDGE+U*EAVE,b*EDGE+U*EAVE,2.2,2,TEAL,CREAM)
		art.use(Tiles.BUNTING)
		art.quad(a*(EDGE+0.06)+U*(EAVE-0.5),b*(EDGE+0.06)+U*(EAVE-0.5),b*(EDGE+0.06)+U*(EAVE+0.1),a*(EDGE+0.06)+U*(EAVE+0.1),BRICK)
		art.use(Tiles.PAINTED)
		for k in 2: art.bulb((a.lerp(b,k*0.5))*(EDGE+0.2)+U*(EAVE+0.15),0.2)
	art.pipe(U*15,U*31,0.2,Props.GOLD,6)
	art.oval(U*24.4,Vector3(1.1,0.7,1.1),MUSTARD,8,5)
	Props.flag(art,U*25,6.2,MUSTARD,4.6)
	# Trapezes and hoops, well over a jumping wizard.
	for i in 2:
		var p:Vector3 = park._rad(PI*i+0.6)*7
		for s in [-0.7,0.7]: art.pipe(p+Vector3(s,8.6,0),p+Vector3(s,15.6,0),0.04,CREAM,3,-1.0,false)
		art.pipe(p+Vector3(-0.8,8.6,0),p+Vector3(0.8,8.6,0),0.08,WOOD,5)
	# A painted ring under the prize.
	art.disc(U*0.06,5.5,Tiles.GAUGE,Props.TARGET,20)
	for i in 8:
		# Halfway between the stand's route mouths, rotated with the stand.
		var local_p:Vector3 = park._rad(TAU*(i+0.5)/8)*EDGE
		var world_p:Vector3 = art.frame*local_p
		local_p.y = park.ground_height(world_p)-at.y
		var foot := local_p.y
		for k in 5:
			var y0 := lerpf(foot+0.9,EAVE,k/5.0)
			art.pipe(Vector3(local_p.x,y0,local_p.z),Vector3(local_p.x,lerpf(foot+0.9,EAVE,(k+1)/5.0),local_p.z),0.36,BRICK if (k+i)%2 else CREAM,8,-1.0,false,true)
		art.use(Tiles.METAL)
		art.pipe(local_p-U,local_p+U*0.9,0.55,INK,8,0.42)
		art.use(Tiles.PAINTED)
		art.oval(Vector3(local_p.x,EAVE+0.35,local_p.z),Vector3.ONE*0.45,Props.GOLD,6,4)
		# Guy ropes to a peg on the deck.
		var peg:Vector3 = art.frame.affine_inverse()*_ground(art.frame*(local_p*Vector3(1,0,1)*1.2))
		art.pipe(Vector3(local_p.x,EAVE,local_p.z),peg,0.045,CREAM,3,-1.0,false)
		art.pipe(peg-U*0.1,peg+U*0.5,0.1,TIMBER,5)
		_post(Vector3(world_p.x,at.y+local_p.y-1.0,world_p.z),0.4,EAVE+1-local_p.y)
	art.flush(self,"Big Top")

func _helter_skelter(at:Vector3):
	at = _ground(at)
	art.place(at,atan2(-at.x,-at.z))
	art.use(Tiles.STONE)
	art.pipe(-U*0.5,U*0.7,4.0,Color("a98a96"),14,3.85,true,true)
	art.use(Tiles.GRAIN)
	for i in 8:
		var y := i*2.4
		art.pipe(U*y,U*(y+2.4),3.6-i*0.15,CREAM if i%2 else PLUM,14,3.6-(i+1)*0.15,false,true)
	art.use(Tiles.PAINTED)
	art.pipe(U*19.2,U*19.7,3.6,INK,14)
	art.lathe(U*19.2,[Vector2(2.4,-0.9),Vector2(3.6,0)],Props.GOLD,14)
	for i in 14:
		var d:Vector3 = park._rad(TAU*i/14)
		art.bulb(d*3.65+U*19.45,0.17)
	# Look-out with a rail, open to the sky under a shingled cap.
	for i in 7:
		var d:Vector3 = park._rad(TAU*i/7)
		var e:Vector3 = park._rad(TAU*(i+1)/7)
		art.pipe(d*3.0+U*19.6,d*3.0+U*22.0,0.14,CREAM,5)
		art.pipe(d*3.0+U*20.6,e*3.0+U*20.6,0.08,BRICK,4,-1.0,false)
	art.use(Tiles.SHINGLE)
	art.lathe(U*21.7,[Vector2(4.0,0),Vector2(2.7,1.2),Vector2(1.3,3.2),Vector2(0,5.2)],PLUM,14)
	Props.flag(art,U*26.6,3.4,MUSTARD,2.6)
	# Door and windows between the turns of the slide.
	for i in 6:
		var a := i*2.4
		var y := 1.0 if i==0 else 3.0+i*2.7
		var wall := 3.6-y/2.4*0.15
		var rot := Basis(U,a)
		if i==0:
			var o := rot.z*(wall+0.32)
			art.picture(o-rot.x*0.9-U*0.3,o+rot.x*0.9-U*0.3,o+rot.x*0.9+U*2.6,o-rot.x*0.9+U*2.6,Tiles.GAUGE,Props.DOOR)
			continue
		art.box(rot.z*wall+U*(y+0.8),Vector3(1.3,1.7,0.35),CREAM,rot)
		art.box(rot.z*(wall+0.1)+U*(y+0.8),Vector3(0.95,1.35,0.3),Color("2a3560"),rot)
		art.box(rot.z*(wall+0.16)+U*(y+0.8),Vector3(0.10,1.35,0.3),CREAM,rot)
	var turns := 48
	for i in turns:
		var a:Vector3 = park._rad(i*0.36)
		var b:Vector3 = park._rad((i+1)*0.36)
		var y := 18.6-i*0.375
		var next := y-0.375
		var inner := 3.6-y/2.4*0.15-0.1
		art.quad(a*inner+U*y,b*inner+U*next,b*(inner+1.6)+U*(next+0.1),a*(inner+1.6)+U*(y+0.1),MUSTARD)
		art.quad(a*(inner+1.6)+U*(y-0.35),b*(inner+1.6)+U*(next-0.35),b*(inner+1.75)+U*(next+0.75),a*(inner+1.75)+U*(y+0.75),BRICK if i%2 else CREAM)
		art.quad(b*inner+U*(next-0.5),a*inner+U*(y-0.5),a*(inner+1.6)+U*(y-0.35),b*(inner+1.6)+U*(next-0.35),Color("a8691c"))
		if i%2: art.bulb(a*(inner+1.8)+U*(y+0.88),0.13)
	_post(at-U*0.5,3.7,20)
	art.flush(self,"Helter Skelter")

# The deck runs between the legs, so the wheel turns right over the traffic.
func _big_wheel(at:Vector3):
	at = _ground(at)
	var yaw := atan2(-at.x,-at.z)
	art.place(at,yaw)
	var hub := U*WHEEL_HUB
	for z in [-2.6,2.6]:
		for x in [-1,1]:
			var foot := Vector3(x*17.0,-1,z*1.8)
			var head := Vector3(0,WHEEL_HUB,z)
			# Each leg is a lattice of two spars.
			var gap := Vector3(x*0.75,0,0)
			art.use(Tiles.METAL)
			for s in [-1,1]: art.pipe(foot+gap*s,head+gap*s*0.35,0.34,TEAL,5,0.26,false)
			for k in 11:
				var a := foot.lerp(head,(k+0.4)/11.5)
				var b := foot.lerp(head,(k+1.4)/11.5)
				var side := gap*(1 if k%2 else -1)*lerpf(1.0,0.35,k/11.0)
				art.pipe(a+side,b-side,0.11,CREAM,4,-1.0,false)
			art.use(Tiles.STONE)
			art.box(foot+U*0.9,Vector3(3.0,1.8,2.7),Color("a98a96"))
			art.use(Tiles.METAL)
			art.box(foot+U*1.9,Vector3(2.4,0.35,2.1),INK)
			art.use(Tiles.PAINTED)
			_post(art.frame*foot,0.95,7)
			for k in 7: art.bulb(foot.lerp(head,(k+1.5)/8.0)+Vector3(0,0,signf(z)*0.45),0.2)
		for y in [11.0,20.0]:
			var reach:float = 17.0*(1-(y+1)/(WHEEL_HUB+1))
			art.pipe(Vector3(-reach,y,lerpf(z*1.8,z,y/WHEEL_HUB)),Vector3(reach,y,lerpf(z*1.8,z,y/WHEEL_HUB)),0.2,TEAL,5,-1.0,false)
	art.use(Tiles.METAL)
	art.pipe(hub-Vector3(0,0,3.6),hub+Vector3(0,0,3.6),1.0,INK,10)
	art.flush(self,"Wheel legs")
	for z in [-1.5,1.5]:
		var face := Basis(Vector3.RIGHT,PI/2 if z>0 else -PI/2)
		art.disc(Vector3(0,0,z*2.5),2.6,Tiles.GAUGE,Props.TARGET,16,face)
		art.pipe(Vector3(0,0,z*2.45),Vector3(0,0,z*1.2),2.75,BRICK,16)
		for i in 24:
			var a := Vector3(cos(TAU*i/24),sin(TAU*i/24),0)
			var b := Vector3(cos(TAU*(i+1)/24),sin(TAU*(i+1)/24),0)
			var depth := Vector3(0,0,z)
			art.pipe(a*WHEEL_SIZE+depth,b*WHEEL_SIZE+depth,0.3,BRICK if i%2 else CREAM,5,-1.0,false)
			art.pipe(a*(WHEEL_SIZE-3)+depth,b*(WHEEL_SIZE-3)+depth,0.16,TEAL,4,-1.0,false)
			art.pipe(a*(WHEEL_SIZE-3 if i%2 else WHEEL_SIZE)+depth,b*(WHEEL_SIZE if i%2 else WHEEL_SIZE-3)+depth,0.1,CREAM,3,-1.0,false)
			for k in 2: art.bulb((a.lerp(b,k*0.5))*(WHEEL_SIZE+0.25)+depth*1.25,0.24,Color("ffd76a") if k else Color("ff8f6a"))
			if i%2==0:
				art.pipe(depth*1.6,a*WHEEL_SIZE+depth,0.13,CREAM,4,-1.0,false)
				art.bulb(a*12+depth*1.4,0.24)
				if z>0: art.pipe(a*WHEEL_SIZE-depth,a*WHEEL_SIZE+depth,0.15,INK,4)
	art.flush(wheel,"Wheel",false)
	add_child(wheel)
	wheel.transform = Transform3D(Basis(U,yaw),at+U*WHEEL_HUB)
	cabins.transform_format = MultiMesh.TRANSFORM_3D
	cabins.use_colors = true
	cabins.use_custom_data = true
	cabins.mesh = _model("cabin",func():
		# A tub with benches under a striped parasol.
		art.use(Tiles.PAINTED,true)
		art.lathe(-U*3.3,[Vector2(0,0),Vector2(1.0,0),Vector2(1.55,0.5),Vector2(1.65,1.35)],Color.WHITE,10)
		art.use(Tiles.PAINTED)
		art.lathe(-U*3.3,[Vector2(1.65,1.3),Vector2(1.76,1.36),Vector2(1.76,1.52),Vector2(1.55,1.54),Vector2(1.45,0.9),Vector2(0,0.8)],CREAM,10)
		art.lathe(-U*3.3,[Vector2(1.60,0.55),Vector2(1.68,0.62),Vector2(1.66,0.78)],Props.GOLD,10)
		for i in 4:
			var d := Vector3(sin(TAU*(i+0.5)/4),0,cos(TAU*(i+0.5)/4))*1.5
			art.pipe(d-U*1.8,d-U*0.35,0.07,INK,4)
		for i in 10:
			var a := Vector3(sin(TAU*i/10),0,cos(TAU*i/10))
			var b := Vector3(sin(TAU*(i+1)/10),0,cos(TAU*(i+1)/10))
			art.use(Tiles.CANVAS,i%2==0)
			var hue := Color.WHITE if i%2==0 else CREAM
			art.quad(a*2.0-U*0.45,b*2.0-U*0.45,b*1.0+U*0.1,a*1.0+U*0.1,hue)
			art.tri(a*1.0+U*0.1,b*1.0+U*0.1,U*0.45,hue)
			art.use(Tiles.CANVAS,i%2==1)
			art.tri(a*2.0-U*0.45,(a+b)*1.0-U*0.85,b*2.0-U*0.45,CREAM if i%2==0 else Color.WHITE)
		art.use(Tiles.PAINTED))
	cabins.instance_count = CABINS
	for i in CABINS: cabins.set_instance_custom_data(i,[Color("ff6a4a"),Color("35d0cf"),Color("ffcb35"),Color("c46be0")][i%4])
	_batch("Cabins",cabins).transform = wheel.transform

func _batch(label:String, batch:MultiMesh) -> MultiMeshInstance3D:
	# Without a color of their own the instances multiply the paint by black.
	for i in batch.instance_count: batch.set_instance_color(i,Color.WHITE)
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.multimesh = batch
	if not label.begins_with("Trees"): node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node,true)
	return node

func _coaster():
	var default_coaster := Grounds.stand(Grounds.COASTER).affine_inverse()
	var current_coaster:Transform3D = park.grounds.stand_transform(Grounds.COASTER)
	var track_pts := []
	for pt in TRACK:
		var local_pt:Vector3 = default_coaster * pt
		var world_pt:Vector3 = current_coaster * Vector3(local_pt.x, 0.0, local_pt.z)
		world_pt.y = pt.y
		track_pts.append(world_pt)
	var count := track_pts.size()
	for i in count+1:
		var tangent:Vector3 = (track_pts[(i+1)%count]-track_pts[(i+count-1)%count])/6.0
		rail.add_point(track_pts[i%count],-tangent,tangent)
	var length := rail.get_baked_length()
	var steps := int(length/4.5)
	var spots := []
	for i in steps+1: spots.append(rail.sample_baked(length*i/steps))
	for i in steps:
		var a:Vector3 = spots[i]
		var b:Vector3 = spots[i+1]
		var side := (b-a).cross(U).normalized()
		var next:Vector3 = side if i==steps-1 else (spots[(i+2)%(steps+1)]-b).cross(U).normalized()
		for s in [-1,1]: art.pipe(a+side*s*1.1,b+next*s*1.1,0.17,BRICK,5,-1.0,false)
		art.pipe(a-U*0.75,b-U*0.75,0.24,TEAL,5,-1.0,false)
		art.use(Tiles.GRAIN)
		var along := Basis.looking_at(-side.cross(U))
		for k in 2:
			var tie := a.lerp(b,k*0.5)-U*0.2
			art.box(tie,Vector3(3,0.2,0.5),CREAM,along)
			art.box(tie-U*0.3,Vector3(0.4,0.6,0.3),CREAM,along)
		art.use(Tiles.PAINTED)
		if i%2: art.bulb(a+side*1.65-U*0.1,0.2)
		if i%3: continue
		# Timber trestles never stand on a ramp.
		var foot := _ground(a)
		if _on_ramp(a) or not _clear_of_interactables(foot, 3.0): continue
		var tall := a.y-foot.y
		var spread := func(y:float) -> float: return lerpf(2.4,0.9,clampf(y/tall,0,1))
		for s in [-1,1]:
			art.use(Tiles.GRAIN)
			art.pipe(foot+side*s*2.4-U,a+side*s*0.9-U*0.2,0.26,WOOD,5,-1.0,false)
			art.use(Tiles.STONE)
			art.box(foot+side*s*2.4+U*0.15,Vector3(1.1,0.7,1.1),Color("a98a96"),along)
			_post(foot+side*s*2.2-U,0.3,5)
		art.use(Tiles.GRAIN)
		for y in range(3,int(tall)-1,5):
			var top := minf(y+5.0,tall-0.6)
			art.pipe(foot+side*spread.call(y)+U*y,foot-side*spread.call(y)+U*y,0.15,WOOD,4,-1.0,false)
			art.pipe(foot+side*spread.call(y)+U*y,foot-side*spread.call(top)+U*top,0.11,TIMBER,3,-1.0,false)
			art.pipe(foot-side*spread.call(y)+U*y,foot+side*spread.call(top)+U*top,0.11,TIMBER,3,-1.0,false)
		art.use(Tiles.PAINTED)
	art.flush(self,"Coaster")
	cars.transform_format = MultiMesh.TRANSFORM_3D
	cars.use_colors = true
	cars.use_custom_data = true
	cars.mesh = _model("car",func():
		art.use(Tiles.PAINTED,true)
		art.box(U*0.72,Vector3(2.0,0.75,3.0),Color.WHITE)
		art.oval(Vector3(0,0.78,-1.5),Vector3(1.0,0.55,0.75),Color.WHITE,10,6,Basis.IDENTITY,true)
		art.use(Tiles.PAINTED)
		for x in [-1,1]:
			art.box(Vector3(x*1.03,0.75,0),Vector3(0.08,0.2,3.0),CREAM)
			art.box(Vector3(x*0.95,1.2,0.2),Vector3(0.16,0.35,2.4),INK)
			art.oval(Vector3(x*0.45,0.95,-2.12),Vector3.ONE*0.16,CREAM,6,4)
			for z in [-1.0,1.0]: art.pipe(Vector3(x*0.85,0.22,z),Vector3(x*1.12,0.22,z),0.27,INK,8)
			for z in [-0.1,1.15]:
				art.box(Vector3(x*0.45,1.3,z),Vector3(0.72,1.0,0.22),INK)
				art.box(Vector3(x*0.45,1.0,z-0.35),Vector3(0.72,0.22,0.55),BRICK)
		for z in [-0.75,0.55]: art.pipe(Vector3(-0.85,1.45,z),Vector3(0.85,1.45,z),0.07,Props.GOLD,5))
	cars.instance_count = CARS
	for i in CARS: cars.set_instance_custom_data(i,Color("ff6a4a") if i%2==0 else Color("35d0cf"))
	_batch("Coaster cars",cars)

func _on_ramp(at:Vector3) -> bool:
	for piece in park.grounds.pieces:
		if piece.kind==Grounds.FLAT: continue
		var p:Vector2 = piece.locate(at)
		if absf(p.x)<piece.half.x+3.5 and absf(p.y)<piece.half.y+9: return true
	return false

# Open floor: clear of pieces, launchers, stations, paths and jump run-ups.
func _clear_of_interactables(p:Vector3, margin:float) -> bool:
	for pad in park.pads:
		if Vector2(p.x-pad.x,p.z-pad.z).length()<margin+2: return false
	for striker in park.strikers:
		if Vector2(p.x-striker[0].x,p.z-striker[0].z).length()<margin+6: return false
	for st in park.grounds.stations:
		if Vector2(p.x-st.pos.x,p.z-st.pos.z).length()<margin+7: return false
	return true

func _open(p:Vector3, margin:float) -> bool:
	if not _clear_of_interactables(p, margin): return false
	for frame in park.jump_frames:
		var local:Vector3 = frame.affine_inverse()*p
		if absf(local.x)<8+margin and local.z<16 and local.z>-70: return false
	# Leave room to run out at the foot of every ramp.
	for ride in park.grounds.rides+park.grounds.crests:
		var foot:Vector3 = ride[-1]
		var away:Vector3 = foot-ride[-2]
		away.y = 0
		var end:Vector3 = foot+away.normalized()*34
		if foot.y<1 and Geometry3D.get_closest_point_to_segment(p,foot,end).distance_to(p)<10+margin: return false
	return park.grounds.clearance(p)>margin

# Stalls ring the plaza between the ramps. Lamps and bunting line each ramp.
func _midway():
	var made := 0
	for i in 30:
		var angle := TAU*i/30
		var p:Vector3 = park._rad(angle)*38
		if i%2 or not _open(p,5): continue
		var spot := _ground(p)
		var kind := made%6
		var node := MeshInstance3D.new()
		node.name = "Stall"
		node.mesh = _model("stall%d" % kind,func(): Props.stall(art,kind,Props.HUES[kind%5]))
		node.transform = Transform3D(Basis(U,angle+PI),spot)
		add_child(node,true)
		made += 1
		var shape := BoxShape3D.new()
		shape.size = Vector3(7.6,4.4,3.6)
		park._collider(park.solid,shape,spot+U*1.7,angle+PI)
	# A mesh for each quarter of the park, so those out of view are skipped.
	var ramps:Array = park.grounds.pieces.filter(func(piece): return piece.kind==Grounds.RAMP)
	var quarter := func(piece) -> int: return int(piece.frame.origin.x>0)+2*int(piece.frame.origin.z>0)
	ramps.sort_custom(func(a,b): return quarter.call(a)<quarter.call(b))
	for n in ramps.size():
		var piece = ramps[n]
		var gaps := maxi(1,roundi(piece.half.y*2/14))
		for side in [-1,1]:
			var before := Vector3.INF
			for i in gaps+1:
				var z:float = lerpf(-piece.half.y+0.6,piece.half.y-0.6,float(i)/gaps)
				var p:Vector3 = piece.surface(side*(piece.half.x-0.45),z)
				Props.lantern(art,p,5.0)
				if before!=Vector3.INF: Props.bunting(art,before+U*4.9,p+U*4.9,i*2)
				before = p
		if n==ramps.size()-1 or quarter.call(ramps[n+1])!=quarter.call(piece): art.flush(self,"Midway")

# Timber ribs and playbills on every tall wall that faces open ground.
func _walls():
	var number := 0
	for piece in park.grounds.pieces:
		if piece.kind==Grounds.KICKER: continue
		var sides := [[1,0],[-1,0]]
		if piece.kind==Grounds.FLAT: sides += [[0,1],[0,-1]]
		for way in sides:
			var long:float = piece.half.x if way[0]==0 else piece.half.y
			var gap := 8.0 if piece.kind==Grounds.FLAT else 12.0
			var count := int(long*2/gap)
			for i in count:
				var along := -long+gap*(i+0.5)+(long*2-count*gap)/2
				var at := Vector2(way[0]*piece.half.x,along) if way[0] else Vector2(along,way[1]*piece.half.y)
				var tall:float = piece.top(at.x,at.y)
				if tall<8.0: continue
				var foot:Vector3 = piece.frame*piece.spot(at.x,at.y,0)
				var out:Vector3 = (piece.frame*piece.spot(at.x+way[0],at.y+way[1],0)-foot).normalized()
				if park.ground_height(foot+out*2.0)>0.1: continue
				art.place(foot+out*0.02,atan2(out.x,out.z))
				var y := 2.0+(number*7)%3*0.5
				var hue:Color = piece.hue
				number += 1
				if number%4!=3:
					art.use(Tiles.GRAIN)
					art.box(Vector3(0,y+2.1,0.05),Vector3(3.5,4.6,0.16),TIMBER)
					var tilt := Basis(Vector3.BACK,0.04*((number*5)%3-1))
					var c := Vector3(0,y+2.1,0.15)
					art.picture(c+tilt*Vector3(-1.55,-2.05,0),c+tilt*Vector3(1.55,-2.05,0),c+tilt*Vector3(1.55,2.05,0),c+tilt*Vector3(-1.55,2.05,0),Tiles.POSTER_DOG+(number*3)%4)
				else:
					art.disc(Vector3(0,y+2.4,0.16),2.3,Tiles.GAUGE,Props.TARGET,16,Basis(Vector3.RIGHT,PI/2))
					art.use(Tiles.GRAIN)
					art.pipe(Vector3(0,y+2.4,-0.1),Vector3(0,y+2.4,0.13),2.5,TIMBER,16)
				if piece.kind==Grounds.FLAT:
					art.use(Tiles.GRAIN)
					art.box(Vector3(gap/2,(tall-2.2)/2,0.06),Vector3(0.55,tall-2.2,0.4),hue.darkened(0.25))
					art.box(Vector3(gap/2,0.5,0.1),Vector3(0.95,1.2,0.55),INK)
					art.box(Vector3(gap/2,tall-2.3,0.12),Vector3(0.95,0.35,0.55),Props.GOLD)
	art.flush(self,"Playbills",false)

# The same edge as ground.gdshader, without its wobble.
func _on_track(p:Vector3, margin:float) -> bool:
	var r := Vector2(p.x,p.z).length()
	if r<Grounds.PLAZA+margin or absf(r-Grounds.RING)<Grounds.RING_HALF+margin: return true
	for path in park.paths:
		var a := Vector2(path.x,path.y)
		var b := Vector2(path.z,path.w)
		if Geometry2D.get_closest_point_to_segment(Vector2(p.x,p.z),a,b).distance_to(Vector2(p.x,p.z))<6.0+margin: return true
	return false

func _turf(p:Vector3) -> Color:
	var tint := meadow
	for stand in park.grounds.stands:
		var near := 1.0-smoothstep(stand.spread*0.55,stand.spread,Vector2(p.x-stand.at.x,p.z-stand.at.z).length())
		tint = tint.lerp(stand.grass,near)
	return tint

# Sort instances into plots, so those out of view are skipped.
func _scatter(plots:Dictionary, model:String, at:Transform3D, tint:Color):
	var side := PLOT if model=="Grass" else PLOT*2
	var key := [model,floori(at.origin.x/side),floori(at.origin.z/side)]
	if not plots.has(key): plots[key] = []
	plots[key].append([at,tint])

func _plant():
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var plots := {}
	for kind in 3:
		var made := 0
		for _try in 900:
			if made>=TREES: break
			var p:Vector3 = park._rad(rng.randf()*TAU)*rng.randf_range(50,240)
			if absf(p.length()-Grounds.RING)<Grounds.RING_HALF+4 or not _open(p,6): continue
			made += 1
			var size := rng.randf_range(0.8,1.55)
			# Autumn: pull the leaves toward the nearest stand's grass.
			var tint:Color = _turf(p).lerp([SAGE,MUSTARD,BRICK][rng.randi_range(0,2)],0.45)
			var basis := Basis(U,rng.randf()*TAU).scaled(Vector3(size,size*rng.randf_range(0.9,1.2),size))
			_scatter(plots,"Trees%d" % kind,Transform3D(basis,p),tint)
			# Undergrowth round the trunk.
			for i in 3: _tuft(plots,rng,p+park._rad(rng.randf()*TAU)*rng.randf_range(0.5,1.6))
	# Piles lean on the tall walls, out of every line a wizard rides. Their own
	# body keeps them from disturbing contacts with the land.
	var props := StaticBody3D.new()
	props.name = "Piles"
	props.collision_layer = park.solid.collision_layer
	props.collision_mask = park.solid.collision_mask
	add_child(props)
	var piles := 0
	for _try in 500:
		if piles>=PILES: break
		var piece = park.grounds.pieces[rng.randi()%park.grounds.pieces.size()]
		if piece.kind!=Grounds.FLAT: continue
		var turn := Basis(U,PI/2*rng.randi_range(0,3))
		var reach:float = piece.half.x if absf(turn.z.x)>0.5 else piece.half.y
		var width:float = piece.half.y if absf(turn.z.x)>0.5 else piece.half.x
		var local := turn*Vector3(rng.randf_range(-width+4,width-4),0,reach+1.35)
		var p:Vector3 = piece.frame*local
		if not _tucked(p,piece): continue
		var out:Vector3 = piece.frame.basis*turn.z
		var yaw := atan2(out.x,out.z)
		_scatter(plots,"Pile%d" % (piles%4),Transform3D(Basis(U,yaw),p),Color.WHITE)
		var shape := BoxShape3D.new()
		shape.size = Vector3(3.8,2.4,1.9) if piles%4!=3 else Vector3(2.4,2.4,1.6)
		park._collider(props,shape,p+U*1.2,yaw)
		piles += 1
	for i in TUFTS:
		var p:Vector3 = park._rad(rng.randf()*TAU)*sqrt(rng.randf_range(34.0*34.0,247.0*247.0))
		# Grass grows in drifts.
		if sin(p.x*0.13+sin(p.z*0.09)*2)+sin(p.z*0.15)<-0.5: continue
		for k in 2: _tuft(plots,rng,p+Vector3(rng.randf_range(-1.6,1.6),0,rng.randf_range(-1.6,1.6)))
	# Weeds, bushes and stones along the foot of the walls.
	for piece in park.grounds.pieces:
		var sides := [[1,0],[-1,0]]
		if piece.kind==Grounds.FLAT: sides += [[0,1],[0,-1]]
		for way in sides:
			var long:float = piece.half.x if way[0]==0 else piece.half.y
			var along := -long+rng.randf()*2
			while along<long:
				var out := rng.randf_range(0.25,0.7)
				var at := Vector2(way[0]*(piece.half.x+out),along) if way[0] else Vector2(along,way[1]*(piece.half.y+out))
				along += rng.randf_range(1.0,2.6)
				var high:float = piece.top(clampf(at.x,-piece.half.x,piece.half.x),clampf(at.y,-piece.half.y,piece.half.y))
				if high<0.8: continue
				var p:Vector3 = piece.frame*piece.spot(at.x,at.y,0)
				if not _tuft(plots,rng,p,1.25): continue
				if high>5.0 and rng.randf()<0.11 and _clear_of_interactables(p,0):
					var size := rng.randf_range(0.7,1.25)
					_scatter(plots,"Bush%d" % rng.randi_range(0,2),Transform3D(Basis(U,rng.randf()*TAU).scaled(Vector3.ONE*size),p),_turf(p).lerp(SAGE,0.4))
	for key in plots: _plot(key[0],plots[key])

# Room against a wall for a pile, away from ramps, runs, rides and other piles.
func _tucked(p:Vector3, wall) -> bool:
	if p.length()>Grounds.RADIUS-12 or _on_track(p,3) or not _clear_of_interactables(p,2): return false
	for spot in tucked:
		if spot.distance_to(p)<12: return false
	for piece in park.grounds.pieces:
		if piece==wall: continue
		var at:Vector2 = piece.locate(p)
		if absf(at.x)<piece.half.x+6 and absf(at.y)<piece.half.y+6: return false
	tucked.append(p)
	return true

func _tuft(plots:Dictionary, rng:RandomNumberGenerator, p:Vector3, size := 1.0) -> bool:
	if _on_track(p,0.8) or p.length()>Grounds.RADIUS-0.6 or park.ground_height(p)>0.01: return false
	# Mostly turf, with flowers in patches and the odd stand of tall grass.
	var row := 0 if rng.randf()<0.62 else 3
	var bed := sin(p.x*0.11+1.7)*sin(p.z*0.12)
	if bed>0.35 and rng.randf()<0.7: row = 1
	elif bed<-0.55 and rng.randf()<0.5: row = 2
	size *= rng.randf_range(0.75,1.3)
	var tint := _turf(p)
	tint.a = row # foliage.gdshader picks the cut-outs with it.
	_scatter(plots,"Grass",Transform3D(Basis(U,rng.randf()*TAU).scaled(Vector3(size,size*(1.25 if row==2 else 1.0),size)),p),tint)
	return true

func _plot(model:String, items:Array):
	var grass := model=="Grass"
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.use_custom_data = true
	batch.mesh = _blades() if grass else _model(model,func():
		var kind := int(model.right(1))
		if model.begins_with("Trees"): Props.tree(art,kind)
		elif model.begins_with("Pile"): Props.pile(art,kind)
		else: Props.bush(art,kind))
	batch.instance_count = items.size()
	for i in items.size():
		batch.set_instance_transform(i,items[i][0])
		batch.set_instance_custom_data(i,items[i][1])
	var node := _batch(model+"-",batch) # Godot numbers the repeats.
	if model.begins_with("Pile"): node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# Measured from the middle of the plot, so allow for its far corner.
	if grass: node.visibility_range_end = 72+PLOT*0.71
	elif model.begins_with("Bush"): node.visibility_range_end = 110+PLOT*1.42

# Three crossed cards, each a different cut-out from the first row of the sheet.
func _blades() -> ArrayMesh:
	var label := "blades"
	if not park.models.has(label):
		for i in 3:
			var x := Vector3(cos(PI*i/3),0,sin(PI*i/3))*0.62
			var part := Rect2(i/4.0+0.004,0.004,0.242,0.242)
			var off := Vector3(sin(i*2.1),0,cos(i*2.1))*0.22
			art.picture(off-x,off+x,off+x+U*1.24,off-x+U*1.24,Tiles.TUFTS,part)
		park.models[label] = art.bake()
	park.models[label].surface_set_material(0,park.foliage)
	return park.models[label]

# Unreachable tents and towers beyond the fence, softened by the haze.
func _skyline():
	for i in 36:
		var yaw := TAU*i/36
		art.place(park._rad(yaw)*(272+(i*7)%5*4)+U*6,yaw+PI)
		var hue:Color = [BRICK,TEAL,MUSTARD,PLUM][(i*5)%4]
		if i%6==3:
			_far_ride(i/6,hue)
		else:
			var wide := 13.0+(i*3)%4*1.6
			var tall := 11.0+(i*5)%7*1.7
			for j in 12:
				var a:Vector3 = park._rad(TAU*j/12)*wide
				var b:Vector3 = park._rad(TAU*(j+1)/12)*wide
				var stripe := CREAM if j%2 else hue
				var roof := hue if j%2 else CREAM
				art.use(Tiles.CANVAS)
				art.quad(a-U*8,b-U*8,b+U*tall,a+U*tall,stripe)
				art.quad(a*1.12+U*(tall-0.6),b*1.12+U*(tall-0.6),b*0.5+U*(tall+4.6),a*0.5+U*(tall+4.6),roof)
				art.tri(a*0.5+U*(tall+4.6),b*0.5+U*(tall+4.6),U*(tall+12),roof)
				Props.scallops(art,a*1.12+U*(tall-0.6),b*1.12+U*(tall-0.6),2.0,2,hue,CREAM)
				if j%2: art.bulb((a*1.12)+U*(tall-0.4),0.4)
			# A dark doorway facing the park, and its flag.
			art.use(Tiles.CANVAS)
			art.tri(Vector3(-3.2,-6,wide*0.99),Vector3(3.2,-6,wide*0.99),Vector3(0,6,wide*0.99),INK)
			Props.flag(art,U*(tall+11.5),5.5,MUSTARD if i%2 else BRICK,5.0)
		if i%9==8: art.flush(self,"Skyline",false)

func _far_ride(kind:int, hue:Color):
	match kind%3:
		0: # Water tower with a ladder and hoops.
			art.use(Tiles.GRAIN)
			for x in [-3,3]:
				for z in [-3,3]: art.pipe(Vector3(x*1.4,-8,z*1.4),Vector3(x,24,z),0.45,WOOD,4)
			for y in [2,12]:
				for s in [-1,1]: art.pipe(Vector3(-4*s,y,3.6),Vector3(3.4*s,y+10,3.2),0.22,TIMBER,3)
			art.pipe(U*24,U*33,6,hue,12,-1.0,true,true)
			art.use(Tiles.METAL)
			for y in [25.5,31.0]: art.pipe(U*y,U*(y+0.5),6.15,INK,12)
			art.use(Tiles.SHINGLE)
			art.pipe(U*33,U*38,6.8,PLUM if hue==BRICK else BRICK,12,0)
		1: # A second wheel.
			for z in [-1.5,1.5]:
				art.hoop(Vector3(0,22,z),17,0.4,hue,20,4)
				for i in 10: art.pipe(Vector3(0,22,z),Vector3(sin(TAU*i/10)*17,22+cos(TAU*i/10)*17,z),0.18,CREAM,3,-1.0,false)
				for x in [-1,1]: art.pipe(Vector3(x*11,-8,z*2),Vector3(0,22,z),0.6,TEAL,4)
			for i in 10:
				var p := Vector3(sin(TAU*i/10)*17,20.6+cos(TAU*i/10)*17,0)
				art.oval(p,Vector3(1.8,1.4,1.8),Props.HUES[i%5],6,4)
				art.bulb(p+U*2.2,0.5)
		2: # The world's largest frankfurter.
			art.use(Tiles.METAL)
			for x in [-1,1]: art.pipe(Vector3(x*4,-8,0),Vector3(x*3,17,0),0.7,INK,6)
			art.use(Tiles.PAINTED)
			Props.hot_dog(art,U*22,9.5,Basis(Vector3.RIGHT,0.95)*Basis(Vector3.BACK,0.35))
