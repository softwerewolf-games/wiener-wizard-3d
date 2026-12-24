extends RefCounted

# The park is flat ground plus two kinds of piece: level slabs and straight
# ramps, all with vertical sides. Everything samples the highest piece.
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
	{"at":Vector3(-105,0,-105),"hue":Color("96594f"),"grass":Color("8f7358"),"spread":120.0},
	{"at":Vector3(120,0,-35),"hue":Color("4f7377"),"grass":Color("617a6c"),"spread":110.0},
	{"at":Vector3(12,0,112),"hue":Color("a8894a"),"grass":Color("8f8552"),"spread":105.0},
	{"at":Vector3(-135,0,70),"hue":Color("745c7a"),"grass":Color("756a74"),"spread":85.0},
	{"at":Vector3(168,0,98),"hue":Color("6f8062"),"grass":Color("6d7650"),"spread":50.0},
	{"at":Vector3(-30,0,195),"hue":Color("8a6a5c"),"grass":Color("7d7753"),"spread":50.0},
]
# Stepping stones from the Big Top's wing to the Big Wheel's landing.
const STONES := [[Vector3(-8,14,-182),0.35],[Vector3(24,12,-170),0.4],[Vector3(54,12,-155),0.5],[Vector3(80,12,-138),0.6]]
const CELL := 5.0
const SPAN := 104
const SEAM := 0.01 # closes hairline cracks where pieces meet

enum {FLAT, RAMP, KICKER}

class Piece:
	var kind:int
	var frame:Transform3D # centre at ground level, local +z runs downhill
	var inverse:Transform3D
	var half:Vector2
	var high:float # at local -z
	var low:float
	var hue:Color

	func top(z:float) -> float:
		return lerpf(high,low,(z+half.y)/(2*half.y))

var pieces:Array[Piece] = []
# Centre lines a wizard can slide without leaving the course.
var rides:Array[PackedVector3Array] = []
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
	for stone in STONES:
		var at:Vector3 = stone[0]
		_add(FLAT,Transform3D(Basis(Vector3.UP,stone[1]),Vector3(at.x,0,at.z)),Vector2(10,10),at.y,at.y,Color("8d7f70"))
	for frame in kicker_frames():
		var piece_frame:Transform3D = frame*Transform3D(Basis.IDENTITY,Vector3(0,0,-KICK_LENGTH/2))
		_add(KICKER,piece_frame,Vector2(KICK_HALF,KICK_LENGTH/2),KICK_HEIGHT,0,Color("61747a"))

# Origin at the foot of each jump ramp, facing the lip along -z.
static func kicker_frames() -> Array[Transform3D]:
	var out:Array[Transform3D] = []
	for i in KICKERS:
		var angle := KICKER_START+TAU*i/KICKERS
		out.append(Transform3D(Basis(Vector3.UP,angle-PI/2),Vector3(sin(angle),0,cos(angle))*RING))
	for spot in MEADOW_KICKERS: out.append(Transform3D(Basis(Vector3.UP,spot[1]+PI),spot[0]))
	return out

# One long ramp to the plaza, a steep drop behind, and a wing on each side
# with a ramp down to it and another to the ground.
func _big_top():
	_flat(BIG_TOP,0,0,30,30,32)
	_ramp(BIG_TOP,Vector2(0,30),0,12,32,0,84)
	_ramp(BIG_TOP,Vector2(0,-30),2,10,32,0,40)
	for side in [-1,1]:
		_flat(BIG_TOP,side*70,-10,40,20,16)
		_ramp(BIG_TOP,Vector2(side*30,-10),1 if side>0 else 3,10,32,16,42)
		_ramp(BIG_TOP,Vector2(side*92,10),0,14,16,0,42)
		_ride(BIG_TOP,[Vector3(side*12,32,-10),Vector3(side*30,32,-10),Vector3(side*72,16,-10),Vector3(side*90,16,0),Vector3(side*92,16,10),Vector3(side*92,0,52)])

func _big_wheel():
	_flat(BIG_WHEEL,0,0,30,26,24)
	_ramp(BIG_WHEEL,Vector2(0,26),0,11,24,0,62)
	for side in [-1,1]:
		_flat(BIG_WHEEL,side*65,-10,35,18,12)
		_ramp(BIG_WHEEL,Vector2(side*30,-15),1 if side>0 else 3,9,24,12,32)
		_ramp(BIG_WHEEL,Vector2(side*84,8),0,13,12,0,32)
		_ride(BIG_WHEEL,[Vector3(side*12,24,-15),Vector3(side*30,24,-15),Vector3(side*62,12,-15),Vector3(side*82,12,-5),Vector3(side*84,12,8),Vector3(side*84,0,40)])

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

func _add(kind:int, frame:Transform3D, half:Vector2, high:float, low:float, hue:Color):
	var piece := Piece.new()
	piece.kind = kind
	piece.frame = frame
	piece.inverse = frame.affine_inverse()
	piece.half = half
	piece.high = high
	piece.low = low
	piece.hue = hue
	# Bucket every cell the footprint could touch.
	var reach := half.length()+CELL
	var lo := _cell(frame.origin-Vector3(reach,0,reach))
	var hi := _cell(frame.origin+Vector3(reach,0,reach))
	for z in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			var middle := piece.inverse*Vector3((x+0.5-SPAN/2.0)*CELL,0,(z+0.5-SPAN/2.0)*CELL)
			if absf(middle.x)>half.x+CELL or absf(middle.z)>half.y+CELL: continue
			_cells[z*SPAN+x].append(pieces.size())
	pieces.append(piece)

func _cell(p:Vector3) -> Vector2i:
	return Vector2i(clampi(floori(p.x/CELL+SPAN/2.0),0,SPAN-1),clampi(floori(p.z/CELL+SPAN/2.0),0,SPAN-1))

func height(pos:Vector3) -> float:
	var at := _cell(pos)
	var best := 0.0
	for i in _cells[at.y*SPAN+at.x]:
		var piece := pieces[i]
		var p := piece.inverse*pos
		if absf(p.x)<=piece.half.x+SEAM and absf(p.z)<=piece.half.y+SEAM: best = maxf(best,piece.top(p.z))
	return best

# Distance from the nearest piece's footprint, for placing scenery.
func clearance(pos:Vector3) -> float:
	var best := INF
	for piece in pieces:
		var p := piece.inverse*pos
		best = minf(best,Vector2(maxf(0,absf(p.x)-piece.half.x),maxf(0,absf(p.z)-piece.half.y)).length())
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
		var shape := ConvexPolygonShape3D.new()
		var points := PackedVector3Array()
		for x in [-piece.half.x,piece.half.x]:
			for z in [-piece.half.y,piece.half.y]:
				points.append(Vector3(x,piece.top(z),z))
				points.append(Vector3(x,-2,z))
		shape.points = points
		out.append([shape,piece.frame])
	return out
