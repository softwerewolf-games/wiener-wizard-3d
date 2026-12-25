extends RefCounted

# The park is flat ground plus solid pieces with vertical sides: level slabs,
# ramps that ease in and out, and long runs swept along straights and arcs.
# A chute curls up at both sides and carries a slide through its turns. A surf
# ridge falls away on both sides, too steep to walk. Everything samples the
# highest piece.
#
# Runs are laid between headings, so each leaves a stand square to its edge and
# arrives lined up with the next. tests/flow.gd rides the result and reports
# where the flow breaks. Run it after moving anything.
const Route = preload("res://arena/route.gd")
# The fence's inner face is the reference for movement, combat and scenery.
const RADIUS := 250.0
const RIM := RADIUS-0.5
const SPAWN_LIMIT := RADIUS-2.0
const MOB_LIMIT := RADIUS-1.0
const SHOT_LIMIT := RADIUS+4.0
const PLAZA := 32.0
const RING := 224.0
const RING_HALF := 9.0
const KICK_LENGTH := 18.0
const KICK_HEIGHT := 4.0
const KICK_HALF := 6.0
# Jump ramps along the ring road, back to back so they chain either way.
const KICKERS := 7
const KICKER_START := 0.55
# Loose jump ramps, as position and heading.
const MEADOW_KICKERS := [[Vector3(8,0,-44),2.77]]

# Stands face the plaza: local +z points at it, x runs along the front.
enum {BIG_TOP, BIG_WHEEL, COASTER, HELTER, BLOCK_EAST, BLOCK_SOUTH}
const STANDS := [
	{"at":Vector3(-95,0,-95),"hue":Color("d8432f"),"grass":Color("cf8a3e"),"spread":120.0},
	{"at":Vector3(120,0,-35),"hue":Color("139aa6"),"grass":Color("4f9f78"),"spread":110.0},
	{"at":Vector3(12,0,112),"hue":Color("f0a41c"),"grass":Color("c9a336"),"spread":105.0},
	{"at":Vector3(-124,0,64),"hue":Color("8b43b0"),"grass":Color("9a6699"),"spread":85.0},
	{"at":Vector3(168,0,98),"hue":Color("6fae2e"),"grass":Color("8c9f38"),"spread":50.0},
	{"at":Vector3(18,0,198),"hue":Color("e2672a"),"grass":Color("b99a3a"),"spread":50.0},
]
const EASE := 0.15 # share of a slope spent curving, at each end
const CHUTE_FLOOR := 3.0
const CHUTE_CURL := 0.15
const RIDGE_PITCH := 1.35 # 53 degrees. Walking stops at 52.
const RIDGE_ROUND := 1.6
const DIP := 14.0 # level ground where a link between stands crosses the park
const DIP_LIFT := 0.06 # clear of the ground it lies on
const ROLLER := 22.0 # length of one side of a hill on the ring road
const ROLLER_HEIGHT := 5.0
const FADE := 18.0 # metres over which a run takes and loses its cross-section
const TOPS := [24.0,20.0,15.0,15.0]
const CELL := 5.0
const SPAN := 104
const SEAM := 0.01 # closes hairline cracks where pieces meet

enum {FLAT, RAMP, KICKER, CHUTE, RIDGE}

