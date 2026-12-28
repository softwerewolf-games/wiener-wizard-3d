extends RefCounted

# Draws up a new park from a seed. Every run is laid under the rules that made
# the classic park flow, so a layout rides well by construction:
#   - stands stand round the plaza in any order, each linked to the next
#   - runs leave a stand square to its edge and arrive lined up with what follows
#   - bends stay wide, total turning low, and slopes gentle enough to climb at speed
#   - nothing crosses a run, a jump's flight or the open ground at a run's foot
#   - feet join the ring road at a shallow angle, spread round it both ways
# Then hand_offs() plans the turn from the end of every run into the next, the
# way tests/flow.gd does, and layouts with dead ends are thrown away.
# Grounds sends the result to other players, so only the host ever plans.
const Route = preload("res://arena/route.gd")

const STEP := 4.0
const TRIES := 60 # stand arrangements drawn before giving up on a seed
const TURN := 2.7 # radians, summed over a run
const LINK_PITCH := 0.42
const SPOKE_PITCH := 0.25
const SPOKE_SPAN := Vector2(92,185) # the far end stretches with the park
const RIDGE_SPAN := 7.0 # metres along for each metre down, or a surfer runs out of speed
const SPOKES := Vector2i(7,9) # in a classic-sized park, more in a wider one
const RUNOUT := 27.0
const APART := 128.0 # between the middles of neighbouring stands
const OUTWARD := 0.5 # how far stands follow the fence out. All the way leaves the middle bare.
const LINK_SPAN := 230.0
const LONELY := 70.0 # metres from the nearest run that count as empty ground
const HILLS := 2.5 # for the ground of a classic park, like the jumps
const JUMPS := 2.5
# Per stand: nearest and farthest from the plaza, half the width and depth, how
# far the links may sit from the middle of each side, and room for the back runs.
const REACH := [Vector2(130,142),Vector2(110,146),Vector2(100,132),Vector2(108,146)]
const HALF := [Vector2(30,30),Vector2(30,26),Vector2(62,20),Vector2(30,30)]
# Places along a side edge that miss the wheel's legs.
const SIDES := [[-18.0,-10.0,0.0,10.0,16.0],[-14.0,-12.0,12.0,14.0],[-9.0,0.0,8.0],[-18.0,-10.0,0.0,10.0,16.0]]
const WELCOME := 2 # ways in and ways on that a loose hill or jump must have
const BUSY := 3.0
const CHOICES := 8 # good places compared for each hill or jump
const LOOK := 80 # open places tried in search of them
# Speeds a sliding wizard was measured to leave runs with, in m/s, and what a
# climb takes off the square of its speed for each metre.
const QUICK := 40.0
const CRUISE := 24.0
const CLIMB_BACK := 25.0 # need of anything taller than a hill
const WALK := 13.0
const CLIMB := 47.0
const FLOW_REACH := 130.0
const FLOW_TURN := 3.8

var g # the Grounds being planned
var rng:RandomNumberGenerator
var kept := [] # ground to leave open: [from:Vector2, to:Vector2, half width]
var feet:Array[float] = [] # bearings where runs join the ring road
var ways := {} # 1 or -1 -> runs joining the ring road that way round
var busy := {} # cell -> planned turns through it
var wide := 1.0 # this park across, against the classic one
var reach := 1.0 # the same for how far out the stands are
var ring := [] # the lines round the ring road

func _init(grounds, random:RandomNumberGenerator):
	g = grounds
	wide = g.radius/g.CLASSIC
	reach = 1+(wide-1)*OUTWARD
	rng = random

func draw() -> bool:
	for attempt in TRIES:
		kept.clear()
		feet.clear()
		ways = {1:0,-1:0}
		g.reset()
		if not _stands(): continue
		g.kicker_start = rng.randf()*TAU/g.kickers
		g.lay_stands()
		g.lay_ring()
		_keep_stands()
		_keep_jumps(0)
		ring = _lines().filter(func(line): return line.ring)
		if _links() and _spokes() and _extras(): return true
	return false

