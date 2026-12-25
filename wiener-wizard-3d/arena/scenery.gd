extends Node3D

# Landmarks and dressing. Anything a wizard could hit at speed is either
# overhead, thin, or a big obvious shape with a matching collider.
const Paint = preload("res://arena/paint.gd")
const Grounds = preload("res://arena/grounds.gd")
const U := Vector3.UP
const BRICK := Color("d8432f")
const CREAM := Color("f2d79a")
const TEAL := Color("139aa6")
const MUSTARD := Color("f0a41c")
const PLUM := Color("8b43b0")
const SAGE := Color("7fae35")
const INK := Color("2b1a2e")
const WOOD := Color("a8622f")
const WHEEL_HUB := 30.0
const WHEEL_SIZE := 24.0
const CABINS := 12
const CARS := 5
const TRACK := [Vector3(-62,30,98),Vector3(-22,42,132),Vector3(36,33,140),Vector3(88,42,132),
	Vector3(112,28,100),Vector3(82,34,82),Vector3(40,29,96),Vector3(0,37,84),Vector3(-36,28,78)]

var park
var art := Paint.new()
var wheel := Node3D.new()
var cabins := MultiMesh.new()
var cars := MultiMesh.new()
var rail := Curve3D.new()
var clock := 0.0

func build(owner_park):
	park = owner_park
	art.material = park.paint
	_big_top(park.grounds.stand_transform(Grounds.BIG_TOP).origin)
	_helter_skelter(park.grounds.stand_transform(Grounds.HELTER).origin)
	art.flush(self,"Tents")
	_big_wheel(park.grounds.stand_transform(Grounds.BIG_WHEEL).origin)
	_coaster()
	_midway()
	_trees()
	_skyline()
	_process(0)

func _process(dt:float):
	clock += dt
	wheel.rotation.z = clock*0.11
	for i in CABINS:
		var a := TAU*i/CABINS+wheel.rotation.z
		cabins.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(cos(a),sin(a),0)*WHEEL_SIZE))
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

# Open sides: ride straight through and out onto any of the four routes.
func _big_top(at:Vector3):
	var yaw := atan2(-at.x,-at.z)
	at = _ground(at)
	art.place(at,yaw)
	const EDGE := 19.0
	const EAVE := 10.0
	for i in 24:
		var a:Vector3 = park._rad(TAU*i/24)
		var b:Vector3 = park._rad(TAU*(i+1)/24)
		var hue := BRICK if i%2 else CREAM
		art.quad(a*EDGE+U*EAVE,b*EDGE+U*EAVE,b*8+U*15.5,a*8+U*15.5,hue)
		art.quad(a*8+U*15.5,b*8+U*15.5,b*0.5+U*24,a*0.5+U*24,hue)
		art.quad(a*EDGE+U*(EAVE-1.7),b*EDGE+U*(EAVE-1.7),b*EDGE+U*EAVE,a*EDGE+U*EAVE,CREAM if i%2 else TEAL)
	art.pipe(U*23,U*30,0.18,INK,5)
	art.tri(U*30,U*27,Vector3(5,28.5,0),MUSTARD)
	for i in 8:
		# Halfway between the stand's route mouths, rotated with the stand.
		var local_p:Vector3 = park._rad(TAU*(i+0.5)/8)*EDGE
		var world_p:Vector3 = art.frame*local_p
		local_p.y = park.ground_height(world_p)-at.y
		art.pipe(local_p-U,Vector3(local_p.x,EAVE,local_p.z),0.4,CREAM if i%2 else BRICK,6)
		_post(Vector3(world_p.x,at.y+local_p.y-1.0,world_p.z),0.4,EAVE+1-local_p.y)

func _helter_skelter(at:Vector3):
	at = _ground(at)
	art.place(at)
	for i in 8:
		var y := i*2.4
		art.pipe(U*(y-0.5 if i==0 else y),U*(y+2.4),3.6-i*0.15,CREAM if i%2 else PLUM,10,3.6-(i+1)*0.15,false)
	art.pipe(U*19.2,U*19.7,3.6,INK,10)
	art.pipe(U*21.6,U*26,3.7,PLUM,10,0)
	for i in 5: art.pipe(park._rad(TAU*i/5)*2.7+U*19.6,park._rad(TAU*i/5)*2.7+U*21.7,0.16,CREAM,4)
	var turns := 40
	for i in turns:
		var a:Vector3 = park._rad(i*0.42)
		var b:Vector3 = park._rad((i+1)*0.42)
		var y := 18.6-i*0.45
		var next := y-0.45
		var inner := 3.6-y/2.4*0.15-0.1
		art.quad(a*inner+U*y,b*inner+U*next,b*(inner+1.6)+U*(next+0.1),a*(inner+1.6)+U*(y+0.1),MUSTARD)
		art.quad(a*(inner+1.6)+U*(y-0.3),b*(inner+1.6)+U*(next-0.3),b*(inner+1.7)+U*(next+0.75),a*(inner+1.7)+U*(y+0.75),BRICK if i%2 else CREAM)
	_post(at-U*0.5,3.7,20)