class Piece:
	var kind:int
	var frame:Transform3D # centre at ground level, local +z runs downhill
	var inverse:Transform3D
	var half:Vector2
	var high:float # at the top of the run
	var low:float
	var hue:Color
	var bend := 0.0 # signed radius of the centre line, toward local +x
	var start := 0.0 # length of the run above this piece
	var whole := 0.0
	var dip := 0.0 # how far down a link its ground crossing lies, 0 for none

	# Across and along the centre line, for a point in the park.
	func locate(pos:Vector3) -> Vector2:
		var p := inverse*pos
		if bend==0: return Vector2(p.x,p.z)
		var side := signf(bend)
		var arm := Vector2(bend-p.x,p.z)*Vector2(side,1)
		return Vector2(bend-side*arm.length(),arm.angle()*absf(bend))

	func covers(at:Vector2, margin:float) -> bool:
		return absf(at.x)<=half.x+margin and absf(at.y)<=half.y+margin

	# The reverse of locate, at height y, in the piece's own frame.
	func spot(x:float, z:float, y:float) -> Vector3:
		if bend==0: return Vector3(x,y,z)
		return Vector3(bend-(bend-x)*cos(z/bend),y,(bend-x)*sin(z/bend))

	func surface(x:float, z:float) -> Vector3:
		return frame*spot(x,z,top(x,z))

	func top(x:float, z:float) -> float:
		if kind==FLAT: return high
		var gone := clampf(start+z+half.y,0,whole)
		if kind==KICKER: return high*pow(1-gone/whole,1.5)
		var y := lerpf(high,low,glide(gone/whole))
		if kind==RAMP: return y
		var shape := smoothstep(0,FADE,gone)*smoothstep(0,FADE,whole-gone)
		if dip>0:
			var down := dip-DIP/2
			var up := dip+DIP/2
			if gone<down: y = lerpf(high,DIP_LIFT,glide(gone/down))
			elif gone>up: y = lerpf(DIP_LIFT,low,glide((gone-up)/(whole-up)))
			else: y = DIP_LIFT
			shape *= smoothstep(DIP/2,DIP/2+FADE,absf(gone-dip))
		if kind==CHUTE:
			var up := maxf(0,absf(x)-CHUTE_FLOOR)
			return y+CHUTE_CURL*up*up*shape
		return y-RIDGE_PITCH*(sqrt(x*x+RIDGE_ROUND*RIDGE_ROUND)-RIDGE_ROUND)*shape

	func normal(x:float, z:float) -> Vector3:
		var e := 0.05
		return (surface(x,z+e)-surface(x,z-e)).cross(surface(x+e,z)-surface(x-e,z)).normalized()

	# Where to cut the surface so flat faces stay within 5 cm of the true shape.
	func ribs() -> PackedFloat32Array:
		var out := PackedFloat32Array([0])
		var cuts := [half.x-1,half.x]
		if kind==CHUTE: cuts += [CHUTE_FLOOR,CHUTE_FLOOR+0.9,CHUTE_FLOOR+1.8,CHUTE_FLOOR+2.7,CHUTE_FLOOR+3.6]
		elif kind==RIDGE: cuts += [0.4,0.8,1.25,1.8,2.6,3.6,5.2]
		for x in cuts:
			if x>0: out.append_array([x,-x])
		out.sort()
		return out

	func stations() -> PackedFloat32Array:
		var out := PackedFloat32Array([-half.y])
		var step := clampf(sqrt(0.12*whole*whole*EASE/maxf(high-low,0.1)),0.5,3)
		while out[-1]<half.y-0.01:
			var gone := start+out[-1]+half.y
			# A run changes shape quickly near its ends.
			if kind==CHUTE or kind==RIDGE: step = 1.15 if gone<FADE-0.5 or gone>whole-FADE-1.5 or (dip>0 and absf(gone-dip)<DIP/2+FADE+1) else (4.0 if kind==CHUTE and bend==0 else 2.0)
			var next := out[-1]+step
			out.append(half.y if next>half.y-step*0.4 else next)
		return out

	# Falls from 0 to 1 at one steady pitch, with a rounded brow and foot.
	static func glide(t:float) -> float:
		if t<EASE: return t*t/(2*EASE*(1-EASE))
		if t>1-EASE: return 1-(1-t)*(1-t)/(2*EASE*(1-EASE))
		return (t-EASE/2)/(1-EASE)

var pieces:Array[Piece] = []
# Centre lines a wizard can slide without leaving the course.
var rides:Array[PackedVector3Array] = []
# Crest lines of the surf ridges.
var crests:Array[PackedVector3Array] = []
var ridges := [] # the pieces of each
var _cells:Array[PackedInt32Array] = []

static func stand(index:int) -> Transform3D:
	var at:Vector3 = STANDS[index].at
	return Transform3D(Basis(Vector3.UP,atan2(-at.x,-at.z)),at)

static func prize(index:int) -> Vector3:
	return [stand(BIG_TOP).origin,stand(BIG_WHEEL)*Vector3(-18,0,-14),stand(COASTER)*Vector3(0,0,-11)][index]