func _pick(list:Array): return list[rng.randi()%list.size()]

func _shuffled(list:Array) -> Array:
	var out := list.duplicate()
	for i in range(out.size()-1,0,-1):
		var j := rng.randi_range(0,i)
		var swap = out[i]
		out[i] = out[j]
		out[j] = swap
	return out

static func _flat(v:Vector3) -> Vector2: return Vector2(v.x,v.z)

# The four landmarks round the plaza, unevenly spaced.
func _stands() -> bool:
	var order := _shuffled([0,1,2,3])
	var shares := []
	var sum := 0.0
	for i in 4:
		shares.append(rng.randf_range(0.7,1.3))
		sum += shares[i]
	var bearing := rng.randf()*TAU
	g.stand_frames.resize(4)
	g.circuit.clear()
	for i in 4:
		var stand:int = order[i]
		var away := rng.randf_range(REACH[stand].x,REACH[stand].y)*reach
		g.stand_frames[stand] = _facing(bearing,away)
		g.circuit.append(stand)
		# Local +x points this way round, so links always leave from that side.
		bearing -= TAU*shares[i]/sum
	for i in 4:
		var a:Transform3D = g.stand_frames[order[i]]
		var b:Transform3D = g.stand_frames[order[(i+1)%4]]
		if a.origin.distance_to(b.origin)<APART*reach: return false
		# Corners keep well apart, or no run fits between.
		var ha:Vector2 = HALF[order[i]]
		var hb:Vector2 = HALF[order[(i+1)%4]]
		for za in [-1,1]:
			for zb in [-1,1]:
				if (a*Vector3(ha.x,0,za*ha.y)).distance_to(b*Vector3(-hb.x,0,zb*hb.y))<46: return false
	# The roller coaster runs past its neighbours, not through them.
	g.track_flipped = rng.randf()<0.5
	for turn in 2:
		if _track_clear(): return true
		g.track_flipped = not g.track_flipped
	return false

func _track_clear() -> bool:
	for at in g.track_points():
		if _flat(at).length()>g.radius-14: return false
		for near in [[g.BIG_TOP,38.0],[g.BIG_WHEEL,40.0],[g.HELTER,16.0]]:
			if _flat(at).distance_to(_flat(g.stand_frames[near[0]].origin))<near[1]: return false
	return true

static func _facing(bearing:float, away:float) -> Transform3D:
	var at := Vector3(sin(bearing),0,cos(bearing))*away
	return Transform3D(Basis(Vector3.UP,atan2(-at.x,-at.z)),at)

func _keep(from:Vector3, way:Vector3, length:float, half:float):
	kept.append([_flat(from),_flat(from+way*length),half])

func _keep_stands():
	for ride in g.rides:
		_keep(ride[-1],((ride[-1]-ride[-2])*Vector3(1,0,1)).normalized(),RUNOUT,10.0)

func _keep_jumps(first:int):
	for frame in g.jump_frames.slice(first):
		_keep(frame*Vector3(0,0,14),-frame.basis.z,76,g.KICK_HALF)

# Open ground under a strip of this half width?
func _open(at:Vector2, across:Vector2, half:float) -> bool:
	if at.length()>g.radius-8: return false
	for zone in kept:
		if Geometry2D.get_closest_point_to_segment(at,zone[0],zone[1]).distance_to(at)<zone[2]+half: return false
	for side in [0.0,-half,half,-half*0.5,half*0.5]:
		var p:Vector2 = at+across*side
		if g.height(Vector3(p.x,0,p.y))>0.01: return false
	return true

