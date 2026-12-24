extends RefCounted

# The park is flat ground plus solid pieces with vertical sides: level slabs,
# ramps that ease in and out, and long runs swept along straights and arcs.
# A chute curls up at both sides and carries a slide through its turns. A surf
# ridge falls away on both sides, too steep to walk. Everything samples the
# highest piece.
# The fence's inner face is the reference for movement, combat and scenery.
const RADIUS := 250.0
const RIM := RADIUS-0.5
const SPAWN_LIMIT := RADIUS-2.0
const MOB_LIMIT := RADIUS-1.0
const SHOT_LIMIT := RADIUS+4.0
const PLAZA := 32.0
const RING := 230.0
const RING_HALF := 9.0
const KICK_LENGTH := 18.0
const KICK_HEIGHT := 6.0
const KICK_HALF := 6.0
# Jump ramps along the ring road. All face anticlockwise so they chain.
const KICKERS := 7
const KICKER_START := 0.55
# Loose jump ramps, as position and heading.
const MEADOW_KICKERS := [[Vector3(4,0,-58),PI],[Vector3(34,0,180),PI*0.5]]

# Stands face the plaza: local +z points at it, x runs along the front.
enum {BIG_TOP, BIG_WHEEL, COASTER, HELTER, BLOCK_EAST, BLOCK_SOUTH}
const STANDS := [
	{"at":Vector3(-105,0,-105),"hue":Color("d8432f"),"grass":Color("cf8a3e"),"spread":120.0},
	{"at":Vector3(120,0,-35),"hue":Color("139aa6"),"grass":Color("4f9f78"),"spread":110.0},
	{"at":Vector3(12,0,112),"hue":Color("f0a41c"),"grass":Color("c9a336"),"spread":105.0},
	{"at":Vector3(-135,0,70),"hue":Color("8b43b0"),"grass":Color("9a6699"),"spread":85.0},
	{"at":Vector3(168,0,98),"hue":Color("6fae2e"),"grass":Color("8c9f38"),"spread":50.0},
	{"at":Vector3(-30,0,195),"hue":Color("e2672a"),"grass":Color("b99a3a"),"spread":50.0},
]
const EASE := 0.15 # share of a slope spent curving, at each end
const CHUTE_FLOOR := 3.0
const CHUTE_CURL := 0.15
const RIDGE_PITCH := 1.35 # 53 degrees. Walking stops at 52.
const RIDGE_ROUND := 1.6
const FADE := 18.0 # metres over which a run takes and loses its cross-section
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
			if kind==CHUTE or kind==RIDGE: step = 1.0 if gone<FADE-0.5 or gone>whole-FADE-1.5 else 1.8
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
	for i in [BLOCK_EAST,BLOCK_SOUTH]:
		_flat(i,0,0,13,13,6)
		for turn in 4: _ramp(i,Vector2(sin(turn*PI/2),cos(turn*PI/2))*13,turn,8,6,0,16)
	for frame in kicker_frames():
		var piece_frame:Transform3D = frame*Transform3D(Basis.IDENTITY,Vector3(0,0,-KICK_LENGTH/2))
		_add(KICKER,piece_frame,Vector2(KICK_HALF,KICK_LENGTH/2),KICK_HEIGHT,0,Color("1c8fb8"))

# Origin at the foot of each jump ramp, facing the lip along -z.
static func kicker_frames() -> Array[Transform3D]:
	var out:Array[Transform3D] = []
	for i in KICKERS:
		var angle := KICKER_START+TAU*i/KICKERS
		out.append(Transform3D(Basis(Vector3.UP,angle-PI/2),Vector3(sin(angle),0,cos(angle))*RING))
	for spot in MEADOW_KICKERS: out.append(Transform3D(Basis(Vector3.UP,spot[1]+PI),spot[0]))
	return out

# One long ramp to the plaza, a steep drop behind, a chute off each side, and
# the skyline: a winding surf ridge to the back of the Big Wheel.
func _big_top():
	_flat(BIG_TOP,0,0,30,30,32)
	_ramp(BIG_TOP,Vector2(0,30),0,12,32,0,84)
	_ramp(BIG_TOP,Vector2(0,-30),2,10,32,0,42)
	for side in [-1,1]:
		_run(CHUTE,BIG_TOP,Vector2(side*30,4),side,8.5,32,[[16,0],[PI/2*36,-side*36],[26,0]])
	_run(RIDGE,BIG_TOP,Vector2(30,-20),1,9,32,[[14,0],[70,-105],[45,90],[85,-85]])

# Two surf ridges curl round to the plaza side.
func _big_wheel():
	_flat(BIG_WHEEL,0,0,30,26,24)
	_ramp(BIG_WHEEL,Vector2(0,26),0,11,24,0,62)
	for side in [-1,1]:
		_run(RIDGE,BIG_WHEEL,Vector2(side*30,-10),side,9,24,[[14,0],[PI/2*46,-side*46],[24,0]])

func _coaster():
	_flat(COASTER,0,0,62,20,16)
	for side in [-1,1]:
		_ramp(COASTER,Vector2(side*40,20),0,11,16,0,42)
		_ramp(COASTER,Vector2(side*62,0),1 if side>0 else 3,13,16,0,42)

func _helter():
	_flat(HELTER,0,0,22,22,16)
	_flat(HELTER,0,11,36,39,8)
	_ramp(HELTER,Vector2(0,22),0,9,16,8,21)
	_ramp(HELTER,Vector2(0,50),0,11,8,0,21)
	for side in [-1,1]: _ramp(HELTER,Vector2(side*36,0),1 if side>0 else 3,9,8,0,21)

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

# A run to the ground from an edge. side: +1 or -1 to leave along x. Each leg
# is a length and a signed radius, with 0 for a straight.
func _run(kind:int, owner_stand:int, edge:Vector2, side:int, half:float, high:float, legs:Array):
	var cursor := stand(owner_stand)*Transform3D(Basis(Vector3.UP,side*PI/2),Vector3(edge.x,0,edge.y))
	var whole := 0.0
	for leg in legs: whole += leg[0]
	var gone := 0.0
	var line := PackedVector3Array([cursor*Vector3(0,high,-8)])
	for leg in legs:
		var length:float = leg[0]
		var piece := _add(kind,cursor*_leg(length/2,leg[1]),Vector2(half,length/2),high,0,STANDS[owner_stand].hue,leg[1],gone,whole)
		var cuts := ceili(length/6)
		for i in cuts: line.append(piece.surface(0,length*(float(i)/cuts-0.5)))
		cursor *= _leg(length,leg[1])
		gone += length
	line.append(cursor.origin)
	(rides if kind==CHUTE else crests).append(line)

static func _leg(length:float, bend:float) -> Transform3D:
	if bend==0: return Transform3D(Basis.IDENTITY,Vector3(0,0,length))
	var turn := length/bend
	return Transform3D(Basis(Vector3.UP,turn),Vector3(bend-bend*cos(turn),0,bend*sin(turn)))

func _add(kind:int, frame:Transform3D, half:Vector2, high:float, low:float, hue:Color, bend:=0.0, start:=0.0, whole:=0.0) -> Piece:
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