func _init():
	_cells.resize(SPAN*SPAN)
	_big_top()
	_big_wheel()
	_coaster()
	_helter()
	_circuit()
	_rollers()
	for i in [BLOCK_EAST,BLOCK_SOUTH]:
		# A hill to ride over, in line with the ring road.
		_flat(i,0,0,9,9,6)
		for turn in [1,3]: _ramp(i,Vector2(sin(turn*PI/2)*9,0),turn,9,6,0,22)
	for frame in kicker_frames():
		var piece_frame:Transform3D = frame*Transform3D(Basis.IDENTITY,Vector3(0,0,-KICK_LENGTH/2))
		_add(KICKER,piece_frame,Vector2(KICK_HALF,KICK_LENGTH/2),KICK_HEIGHT,0,Color("1c8fb8"))

# Origin at the foot of each jump ramp, facing the lip along -z.
static func kicker_frames() -> Array[Transform3D]:
	var out:Array[Transform3D] = []
	for i in KICKERS:
		var angle := KICKER_START+TAU*i/KICKERS
		out.append(Transform3D(Basis(Vector3.UP,angle-PI/2),Vector3(sin(angle),0,cos(angle))*RING))
		# Back to back, so the road can be ridden both ways.
		out.append(out[-1]*Transform3D(Basis(Vector3.UP,PI),Vector3(0,0,-KICK_LENGTH*2)))
	for spot in MEADOW_KICKERS: out.append(Transform3D(Basis(Vector3.UP,spot[1]+PI),spot[0]))
	return out

# One long ramp to the plaza. The back has a chute to the ring road and the
# skyline, a winding surf ridge.
func _big_top():
	_flat(BIG_TOP,0,0,30,30,TOPS[BIG_TOP])
	_ramp(BIG_TOP,Vector2(0,30),0,12,TOPS[BIG_TOP],0,84)
	_spoke(CHUTE,BIG_TOP,Vector2(-8,-30),2,TAU*0.73,1,28)
	_spoke(RIDGE,BIG_TOP,Vector2(30,-20),1,TAU*0.455,-1,60)

func _big_wheel():
	_flat(BIG_WHEEL,0,0,30,26,TOPS[BIG_WHEEL])
	_ramp(BIG_WHEEL,Vector2(0,26),0,11,TOPS[BIG_WHEEL],0,62)
	_spoke(CHUTE,BIG_WHEEL,Vector2(-30,-15),3,TAU*0.405,1,34)
	_spoke(RIDGE,BIG_WHEEL,Vector2(0,-26),2,TAU*0.215,-1,40)

func _coaster():
	_flat(COASTER,0,0,62,20,TOPS[COASTER])
	for side in [-1,1]: _ramp(COASTER,Vector2(side*40,20),0,11,TOPS[COASTER],0,42)
	_spoke(CHUTE,COASTER,Vector2(-20,-20),2,TAU*0.11,1,40)
	_spoke(CHUTE,COASTER,Vector2(35,-20),2,TAU*0.925,-1,32)

func _helter():
	_flat(HELTER,0,0,30,30,TOPS[HELTER])
	_ramp(HELTER,Vector2(0,30),0,11,TOPS[HELTER],0,42)
	_spoke(CHUTE,HELTER,Vector2(12,-30),2,TAU*0.885,1,26)

# The grand circuit: every stand to the next, down to the ground and up again.
func _circuit():
	_link(BIG_TOP,Vector2(30,10),1,BIG_WHEEL,Vector2(-30,12),3,45)
	_link(BIG_WHEEL,Vector2(30,-12),1,COASTER,Vector2(-62,0),3,42)
	_link(COASTER,Vector2(62,0),1,HELTER,Vector2(-30,-14),3,30)
	_link(HELTER,Vector2(30,-14),1,BIG_TOP,Vector2(-30,-10),3,40)