# A run may only touch the stands it joins.
func _route_clear(from:Vector3, legs:Array, half:float, lands:bool) -> bool:
	var path := Route.trace(from,legs,STEP)
	# The far ends and middle fail most often, so look there first.
	var last := path.size()-1 if lands else path.size()-2
	for phase in 3:
		for k in range(1+phase,last+1,3):
			var q:Vector3 = path[k]
			if not _open(Vector2(q.x,q.y),Route.across(q.z),half): return false
			if lands and Vector2(q.x,q.y).length()+half*0.4>g.ring-g.KICK_HALF-5: return false
	if not lands: return true
	var foot:Vector3 = path[-1]
	for along in range(3,int(RUNOUT),4):
		var p := Vector2(foot.x,foot.y)+Route.ahead(foot.z)*along
		for side in [-4,0,4]:
			var at:Vector2 = p+Route.across(foot.z)*side
			if g.height(Vector3(at.x,0,at.y))>0.01: return false
	return true

# Ways between two poses that keep to the rules, straightest first.
func _ways(from:Vector3, to:Vector3, first:float, last:float, turn:float) -> Array:
	const LEAD := 10.0
	var out := []
	for way in Route.options(Route.step(from,LEAD,0),Route.step(to,-LEAD,0),first,last):
		if way.turn>turn: continue
		var legs := [[LEAD,0.0]]
		legs.append_array(way.legs)
		legs.append([LEAD,0.0])
		out.append({"legs":legs,"length":way.length+LEAD*2,"turn":way.turn})
	out.sort_custom(func(a,b): return a.turn<b.turn)
	return out

static func _steepness(high:float, low:float, whole:float) -> float:
	if low<=0: return high/(whole*0.85)
	var dip := whole*(high+8)/(high+low+16)
	return maxf(high/((dip-7)*0.85),low/((whole-dip-7)*0.85))

func _lay(kind:int, stand:int, to:int, from:Vector3, legs:Array):
	g.lay_run([kind,stand,to,from,legs])

# The grand circuit, each stand to the next.
func _links() -> bool:
	for i in 4:
		var a:int = g.circuit[i]
		var b:int = g.circuit[(i+1)%4]
		var best := {}
		var found := 0
		for attempt in 40:
			var from:Vector3 = g.edge(a,Vector2(HALF[a].x,_pick(SIDES[a])),1)
			var to:Vector3 = g.edge(b,Vector2(-HALF[b].x,_pick(SIDES[b])),3)
			to.z += PI
			for way in _ways(from,to,rng.randf_range(30,50),rng.randf_range(30,50),2.3):
				var steep := _steepness(g.TOPS[a],g.TOPS[b],way.length)
				if steep>LINK_PITCH or way.length>LINK_SPAN*wide: continue
				var score:float = way.turn+steep*2+rng.randf()*0.8
				if best and score>=best.score: continue
				if not _route_clear(from,way.legs,10.5,false): continue
				best = {"from":from,"legs":way.legs,"score":score}
				found += 1
				break
			if found>=3: break
		if best.is_empty(): return false
		_lay(g.CHUTE,a,b,best.from,best.legs)
	return true

# Chutes and surf ridges from the stands out to the ring road.
func _spokes() -> bool:
	# Ridges need the longest sweep, and only the tall stands have the drop.
	var ridged := 0
	for stand in _shuffled([g.BIG_TOP,g.BIG_WHEEL]): ridged += int(_spoke(stand,g.RIDGE))
	if ridged==0: return false
	for stand in _shuffled([0,1,2,3]):
		if not _spoke(stand,g.CHUTE): return false
	var most := roundi(SPOKES.y*wide)
	for round in ceili(wide):
		for stand in _shuffled([0,1,2,3]):
			if feet.size()<most: _spoke(stand,g.CHUTE)
	# Both ways round the ring road need feeding.
	return feet.size()>=roundi(SPOKES.x*wide) and mini(ways[1],ways[-1])>=3