# The deck runs between the legs, so the wheel turns right over the traffic.
func _big_wheel(at:Vector3):
	at = _ground(at)
	var yaw := atan2(-at.x,-at.z)
	art.place(at,yaw)
	for z in [-2.6,2.6]:
		for x in [-1,1]:
			var foot := Vector3(x*17.0,-1,z*1.8)
			art.pipe(foot,Vector3(0,WHEEL_HUB,z),0.62,TEAL,6)
			art.box(foot+U,Vector3(2.6,1.6,2.6),INK)
			_post(art.frame*foot,0.95,7)
	art.pipe(Vector3(0,WHEEL_HUB,-3.4),Vector3(0,WHEEL_HUB,3.4),1.0,INK,8)
	art.flush(self,"Wheel legs")
	art.place()
	for z in [-1.5,1.5]:
		for i in 24:
			var a := Vector3(cos(TAU*i/24),sin(TAU*i/24),0)
			var b := Vector3(cos(TAU*(i+1)/24),sin(TAU*(i+1)/24),0)
			var depth := Vector3(0,0,z)
			art.pipe(a*WHEEL_SIZE+depth,b*WHEEL_SIZE+depth,0.3,BRICK if i%2 else CREAM,4)
			if i%2==0:
				art.pipe(depth,a*WHEEL_SIZE+depth,0.15,CREAM,3)
				if z>0: art.pipe(a*WHEEL_SIZE-depth,a*WHEEL_SIZE+depth,0.15,INK,3)
	art.flush(wheel,"Wheel",false)
	add_child(wheel)
	wheel.transform = Transform3D(Basis(U,yaw),at+U*WHEEL_HUB)
	art.box(-U*2.1,Vector3(2.7,1.5,2.4),CREAM)
	art.box(-U*2.9,Vector3(2.8,0.3,2.5),INK)
	art.pipe(-U*0.5,U*0.5,2.0,CREAM,6,0.1)
	for x in [-1,1]: art.pipe(Vector3(x*1.2,-1.4,0),Vector3(x*1.2,-0.4,0),0.1,INK,3)
	cabins.transform_format = MultiMesh.TRANSFORM_3D
	cabins.use_colors = true
	cabins.mesh = art.bake()
	cabins.instance_count = CABINS
	for i in CABINS: cabins.set_instance_color(i,[Color("ff6a4a"),Color("35d0cf"),Color("ffcb35"),Color("c46be0")][i%4])
	var node := _batch("Cabins",cabins)
	node.transform = wheel.transform

func _batch(label:String, batch:MultiMesh) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.multimesh = batch
	if label!="Trees": node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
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
		for s in [-1,1]: art.pipe(a+side*s*1.1,b+next*s*1.1,0.17,BRICK,4)
		art.box(a-U*0.2,Vector3(3,0.2,0.5),CREAM,Basis.looking_at(-side.cross(U)))
		if i%3: continue
		# Timber trestles never stand on a ramp.
		var foot := _ground(a)
		if _on_ramp(a) or not _clear_of_interactables(foot, 3.0): continue
		for s in [-1,1]:
			art.pipe(foot+side*s*2.4-U,a+side*s*0.9-U*0.2,0.24,WOOD,4)
			_post(foot+side*s*2.2-U,0.3,5)
		var tall := a.y-foot.y
		for y in range(3,int(tall)-1,5): art.pipe(foot+side*2.2+U*y,foot-side*2.2+U*(y+1.2),0.13,WOOD,3)
	art.flush(self,"Coaster")
	art.box(U*0.75,Vector3(2.1,0.9,3.1),CREAM)
	art.box(Vector3(0,1.5,1.1),Vector3(2.0,1.1,0.5),INK)
	art.box(Vector3(0,0.9,-1.6),Vector3(1.6,0.5,0.4),MUSTARD)
	cars.transform_format = MultiMesh.TRANSFORM_3D
	cars.use_colors = true
	cars.mesh = art.bake()
	cars.instance_count = CARS
	for i in CARS: cars.set_instance_color(i,Color("ff6a4a") if i%2==0 else Color("35d0cf"))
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
	var hues := [BRICK,TEAL,MUSTARD,PLUM,SAGE]
	var made := 0
	for i in 30:
		var angle := TAU*i/30
		var p:Vector3 = park._rad(angle)*38
		if i%2 or not _open(p,5): continue
		var spot := _ground(p)
		art.place(spot,angle+PI)
		var hue:Color = hues[made%5]
		made += 1
		art.box(Vector3(0,0.55,1.5),Vector3(5.4,1.7,0.5),hue)
		art.box(Vector3(0,1.5,1.5),Vector3(5.7,0.2,1.0),WOOD)
		art.box(Vector3(0,1.7,-1.5),Vector3(5.4,4.0,0.3),INK)
		for x in [-1,1]:
			art.box(Vector3(x*2.6,1.7,0),Vector3(0.25,4.0,3.0),hue)
			art.box(Vector3(x*1.4,1.95,1.5),Vector3(0.5,0.7,0.5),hues[(made+x+2)%5])
		for j in 6:
			var x := -3.0+j
			art.quad(Vector3(x,3.2,2.7),Vector3(x+1,3.2,2.7),Vector3(x+1,4.6,-1.8),Vector3(x,4.6,-1.8),CREAM if j%2 else hue)
			art.quad(Vector3(x,2.6,2.7),Vector3(x+1,2.6,2.7),Vector3(x+1,3.2,2.7),Vector3(x,3.2,2.7),CREAM if j%2 else hue)
		art.box(Vector3(0,5.2,-0.9),Vector3(4.2,1.2,0.25),MUSTARD if made%2 else CREAM)
		var shape := BoxShape3D.new()
		shape.size = Vector3(5.6,4.4,3.6)
		park._collider(park.solid,shape,spot+U*1.7,angle+PI)
	art.place()
	for piece in park.grounds.pieces:
		if piece.kind!=Grounds.RAMP: continue
		var gaps := maxi(1,roundi(piece.half.y*2/14))
		for side in [-1,1]:
			var before := Vector3.INF
			for i in gaps+1:
				var z:float = lerpf(-piece.half.y+0.6,piece.half.y-0.6,float(i)/gaps)
				var p:Vector3 = piece.surface(side*(piece.half.x-0.45),z)
				art.pipe(p-U*0.3,p+U*5.4,0.13,INK,4)
				art.oval(p+U*5.7,Vector3.ONE*0.42,Color("ffe04a"),5,3)
				if before!=Vector3.INF: _bunting(before+U*5.3,p+U*5.3)
				before = p
	art.flush(self,"Midway")