# Low hills between the jumps on the ring road, for either direction.
func _rollers():
	for i in KICKERS:
		var angle := KICKER_START+TAU*(i+0.56)/KICKERS
		for turn in [0,PI]:
			var frame := Transform3D(Basis(Vector3.UP,angle+PI/2+turn),Vector3(sin(angle),0,cos(angle))*RING)
			_add(RAMP,frame*Transform3D(Basis.IDENTITY,Vector3(0,0,ROLLER/2)),Vector2(7,ROLLER/2),ROLLER_HEIGHT,0,Color("d8432f") if i%2 else Color("f0a41c"))

func _flat(owner_stand:int, x:float, z:float, half_x:float, half_z:float, y:float):
	_add(FLAT,stand(owner_stand)*Transform3D(Basis.IDENTITY,Vector3(x,0,z)),Vector2(half_x,half_z),y,y,STANDS[owner_stand].hue)

# edge: middle of the top edge. turn: quarter turns from +z toward +x.
func _ramp(owner_stand:int, edge:Vector2, turn:int, half:float, high:float, low:float, run:float):
	var basis := Basis(Vector3.UP,turn*PI/2)
	var top := Vector3(edge.x,0,edge.y)
	var frame := stand(owner_stand)
	_add(RAMP,frame*Transform3D(basis,top+basis.z*run/2),Vector2(half,run/2),high,low,STANDS[owner_stand].hue)
	_ride(owner_stand,[top-basis.z*6+Vector3.UP*high,top+Vector3.UP*high,top+basis.z*run+Vector3.UP*low])

func _ride(owner_stand:int, points:Array):
	var out := PackedVector3Array()
	for p in points: out.append(stand(owner_stand)*p)
	rides.append(out)

# Pose on a stand's edge, facing out. turn: quarter turns from +z toward +x.
static func edge(owner_stand:int, at:Vector2, turn:int) -> Vector3:
	var frame := stand(owner_stand)
	return Route.pose(frame*Vector3(at.x,0,at.y),frame.basis*Basis(Vector3.UP,turn*PI/2).z)

# From a stand to the ring road, joining it at an angle round the park.
# way: 1 to join anticlockwise, -1 clockwise.
func _spoke(kind:int, owner_stand:int, at:Vector2, turn:int, angle:float, way:int, radius:float):
	var foot := Vector3(sin(angle),cos(angle),0)*(RING-RING_HALF-10)
	foot.z = angle+way*(PI/2-0.3)
	var from := edge(owner_stand,at,turn)
	_run(kind,from,_smooth(from,foot,radius),9.0 if kind==RIDGE else 8.5,TOPS[owner_stand],0,STANDS[owner_stand].hue)

func _link(a:int, at_a:Vector2, turn_a:int, b:int, at_b:Vector2, turn_b:int, radius:float):
	var from := edge(a,at_a,turn_a)
	var to := edge(b,at_b,turn_b)
	to.z += PI
	_run(CHUTE,from,_smooth(from,to,radius),8.5,TOPS[a],TOPS[b],STANDS[a].hue)

# Turn, straight, turn, with room at each end to take shape.
static func _smooth(from:Vector3, to:Vector3, radius:float) -> Array:
	const LEAD := 10.0
	var out := [[LEAD,0.0]]
	out.append_array(Route.options(Route.step(from,LEAD,0),Route.step(to,-LEAD,0),radius,radius)[0].legs)
	out.append([LEAD,0.0])
	var turn := 0.0
	for leg in out: turn += leg[0]/absf(leg[1]) if leg[1] else 0.0
	if turn>4: push_warning("A run loops round to reach ",to)
	return out

func _run(kind:int, from:Vector3, legs:Array, half:float, high:float, low:float, hue:Color):
	var whole := 0.0
	for leg in legs: whole += leg[0]
	# The taller end gets more of the length to come down in.
	var dip := whole*(high+8)/(high+low+16) if low>0 else 0.0
	var here := from
	var gone := 0.0
	var top := Route.step(from,-8,0)
	var line := PackedVector3Array([Vector3(top.x,high,top.y)])
	if kind==RIDGE: ridges.append([])
	for leg in legs:
		var length:float = leg[0]
		var middle := Route.step(here,length/2,leg[1])
		var piece := _add(kind,Transform3D(Basis(Vector3.UP,middle.z),Vector3(middle.x,0,middle.y)),Vector2(half,length/2),high,low,hue,leg[1],gone,whole,dip)
		if kind==RIDGE: ridges[-1].append(piece)
		var cuts := ceili(length/6)
		for i in cuts: line.append(piece.surface(0,length*(float(i)/cuts-0.5)))
		here = Route.step(here,length,leg[1])
		gone += length
	line.append(Vector3(here.x,low,here.y))
	if low>0:
		var end := Route.step(here,8,0)
		line.append(Vector3(end.x,low,end.y))
	(rides if kind==CHUTE else crests).append(line)