func _spoke(stand:int, kind:int) -> bool:
	var half:Vector2 = HALF[stand]
	var ridge:bool = kind==g.RIDGE
	var home:float = atan2(g.stand_frames[stand].origin.x,g.stand_frames[stand].origin.z)
	var best := {}
	var found := 0
	for attempt in 400:
		var from:Vector3
		var side := rng.randi_range(0,4)
		if side<3: from = g.edge(stand,Vector2(rng.randf_range(-1,1)*(half.x-9),-half.y),2)
		else:
			var turn := 1 if side==3 else 3
			from = g.edge(stand,Vector2(half.x if turn==1 else -half.x,_pick(SIDES[stand])),turn)
		var join := home+rng.randf_range(-1.25,1.25)
		var way := 1 if rng.randf()<0.5 else -1
		var foot:Vector3 = Vector3(sin(join),cos(join),0)*(g.ring-g.RING_HALF-10)
		foot.z = join+way*(PI/2-0.3)
		var wide := rng.randf_range(40,62) if ridge else rng.randf_range(27,42)
		for option in _ways(from,foot,wide,wide,TURN):
			if option.length<SPOKE_SPAN.x or option.length>SPOKE_SPAN.y*wide or _steepness(g.TOPS[stand],0,option.length)>SPOKE_PITCH: continue
			if ridge and option.length>g.TOPS[stand]*RIDGE_SPAN: continue
			var gap := 1.0
			for other in feet: gap = minf(gap,absf(angle_difference(join,other)))
			var score:float = option.turn*0.5-gap*2.5+rng.randf()*0.5+0.6*(ways[way]-ways[-way])
			if best and score>=best.score: continue
			if not _route_clear(from,option.legs,11.0,true): continue
			# Best where a rider on the ring road can turn back up it.
			if not ridge and _returns(from,option.legs,g.TOPS[stand]): score -= 1.5
			if best and score>=best.score: continue
			best = {"from":from,"legs":option.legs,"score":score,"join":join,"way":way,"foot":foot}
			found += 1
			break
		if found>=4: break
	if best.is_empty(): return false
	_lay(kind,stand,-1,best.from,best.legs)
	feet.append(best.join)
	ways[best.way] += 1
	var ahead := Route.ahead(best.foot.z)
	_keep(Vector3(best.foot.x,0,best.foot.y),Vector3(ahead.x,0,ahead.y),RUNOUT,4.0)
	return true

func _returns(from:Vector3, legs:Array, high:float) -> bool:
	var up := PackedVector3Array()
	for q in Route.trace(from,legs,6.0): up.append(Vector3(q.x,high,q.y))
	up.reverse()
	up[0].y = 0
	var line := _line(up,false)
	line.gates.resize(1)
	return ring.any(func(other): return _joins(other,line))

# Hills and loose jumps go only where runs already lead up to them and on, so a
# park has as many as it has good places for.
func _extras() -> bool:
	return _hills()+_jumps()>0

func _hills() -> int:
	var count := roundi(HILLS*wide*wide)
	for i in count:
		var traffic := _lines()
		var taken := _taken()
		var best := {}
		var found := 0
		var looked := 0
		for attempt in 1200:
			var pose := _onward(traffic,58)
			var frame := Transform3D(Basis(Vector3.UP,pose.z-PI/2),Vector3(pose.x,0,pose.y))
			if _flat(frame.origin).length()+13>g.ring-g.RING_HALF: continue
			var clear := true
			for along in range(-60,61,6):
				var at:Vector3 = frame*Vector3(along,0,0)
				# The hill itself needs its full width, the ground beyond only a lane.
				clear = clear and _open(_flat(at),_flat(frame.basis.z),13.0 if absi(along)<36 else 5.0)
				if not clear: break
			if not clear: continue
			var over := PackedVector3Array([frame*Vector3(-31,0,0),frame*Vector3(-9,0,0),frame*Vector3(9,0,0),frame*Vector3(31,0,0)])
			var there := _line(over,false)
			over.reverse()
			var ways := mini(_welcome(there,traffic),_welcome(_line(over,false),traffic))
			looked += 1
			found += int(ways>=WELCOME)
			var score := ways+_room(frame.origin,taken)
			if ways>=WELCOME and score>best.get("score",0): best = {"score":score,"frame":frame}
			if found>=CHOICES or looked>=LOOK: break
		if best.is_empty(): return i
		g.lay_block(g.BLOCK_EAST+i,best.frame)
		for side in [-1,1]: _keep(best.frame*Vector3(side*31,0,0),best.frame.basis.x*side,RUNOUT,6.0)
	return count