func _bunting(a:Vector3, b:Vector3):
	var hues := [BRICK,CREAM,TEAL,MUSTARD,PLUM]
	var count := int(a.distance_to(b)/2)
	for i in count:
		var p := a.lerp(b,float(i)/count)-U*1.7*sin(PI*i/count)
		var q := a.lerp(b,float(i+1)/count)-U*1.7*sin(PI*(i+1)/count)
		art.tri(p,p.lerp(q,0.42)-U*0.95,p.lerp(q,0.84),hues[i%5])

func _trees():
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	art.pipe(-U*1.2,U*2.6,0.34,Color("5a3026"),5,0.22)
	for i in 3: art.pipe(U*(1.9+i*1.5),U*(4.5+i*1.6),2.3-i*0.55,Color.WHITE.darkened(0.12*(2-i)),6,0)
	var pine := art.bake()
	art.pipe(-U*1.2,U*3,0.36,Color("5a3026"),5,0.25)
	art.oval(U*4.6,Vector3(2.3,2.0,2.2),Color.WHITE,6,4)
	art.oval(Vector3(0.9,5.9,0.3),Vector3(1.5,1.3,1.4),Color.WHITE,5,3)
	var round_tree := art.bake()
	for mesh in [pine,round_tree]:
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = true
		batch.mesh = mesh
		var spots := []
		while spots.size()<48:
			var p:Vector3 = park._rad(rng.randf()*TAU)*rng.randf_range(50,214)
			if not _open(p,6): continue
			spots.append(_ground(p))
		batch.instance_count = spots.size()
		for i in spots.size():
			var size := rng.randf_range(0.8,1.55)
			batch.set_instance_transform(i,Transform3D(Basis(U,rng.randf()*TAU).scaled(Vector3(size,size*rng.randf_range(0.9,1.2),size)),spots[i]))
			# Autumn: pull the leaves toward the nearest stand's grass.
			var tint:Color = Color("8c9f38")
			for stand in park.grounds.stands:
				if spots[i].distance_to(stand.at)<stand.spread: tint = stand.grass
			batch.set_instance_color(i,tint.lerp([SAGE,MUSTARD,BRICK][rng.randi_range(0,2)],0.45))
		_batch("Trees",batch)

# Unreachable tents and towers beyond the fence, softened by the haze.
func _skyline():
	for i in 36:
		var yaw := TAU*i/36
		art.place(park._rad(yaw)*(272+(i*7)%5*4)+U*6,yaw+PI)
		var hue:Color = [BRICK,TEAL,MUSTARD,PLUM][(i*5)%4]
		if i%6==3:
			# Water tower.
			for x in [-3,3]: art.pipe(Vector3(x*1.4,-8,0),Vector3(x,24,0),0.5,WOOD,4)
			art.pipe(U*24,U*33,6,hue,8)
			art.pipe(U*33,U*38,6.6,INK,8,0)
			continue
		var wide := 13.0+(i*3)%4*1.6
		var tall := 11.0+(i*5)%7*1.7
		for j in 10:
			var a:Vector3 = park._rad(TAU*j/10)*wide
			var b:Vector3 = park._rad(TAU*(j+1)/10)*wide
			var stripe := CREAM if j%2 else hue
			art.quad(a-U*8,b-U*8,b+U*tall,a+U*tall,stripe)
			art.tri(a*1.1+U*tall,b*1.1+U*tall,U*(tall+11),hue if j%2 else CREAM)
		art.pipe(U*(tall+10),U*(tall+16),0.25,INK,3)
		art.tri(U*(tall+16),U*(tall+13),Vector3(4,tall+14.5,0),MUSTARD)
	art.flush(self,"Skyline",false)