# Every line meant to be ridden, for tests/flow.gd.
func courses() -> Array:
	var out := []
	for ride in rides:
		# A link between stands can be joined and left where it touches down.
		var cut := -1
		for k in range(4,ride.size()-4):
			if ride[k].y<0.1 and cut<0: cut = k+1
		if cut<0: out.append({"name":_place(ride[0])+" to "+_place(ride[-1]),"points":ride,"both":true})
		else:
			out.append({"name":_place(ride[0])+" to crossing "+_place(ride[cut]),"points":ride.slice(0,cut+1),"both":true})
			out.append({"name":_place(ride[-1])+" to crossing "+_place(ride[cut])+" (far)","points":ride.slice(cut),"both":true})
	for i in ridges.size():
		for side in [-1,1]:
			var points := PackedVector3Array()
			for piece in ridges[i]:
				var cuts := ceili(piece.half.y/2)
				for k in cuts:
					var z:float = piece.half.y*(2.0*k/cuts-1)
					var gone:float = piece.start+z+piece.half.y
					if piece.whole-gone<FADE: break
					points.append(piece.surface(side*4*smoothstep(0,FADE,gone),z))
			out.append({"name":"ridge %d %s face" % [i,"left" if side>0 else "right"],"points":points})
	# The ring road, cut at each hilltop and before each jump.
	for n in KICKERS*2:
		var i := floori(n/2.0)
		var cuts := [0.56,0.93] if n%2==0 else [0.93,1.56]
		var ring := PackedVector3Array()
		for k in 41:
			var angle:float = KICKER_START+TAU*(i+cuts[0]+(cuts[1]-cuts[0])*k/40.0)/KICKERS
			var at := Vector3(sin(angle),0,cos(angle))*RING
			ring.append(at+Vector3.UP*height(at))
		out.append({"name":"ring %d" % n,"points":ring,"both":true})
	var number := 0
	for frame in kicker_frames().slice(KICKERS*2):
		out.append({"name":"jump ramp %d" % number,"points":PackedVector3Array([frame*Vector3(0,0,8),frame.origin,frame*Vector3(0,KICK_HEIGHT,-KICK_LENGTH-1)]),"flies":true})
		number += 1
	return out

func _place(at:Vector3) -> String:
	const NAMES := ["Big Top","Big Wheel","Coaster","Helter Skelter","East Block","South Block"]
	if at.y>4:
		for i in STANDS.size():
			if at.distance_to(STANDS[i].at+Vector3.UP*at.y)<75: return NAMES[i]
	return "%d,%d" % [roundi(at.x),roundi(at.z)]

func _add(kind:int, frame:Transform3D, half:Vector2, high:float, low:float, hue:Color, bend:=0.0, start:=0.0, whole:=0.0, dip:=0.0) -> Piece:
	var piece := Piece.new()
	piece.kind = kind
	piece.frame = frame
	piece.inverse = frame.affine_inverse()
	piece.half = half
	piece.high = high
	piece.low = low
	piece.hue = hue
	piece.bend = bend
	piece.start = start
	piece.dip = dip
	piece.whole = whole if whole>0 else half.y*2
	# Bucket every cell the footprint could touch.
	var reach := half.x+half.y+CELL
	var lo := _cell(frame.origin-Vector3(reach,0,reach))
	var hi := _cell(frame.origin+Vector3(reach,0,reach))
	for z in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			var middle := piece.locate(Vector3((x+0.5-SPAN/2.0)*CELL,0,(z+0.5-SPAN/2.0)*CELL))
			if not piece.covers(middle,CELL): continue
			_cells[z*SPAN+x].append(pieces.size())
	pieces.append(piece)
	return piece