func _jumps() -> int:
	var count := roundi(JUMPS*wide*wide)
	for n in count:
		var traffic := _lines()
		var taken := _taken()
		var best := {}
		var found := 0
		var looked := 0
		for attempt in 1200:
			var pose := _onward(traffic,16)
			var frame := Transform3D(Basis(Vector3.UP,pose.z+PI),Vector3(pose.x,0,pose.y))
			var clear := true
			for along in range(-16,65,5):
				var at := _flat(frame*Vector3(0,0,-along))
				clear = at.length()<g.ring-g.RING_HALF-6 and _open(at,_flat(frame.basis.x),g.KICK_HALF+3.0)
				# Players start on the plaza facing away from any ramp.
				clear = clear and (at.length()>20 or along>g.KICK_LENGTH)
				if not clear: break
			if not clear: continue
			var score := _welcome(_line(PackedVector3Array([frame*Vector3(0,0,8),frame.origin,frame*Vector3(0,g.KICK_HEIGHT,-g.KICK_LENGTH-1)]),true),traffic)
			looked += 1
			found += int(score>=WELCOME)
			var worth := score+_room(frame*Vector3(0,0,-30),taken)
			if score>=WELCOME and worth>best.get("score",0): best = {"score":worth,"frame":frame}
			if found>=CHOICES or looked>=LOOK: break
		if best.is_empty(): return n
		g.lay_jump(best.frame)
		_keep_jumps(g.jump_frames.size()-1)
	return count

# Points along everything that is there to ride.
func _taken() -> PackedVector2Array:
	var out := PackedVector2Array()
	for ride in g.rides+g.crests:
		for i in range(0,ride.size(),2): out.append(_flat(ride[i]))
	for frame in g.jump_frames: out.append(_flat(frame*Vector3(0,0,-30)))
	return out

# Empty ground wants filling most: worth up to four more ways in and on.
func _room(at:Vector3, taken:PackedVector2Array) -> float:
	var gap:float = g.ring-_flat(at).length()
	for p in taken: gap = minf(gap,p.distance_to(_flat(at)))
	return 4*minf(gap/LONELY,1)

# Somewhere a rider leaving one of these runs could reach with a gentle turn.
func _onward(traffic:Array, near:float) -> Vector3:
	var from:Vector3 = _pick(traffic).end
	var bend := rng.randf_range(24,90)*(1 if rng.randf()<0.5 else -1)
	var here := Route.step(from,rng.randf_range(0,1.3)*absf(bend),bend)
	return Route.step(here,near+rng.randf_range(0,60),0)

# How well a new run would sit among the others: ways in or ways on, whichever
# are fewer.
func _welcome(line:Dictionary, traffic:Array) -> int:
	var ways_in := 0
	var ways_on := 0
	for other in traffic:
		if ways_in<WELCOME*2 and _joins(other,line): ways_in += 1
		if ways_on<WELCOME*2 and _joins(line,other): ways_on += 1
	return mini(ways_in,ways_on)

# For every run, how many others a rider can turn into at its end. Plans on the
# ground alone, like tests/flow.gd, but without riding. Returns the share of
# runs on one endless loop, how many runs lead nowhere, and how many climbs a
# rider on the ring road can turn up to get back among the stands.
func hand_offs() -> Dictionary:
	var lines := _lines()
	var links := []
	var back := []
	for i in lines.size():
		links.append([])
		back.append([])
	var dead := 0
	var climbs := {}
	busy.clear()
	for i in lines.size():
		for k in lines.size():
			if k==i: continue
			if not _joins(lines[i],lines[k],true): continue
			links[i].append(k)
			back[k].append(i)
			if lines[i].ring and not lines[k].ring and lines[k].need>CLIMB_BACK: climbs[k] = true
		dead += int(links[i].is_empty())
	var most := 0
	var left := range(lines.size())
	while left.size():
		var there := _flood(left[0],links)
		var here := _flood(left[0],back)
		var both := there.keys().filter(func(k): return here.has(k))
		most = maxi(most,both.size())
		left = left.filter(func(k): return not k in both)
	return {"share":float(most)/lines.size(),"dead":dead,"returns":climbs.size(),"lines":lines.size()}

func _lines() -> Array:
	var out := []
	for course in g.courses():
		var points:PackedVector3Array = course.points
		# Past a hilltop the ring road rolls gently down to the next jump. Every
		# other stretch of it leaves a rider fast.
		var slow:bool = course.name.begins_with("ring") and int(course.name)%2==0
		out.append(_line(points,course.get("flies",false),CRUISE if slow else 0.0,course.name.begins_with("ring")))
		if course.get("both",false):
			points = points.duplicate()
			points.reverse()
			out.append(_line(points,false,0.0,course.name.begins_with("ring")))
	return out

# speed: what a rider ends the run with. need: what it takes to finish it.
func _line(points:PackedVector3Array, flies:bool, speed:=0.0, ring:=false) -> Dictionary:
	var gates := []
	for k in points.size()-1:
		if k>0 and (flies or points[k].y>0.3 or points.size()-k<4): continue
		gates.append(Route.pose(points[k],points[k+1]-points[k]))
	var end := points[-1]
	var way := ((end-points[-2])*Vector3(1,0,1)).normalized()
	# A jump throws its rider on.
	if flies: end += way*45
	var rise := points[-1].y-points[0].y
	if speed==0: speed = CRUISE if rise>4 else QUICK
	var need := sqrt(WALK*WALK+CLIMB*rise)+1 if rise>4 and not flies else 0.0
	return {"ring":ring,"speed":speed,"need":need,"gates":gates,"start":points[0].y,"end":Route.pose(end,way),"high":g.height(end)}

func _joins(a:Dictionary, b:Dictionary, note:=false) -> bool:
	if a.speed<b.need: return false
	var radius := clampf(a.speed/1.9*1.25,9,40)
	var from:Vector3 = a.end
	for gate in b.gates:
		var gap := Vector2(gate.x-from.x,gate.y-from.y).length()
		if gap>FLOW_REACH: continue
		if gap<8 and cos(gate.z-from.z)>0.85 and absf(a.high-b.start)<2: return true
		for option in Route.options(from,gate,radius,radius):
			if option.length>FLOW_REACH or option.turn>FLOW_TURN: continue
			var before:float = a.high
			var clear := true
			var path := Route.trace(from,option.legs,3.0)
			for q in path:
				var y:float = g.height(Vector3(q.x,0,q.y))
				if absf(y-before)>2.4 or Vector2(q.x,q.y).length()>g.radius-6:
					clear = false
					break
				before = y
			if not clear: continue
			if note:
				_note(path)
				# Slower riders turn tighter.
				for part in [0.45,0.7]:
					var tight := Route.options(from,gate,radius*part,radius*part)
					if tight: _note(Route.trace(from,tight[0].legs,3.0))
			return true
	return false

func _note(path:Array[Vector3]):
	for q in path:
		var cell := Vector2i(floori(q.x/BUSY),floori(q.y/BUSY))
		busy[cell] = busy.get(cell,0)+1

# How many planned turns pass close by, so launchers can stay out of the way.
func traffic(p:Vector3) -> int:
	var out := 0
	var at := Vector2i(floori(p.x/BUSY),floori(p.z/BUSY))
	for x in range(-1,2):
		for z in range(-1,2): out += busy.get(at+Vector2i(x,z),0)
	return out

static func _flood(from:int, edges:Array) -> Dictionary:
	var seen := {from:true}
	var stack := [from]
	while stack.size():
		for k in edges[stack.pop_back()]:
			if seen.has(k): continue
			seen[k] = true
			stack.append(k)
	return seen