func _cell(p:Vector3) -> Vector2i:
	return Vector2i(clampi(floori(p.x/CELL+SPAN/2.0),0,SPAN-1),clampi(floori(p.z/CELL+SPAN/2.0),0,SPAN-1))

func height(pos:Vector3) -> float:
	var at := _cell(pos)
	var best := 0.0
	for i in _cells[at.y*SPAN+at.x]:
		var piece := pieces[i]
		var p := piece.locate(pos)
		if piece.covers(p,SEAM): best = maxf(best,piece.top(p.x,p.y))
	return best

# Distance from the nearest piece's footprint, for placing scenery.
func clearance(pos:Vector3) -> float:
	var best := INF
	for piece in pieces:
		var p := piece.locate(pos)
		best = minf(best,Vector2(maxf(0,absf(p.x)-piece.half.x),maxf(0,absf(p.y)-piece.half.y)).length())
	return best

# Height for draping an effect outward from its centre. Follow ramps, but
# stay level past a wall instead of stretching up or down it.
static func drape(centre:Vector3, at:Vector3, surface:float) -> float:
	var run := Vector2(at.x-centre.x,at.z-centre.z).length()
	return surface if absf(surface-centre.y)<=run*0.9+0.3 else centre.y

# Lean of the surface around a point, for flat effects drawn on ramps.
static func tilt(centre:Vector3, surface:Callable) -> Basis:
	var x := Vector3.RIGHT
	var z := Vector3.BACK
	x.y = (drape(centre,centre+x,surface.call(centre+x))-drape(centre,centre-x,surface.call(centre-x)))*0.5
	z.y = (drape(centre,centre+z,surface.call(centre+z))-drape(centre,centre-z,surface.call(centre-z)))*0.5
	return Basis(x,Vector3.UP,z)

func colliders() -> Array:
	var out := []
	var ground := BoxShape3D.new()
	ground.size = Vector3(560,4,560)
	out.append([ground,Transform3D(Basis.IDENTITY,Vector3.DOWN*2)])
	for piece in pieces:
		if piece.kind!=FLAT:
			out.append([_skin(piece),piece.frame])
			continue
		var box := BoxShape3D.new()
		box.size = Vector3(piece.half.x*2,piece.high+2,piece.half.y*2)
		out.append([box,piece.frame*Transform3D(Basis.IDENTITY,Vector3.UP*(piece.high/2-1))])
	return out

# The curved top and its side walls. Legs of a run meet without a wall between.
func _skin(piece:Piece) -> ConcavePolygonShape3D:
	var faces := PackedVector3Array()
	var ribs := piece.ribs()
	var stations := piece.stations()
	for k in stations.size()-1:
		var z0 := stations[k]
		var z1 := stations[k+1]
		for i in ribs.size()-1:
			var x0 := ribs[i]
			var x1 := ribs[i+1]
			_square(faces,piece.spot(x0,z1,piece.top(x0,z1)),piece.spot(x1,z1,piece.top(x1,z1)),piece.spot(x1,z0,piece.top(x1,z0)),piece.spot(x0,z0,piece.top(x0,z0)))
		for side in [-1,1]:
			var x:float = side*piece.half.x
			var a := z0 if side<0 else z1
			var b := z1 if side<0 else z0
			_square(faces,piece.spot(x,a,-14),piece.spot(x,b,-14),piece.spot(x,b,piece.top(x,b)),piece.spot(x,a,piece.top(x,a)))
	if piece.kind==RAMP or piece.kind==KICKER:
		var x := piece.half.x
		var z := -piece.half.y
		_square(faces,Vector3(x,-2,z),Vector3(-x,-2,z),Vector3(-x,piece.high,z),Vector3(x,piece.high,z))
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	return shape

# Corners run anticlockwise seen from outside. Godot's front faces are clockwise.
static func _square(faces:PackedVector3Array, a:Vector3, b:Vector3, c:Vector3, d:Vector3):
	faces.append_array([a,c,b,a,d,c])
