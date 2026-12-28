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
const Planner = preload("res://arena/planner.gd")
# The fence's inner face is the reference for movement, combat and scenery.
const CLASSIC := 250.0
# Ground in a generated park, as a multiple of the classic one's.
# Twice the ground is an experiment, played with -- --double-park. It still has
# empty wedges between the long runs, so tests/flow.gd fails its coverage.
static var area := 2.0 if "--double-park" in OS.get_cmdline_user_args() else 1.0
# Limits of the park being played. Parks still being drawn keep to their own radius.
static var fence := CLASSIC
static var rim := CLASSIC-0.5
static var spawn_limit := CLASSIC-2.0
static var mob_limit := CLASSIC-1.0
static var shot_limit := CLASSIC+4.0
const PLAZA := 32.0
const TRACK := [Vector3(-62,30,98),Vector3(-22,42,132),Vector3(36,33,140),Vector3(88,42,132),
	Vector3(112,28,100),Vector3(82,34,82),Vector3(40,29,96),Vector3(0,37,84),Vector3(-36,28,78)]
const VERGE := 26.0 # from the middle of the ring road to the fence
const RING_HALF := 9.0
const KICK_LENGTH := 18.0
const KICK_HEIGHT := 4.0
const KICK_HALF := 6.0
# Jump ramps along the ring road, back to back so they chain either way.
const KICKERS := 7 # in the classic park, and spaced the same in others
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
const LINKED := 0.93 # share of runs a new layout must join in one endless loop
const RETURNS := 4 # climbs it must offer from the ring road back to the stands
# Chests, gold ones too, and High-Strikers stay this far from one another, so a
# prize is always a trip and never a cluster. In metres, before the park widens.
const APART := 42.0
const CLOSEST := 0.8 # share of that to settle for when a park has no better spot
const TRIES := 400 # spots looked at for each of them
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

enum {
	STATION_RELIC,
	STATION_CHEST,
	STATION_SHRINE,
	STATION_RUSH_BELL,
	STATION_SIZZLE_PRESS,
	STATION_BOSS_BELL,
	STATION_PEPPER,
	STATION_ORDER,
}
const SPACED := [STATION_RELIC, STATION_CHEST, STATION_SHRINE]
var map_seed := 0
var radius := CLASSIC
var ring := CLASSIC-VERGE # of the ring road
var kickers := KICKERS
var span := 104 # cells along each side
var stands:Array[Dictionary] = []
var stand_frames:Array[Transform3D] = []
var jump_frames:Array[Transform3D] = []
var strikers:Array = [] # [from:Vector3, stand_index:int, local_target:Vector3, world_target:Vector3]
var pads:Array[Vector3] = []
var stations:Array[Dictionary] = [] # {id, kind, pos, yaw, meta}
var path_angles:Array[float] = []
var kicker_start := KICKER_START
var circuit:Array = [BIG_TOP,BIG_WHEEL,COASTER,HELTER] # stands in the order the links visit them
var runs:Array = [] # every link and spoke: [kind, stand, next stand or -1, pose at the top, legs]
var track_flipped := false

func stand_transform(index:int) -> Transform3D:
	return stand_frames[index]

func _init(seed_value:int = 0, plan := {}):
	if plan.is_empty(): generate(seed_value)
	else: _follow(seed_value,plan)

# Seed 0 is the classic park, for bots and benchmarks. Any other draws a new one.
func generate(seed_value:int = 0) -> Dictionary:
	map_seed = seed_value
	_resize(CLASSIC*sqrt(area) if seed_value else CLASSIC)
	if seed_value==0:
		_classic()
		return validate()
	var rng := RandomNumberGenerator.new()
	for attempt in 30:
		rng.seed = int(seed_value)*2654435761+attempt*1013904223+17
		var planner := Planner.new(self,rng)
		if not planner.draw(): continue
		var hand_offs := planner.hand_offs()
		if hand_offs.share<LINKED or hand_offs.returns<RETURNS: continue
		_furnish(true,rng,planner)
		var report := validate()
		if report.ok: return report
	push_warning("Seed %d never made a park that flows. Using the classic one." % seed_value)
	_resize(CLASSIC)
	_classic()
	return validate()

# Everything the seed decided, small enough to send. Other players build from
# this instead of the seed: machines can round differently, and one placement
# judged the other way would leave them in a different park.
func plan() -> Dictionary:
	if map_seed==0: return {}
	return {"radius":radius,"stands":stand_frames,"circuit":circuit,"flipped":track_flipped,"kickers":kicker_start,"runs":runs,
		"jumps":jump_frames.slice(kickers*2),"strikers":strikers,"pads":pads,"stations":stations}

func _follow(seed_value:int, plan:Dictionary):
	map_seed = seed_value
	_resize(plan.radius)
	reset()
	stand_frames.assign(plan.stands.slice(0,4))
	circuit = plan.circuit
	track_flipped = plan.flipped
	kicker_start = plan.kickers
	lay_stands()
	lay_ring()
	for run in plan.runs: lay_run(run)
	for i in range(4,plan.stands.size()): lay_block(i,plan.stands[i])
	for frame in plan.jumps: lay_jump(frame)
	_paths()
	strikers.assign(plan.strikers)
	pads.assign(plan.pads)
	stations.assign(plan.stations)

func _resize(to:float):
	radius = to
	ring = to-VERGE
	kickers = roundi(KICKERS*to/CLASSIC)
	span = ceili((to+10)*2/CELL)

# Everything that must stay inside the fence keeps to this park from now on.
func enclose():
	fence = radius
	rim = radius-0.5
	spawn_limit = radius-2.0
	mob_limit = radius-1.0
	shot_limit = radius+4.0

# This park across, against the classic one.
func wide() -> float: return radius/CLASSIC

func reset():
	stands.clear()
	stand_frames.clear()
	pieces.clear()
	rides.clear()
	crests.clear()
	ridges.clear()
	jump_frames.clear()
	strikers.clear()
	pads.clear()
	stations.clear()
	path_angles.clear()
	runs.clear()
	_cells.clear()
	_cells.resize(span*span)

func _classic():
	reset()
	circuit = [BIG_TOP,BIG_WHEEL,COASTER,HELTER]
	track_flipped = false
	kicker_start = KICKER_START
	for i in 4: stand_frames.append(stand(i))
	# In this order, because scenery picks pieces by number.
	_name_stands()
	_lay_stand(BIG_TOP)
	_spoke(CHUTE,BIG_TOP,Vector2(-8,-30),2,TAU*0.73,1,28)
	_spoke(RIDGE,BIG_TOP,Vector2(30,-20),1,TAU*0.455,-1,60)
	_lay_stand(BIG_WHEEL)
	_spoke(CHUTE,BIG_WHEEL,Vector2(-30,-15),3,TAU*0.405,1,34)
	_spoke(RIDGE,BIG_WHEEL,Vector2(0,-26),2,TAU*0.215,-1,40)
	_lay_stand(COASTER)
	_spoke(CHUTE,COASTER,Vector2(-20,-20),2,TAU*0.11,1,40)
	_spoke(CHUTE,COASTER,Vector2(35,-20),2,TAU*0.925,-1,32)
	_lay_stand(HELTER)
	_spoke(CHUTE,HELTER,Vector2(12,-30),2,TAU*0.885,1,26)
	_link(BIG_TOP,Vector2(30,10),1,BIG_WHEEL,Vector2(-30,12),3,45)
	_link(BIG_WHEEL,Vector2(30,-12),1,COASTER,Vector2(-62,0),3,42)
	_link(COASTER,Vector2(62,0),1,HELTER,Vector2(-30,-14),3,30)
	_link(HELTER,Vector2(30,-14),1,BIG_TOP,Vector2(-30,-10),3,40)
	_rollers()
	for i in [BLOCK_EAST,BLOCK_SOUTH]: lay_block(i,stand(i))
	_ring_jumps()
	for spot in MEADOW_KICKERS: lay_jump(Transform3D(Basis(Vector3.UP,spot[1]+PI),spot[0]))
	_furnish(false,RandomNumberGenerator.new())

func _furnish(procedural:bool, rng:RandomNumberGenerator, planner=null):
	if not procedural: rng.seed = 17
	_paths()
	_place_strikers(procedural)
	_place_pads(procedural,rng,planner)
	_place_stations(procedural,rng)

# Trodden ways out to the ring road, between the stands.
func _paths():
	if map_seed==0:
		path_angles.assign([2.75,1.05,-0.45,-1.75])
		return
	for i in 4:
		var a:Vector3 = stand_frames[circuit[i]].origin
		var b:Vector3 = stand_frames[circuit[(i+1)%4]].origin
		var from := atan2(a.x,a.z)
		path_angles.append(from-fposmod(from-atan2(b.x,b.z),TAU)/2)

func _place_strikers(procedural:bool):
	if not procedural:
		var raw := [
			[Vector3(-44,0,-8), BIG_TOP, Vector3(-14,0,8)],
			[Vector3(26,0,-34), BIG_WHEEL, Vector3(-14,0,6)],
			[Vector3(12,0,40), COASTER, Vector3(18,0,2)],
			[Vector3(-36,0,28), HELTER, Vector3(12,0,6)],
		]
		for s in raw:
			var target:Vector3 = stand_frames[s[1]] * s[2]
			target.y = height(target)
			strikers.append([s[0], s[1], s[2], target])
		return

	var local_targets := {
		BIG_TOP: Vector3(-14, 0, 8),
		BIG_WHEEL: Vector3(-14, 0, 6),
		COASTER: Vector3(18, 0, 2),
		HELTER: Vector3(12, 0, 6),
	}
	for idx in [BIG_TOP, BIG_WHEEL, COASTER, HELTER]:
		var target_local:Vector3 = local_targets[idx]
		var target_world:Vector3 = stand_frames[idx] * target_local
		target_world.y = height(target_world)
		var base_dir := Vector3(stands[idx].at.x, 0, stands[idx].at.z).normalized()
		var chosen := Vector3.ZERO
		var found := false
		# Offset angularly from the stand's front ramp so the striker never blocks ramp run-out.
		var back:float = maxf(0,stands[idx].at.length()-Planner.REACH[idx].y)
		for side in [-1.0, 1.0]:
			for ang_deg in [24.0, 32.0, 40.0, 18.0, 48.0]:
				for radius in [44.0, 48.0, 38.0, 54.0]:
					var cand:Vector3 = base_dir.rotated(Vector3.UP, deg_to_rad(side * ang_deg)) * (radius + back)
					if _striker_spot_clear(cand):
						chosen = cand
						found = true
						break
				if found: break
			if found: break
		if not found:
			chosen = base_dir.rotated(Vector3.UP, 0.55) * (44.0 + back)
		strikers.append([chosen, idx, target_local, target_world])

func _striker_spot_clear(p:Vector3) -> bool:
	if height(p) > 0.01 or clearance(p) < 5.5:
		return false
	if _near_runout(p, 12.0) or _near_kicker(p, 10.0):
		return false
	for s in strikers:
		if p.distance_to(s[0]) < 14.0:
			return false
	return true

func _place_pads(procedural:bool, rng:RandomNumberGenerator, planner=null):
	if not procedural:
		for i in 4:
			pads.append(Vector3(sin(PI/4+TAU*i/4+0.62)*20, 0, cos(PI/4+TAU*i/4+0.62)*20))
		for spot in [Vector3(10,0,-135),Vector3(38,0,-138),Vector3(64,0,-60),Vector3(74,0,18),Vector3(-90,0,-6),
				Vector3(-62,0,84),Vector3(-34,0,150),Vector3(66,0,148),Vector3(104,0,24),Vector3(-190,0,22)]:
			pads.append(spot)
		for i in kickers:
			var a := kicker_start + TAU*(i+0.55)/kickers
			pads.append(Vector3(sin(a), 0, cos(a)) * (ring + 13))
		for i in pads.size():
			pads[i].y = height(pads[i])
		return

	# 4 plaza pads, each in the quietest spot of its quarter, if it has one.
	for i in 4:
		var best := Vector3.INF
		var least := 5
		for _try in 40:
			var a := PI/4 + TAU*i/4 + rng.randf_range(-0.6, 0.6)
			var p := Vector3(sin(a), 0, cos(a))*rng.randf_range(16.0, 30.0)
			var passing:int = planner.traffic(p)
			if passing < least and _pad_clear(p):
				best = p
				least = passing
		if best != Vector3.INF: pads.append(best)
	# 7 outer ring pads between kickers.
	for i in kickers:
		var a := kicker_start + TAU*(i+0.55)/kickers
		var p := Vector3(sin(a), 0, cos(a)) * (ring + 13)
		if _pad_clear(p): pads.append(p)
	# 10 meadow / stand-flank pads.
	var added := 0
	var room := wide()*wide()
	for _try in roundi(400*room):
		if added >= roundi(10*room): break
		var a := rng.randf_range(0.0, TAU)
		var r := rng.randf_range(58.0, 205.0*wide())
		var p := Vector3(sin(a)*r, 0, cos(a)*r)
		if planner.traffic(p)<=2 and _pad_clear(p):
			pads.append(p)
			added += 1

func _pad_clear(p:Vector3) -> bool:
	if p.length() > radius - 6.0 or height(p) > 0.01 or clearance(p) <= 3.0:
		return false
	if _near_runout(p, 10.0) or _near_kicker(p, 8.0):
		return false
	for s in strikers:
		if p.distance_to(s[0]) < 8.0: return false
	for existing in pads:
		if p.distance_to(existing) < 16.0: return false
	return true

func _place_stations(procedural:bool, rng:RandomNumberGenerator):
	# 1. Three Gold Relic chests on BIG_TOP, BIG_WHEEL, COASTER hilltops.
	var relic_spots := [
		stand_frames[BIG_TOP] * Vector3(0, 0, 0),
		stand_frames[BIG_WHEEL] * Vector3(-18, 0, -14),
		stand_frames[COASTER] * Vector3(0, 0, -11),
	]
	for i in relic_spots.size():
		_add_station(STATION_RELIC, relic_spots[i], stand_frames[i].basis.get_euler().y, i)

	# 2. Last Call Bell (open Boss Summon) on HELTER hilltop or a prominent terrace.
	var boss_stand:int = HELTER if not procedural else [HELTER, BIG_TOP, BIG_WHEEL, COASTER][rng.randi_range(0, 3)]
	var boss_local:Vector3 = {
		HELTER: Vector3(0, 0, -12),
		BIG_TOP: Vector3(14, 0, -14),
		BIG_WHEEL: Vector3(14, 0, -12),
		COASTER: Vector3(-22, 0, -10),
	}[boss_stand]
	var boss_pos:Vector3 = stand_frames[boss_stand] * boss_local
	_add_station(STATION_BOSS_BELL, boss_pos, stand_frames[boss_stand].basis.get_euler().y, 0)

	var gap := APART*wide() if procedural else 0.0
	# 3. Prize Chests (8, more below): elevated wing/terrace spots off the ride line + open midway/ring clearings.
	var elevated_chests := [
		[BIG_TOP, Vector3(-56, 0, -24)],
		[BIG_WHEEL, Vector3(52, 0, -22)],
		[COASTER, Vector3(36, 0, -10)],
		[HELTER, Vector3(24, 0, 26)],
	]
	var chest_count := 0
	for entry in elevated_chests:
		var pos:Vector3 = stand_frames[entry[0]] * entry[1]
		if _lonely(pos, gap*CLOSEST) and _station_spot_valid(pos, true):
			_add_station(STATION_CHEST, pos, stand_frames[entry[0]].basis.get_euler().y, chest_count)
			chest_count += 1
	_scatter_ground_stations(STATION_CHEST, maxi(4, 8 - chest_count), 50.0, 212.0, rng, chest_count, null, gap)

	# 4. High-Striker Shrines (6, the first golden, more below): elevated terrace spots + open ground.
	var elevated_shrines := [
		[BIG_TOP, Vector3(56, 0, -24)],
		[BIG_WHEEL, Vector3(-52, 0, -22)],
	]
	var shrine_count := 0
	for entry in elevated_shrines:
		var pos:Vector3 = stand_frames[entry[0]] * entry[1]
		if _lonely(pos, gap*CLOSEST) and _station_spot_valid(pos, true):
			_add_station(STATION_SHRINE, pos, stand_frames[entry[0]].basis.get_euler().y, shrine_count)
			shrine_count += 1
	_scatter_ground_stations(STATION_SHRINE, maxi(4, 6 - shrine_count), 48.0, 200.0, rng, shrine_count, null, gap)

	# 5. Rush Bells: clear the horde to earn the prize.
	_scatter_ground_stations(STATION_RUSH_BELL, 3, 46.0, 175.0, rng)

	# 6. Sizzle Presses (3 spell tier-up stations) at accessible midway hubs.
	_scatter_ground_stations(STATION_SIZZLE_PRESS, 3, 42.0, 155.0, rng)

	# 7. Enough extras to keep a whole stage busy. Haystacks and trestles are placed
	# without regard to these, so these keep clear of them instead: changing how
	# many there are never moves anything a slide can hit.
	var line := track()
	var baked := line.get_baked_length()
	var under := PackedVector2Array()
	for i in int(baked/4.0):
		var at := line.sample_baked(i*4.0)
		under.append(Vector2(at.x,at.z))
	_scatter_ground_stations(STATION_CHEST, 16, 50.0, 212.0, rng, 8, under, gap)
	_scatter_ground_stations(STATION_SHRINE, 4, 48.0, 200.0, rng, 6, under, gap)
	_scatter_ground_stations(STATION_RUSH_BELL, 2, 46.0, 175.0, rng, 3, under)
	# Ghost Peppers and Double Orders: take on more danger for more loot.
	_scatter_ground_stations(STATION_PEPPER, 4, 46.0, 205.0, rng, 0, under)
	_scatter_ground_stations(STATION_ORDER, 2, 60.0, 200.0, rng, 0, under)

func track_points() -> Array:
	var points := []
	for pt in TRACK:
		var at:Vector3 = stand(COASTER).affine_inverse()*pt
		if track_flipped: at.x = -at.x
		points.append(stand_transform(COASTER)*at)
	return points

# The roller coaster's rail. It follows its stand.
func track() -> Curve3D:
	var points := track_points()
	var out := Curve3D.new()
	var count := points.size()
	for i in count+1:
		var tangent:Vector3 = (points[(i+1)%count]-points[(i+count-1)%count])/6.0
		out.add_point(points[i%count],-tangent,tangent)
	return out

func _scatter_ground_stations(kind:int, count:int, min_r:float, max_r:float, rng:RandomNumberGenerator, first := 0, under = null, gap := 0.0):
	var placed := first
	var sector := TAU / maxi(1, count)
	var offset := rng.randf_range(0.0, TAU)
	for slot in count:
		for try in 48 if gap == 0 else TRIES:
			var a := offset + slot * sector + rng.randf_range(-sector * 0.42, sector * 0.42)
			var r := rng.randf_range(min_r, max_r)
			# Nowhere left in its own slice, so look over the whole park.
			if try >= 48:
				a = rng.randf()*TAU
				r = sqrt(rng.randf_range(min_r*min_r, max_r*max_r))
			var p := Vector3(sin(a)*r, 0, cos(a)*r)*wide()
			if not _lonely(p, gap*lerpf(1.0, CLOSEST, float(try)/TRIES)): continue
			if _station_spot_valid(p, false) and (under == null or not Array(under).any(func(at): return at.distance_to(Vector2(p.x,p.z)) < 8.0)):
				_add_station(kind, p, atan2(-p.x, -p.z), placed)
				stations[-1].extra = under != null
				placed += 1
				break

# No chest or High-Striker within this distance?
func _lonely(p:Vector3, gap:float) -> bool:
	if gap == 0: return true
	for st in stations:
		if st.kind in SPACED and Vector2(p.x-st.pos.x, p.z-st.pos.z).length() < gap: return false
	return true

func _add_station(kind:int, pos:Vector3, yaw:float, meta:int):
	var flat := Vector3(pos.x, height(pos), pos.z)
	stations.append({
		"id": stations.size(),
		"kind": kind,
		"pos": flat,
		"yaw": yaw,
		"meta": meta,
		"extra": false, # see _place_stations
	})

func _station_spot_valid(p:Vector3, allow_elevated:bool) -> bool:
	var flat := Vector3(p.x, 0, p.z)
	if flat.length() > radius - 14.0 or flat.length() < 26.0:
		return false
	var h := height(flat)
	if not allow_elevated:
		if h > 0.01 or clearance(flat) < 6.0:
			return false
	else:
		# Must sit on a level surface (no ramp slope).
		for dir in [Vector3(1.5,0,0), Vector3(-1.5,0,0), Vector3(0,0,1.5), Vector3(0,0,-1.5)]:
			if absf(height(flat + dir) - h) > 0.05:
				return false
	if _near_runout(flat, 12.0) or _near_kicker(flat, 10.0):
		return false
	if _near_ride_line(flat, 8.0):
		return false
	for s in strikers:
		if flat.distance_to(Vector3(s[0].x, 0, s[0].z)) < 10.0:
			return false
	for pad in pads:
		if flat.distance_to(Vector3(pad.x, 0, pad.z)) < 8.0:
			return false
	for st in stations:
		if flat.distance_to(Vector3(st.pos.x, 0, st.pos.z)) < 14.0:
			return false
	return true

func _near_runout(p:Vector3, margin:float) -> bool:
	for ride in rides + crests:
		var foot:Vector3 = ride[-1]
		if foot.y > 1.0: continue
		var away := (foot - ride[-2]) * Vector3(1, 0, 1)
		if away.length_squared() < 0.01: continue
		var end := foot + away.normalized() * 32.0
		var flat_p := Vector3(p.x, 0, p.z)
		var flat_foot := Vector3(foot.x, 0, foot.z)
		var flat_end := Vector3(end.x, 0, end.z)
		if Geometry3D.get_closest_point_to_segment(flat_p, flat_foot, flat_end).distance_to(flat_p) < margin:
			return true
	return false

func _near_ride_line(p:Vector3, margin:float) -> bool:
	var h := height(p)
	for ride in rides + crests:
		for k in range(1, ride.size()):
			var a:Vector3 = ride[k-1]
			var b:Vector3 = ride[k]
			if absf((a.y + b.y) * 0.5 - h) > 3.5: continue
			var closest := Geometry3D.get_closest_point_to_segment(Vector3(p.x, h, p.z), a, b)
			if Vector2(closest.x - p.x, closest.z - p.z).length() < margin:
				return true
	return false

func _near_kicker(p:Vector3, margin:float) -> bool:
	for frame in jump_frames:
		var local:Vector3 = frame.affine_inverse() * p
		if absf(local.x) < KICK_HALF + margin and local.z < 16.0 and local.z > -66.0:
			return true
	return false

# Built-in flow validator: ensures every generated fairground has smooth ramps,
# clear run-outs, valid launchers, reachable hilltops, and clean station spots.
func validate() -> Dictionary:
	var issues:Array[String] = []
	var steepest := 0.0
	for piece in pieces:
		if piece.kind != RAMP: continue
		steepest = maxf(steepest, (piece.high - piece.low) / (piece.half.y * 2.0))
	if rad_to_deg(atan(steepest)) >= 45.0:
		issues.append("ramp too steep: %.1f deg" % rad_to_deg(atan(steepest)))

	# Spawn area must be flat ground.
	for sp in [Vector3(-3,0,6), Vector3(0,0,6), Vector3(3,0,6)]:
		if height(sp) > 0.01:
			issues.append("spawn obstructed at %s" % sp)

	# Jump ramps must have clear approach and landing.
	for i in jump_frames.size():
		var frame := jump_frames[i]
		var ends := KICK_LENGTH * (2 if i < kickers * 2 else 1)
		for side in [-5, 0, 5]:
			for along in range(-14, 60, 4):
				if along >= 0 and along <= ends: continue
				if height(frame * Vector3(side, 0, -along)) >= 0.01:
					issues.append("jump ramp obstructed at %s" % frame.origin.round())
					break

	# Ramp run-outs must be clear for at least 24m.
	for ride in rides + crests:
		var foot:Vector3 = ride[-1]
		if foot.y > 1.0: continue
		var away := (foot - ride[-2]) * Vector3(1, 0, 1)
		if away.length_squared() < 0.01: continue
		var dir := away.normalized()
		for along in range(2, 24, 3):
			if height(foot + dir * along) >= 0.01:
				issues.append("ramp run-out blocked at %s" % foot.round())
				break

	# Strikers must sit on open ground and land on a raised stand.
	for s in strikers:
		if height(s[0]) > 0.01:
			issues.append("striker not on flat ground at %s" % s[0].round())
		if height(s[3]) < 12.0:
			issues.append("striker target too low at %s" % s[3].round())

	# Star pads on open floor.
	for pad in pads:
		if height(pad) > 0.01 or clearance(pad) <= 2.5:
			issues.append("star pad crowded at %s" % pad.round())

	# Station count & level-surface checks.
	var counts := {}
	for st in stations:
		counts[st.kind] = counts.get(st.kind, 0) + 1
		var p:Vector3 = st.pos
		if Vector2(p.x, p.z).length() > radius - 10.0:
			issues.append("station outside arena at %s" % p.round())
		var h := height(p)
		for dir in [Vector3(1.2,0,0), Vector3(-1.2,0,0), Vector3(0,0,1.2), Vector3(0,0,-1.2)]:
			if absf(height(p + dir) - h) > 0.08:
				issues.append("station on slope at %s" % p.round())
				break
	if map_seed != 0:
		for i in stations.size():
			for k in i:
				if stations[i].kind in SPACED and stations[k].kind in SPACED and Vector2(stations[i].pos.x-stations[k].pos.x, stations[i].pos.z-stations[k].pos.z).length() < APART*CLOSEST*wide()-0.01:
					issues.append("prizes crowded at %s" % stations[i].pos.round())
	if counts.get(STATION_BOSS_BELL, 0) != 1:
		issues.append("expected 1 boss bell")
	if counts.get(STATION_RELIC, 0) != 3:
		issues.append("expected 3 relic chests")
	if stations.size() > 128:
		issues.append("too many stations: %d" % stations.size())
	if counts.get(STATION_CHEST, 0) < 16:
		issues.append("too few prize chests: %d" % counts.get(STATION_CHEST, 0))
	if counts.get(STATION_SHRINE, 0) < 7:
		issues.append("too few shrines: %d" % counts.get(STATION_SHRINE, 0))
	if counts.get(STATION_PEPPER, 0) < 2 or counts.get(STATION_ORDER, 0) < 1:
		issues.append("too few risk stations")
	if counts.get(STATION_RUSH_BELL, 0) < 3:
		issues.append("too few rush bells: %d" % counts.get(STATION_RUSH_BELL, 0))
	if counts.get(STATION_SIZZLE_PRESS, 0) < 2:
		issues.append("too few sizzle presses: %d" % counts.get(STATION_SIZZLE_PRESS, 0))

	return {"ok": issues.is_empty(), "issues": issues}

# The four landmarks and their ramps down to the plaza.
func lay_stands():
	_name_stands()
	for i in 4: _lay_stand(i)

func _name_stands():
	for i in 4:
		stands.append(STANDS[i].duplicate())
		stands[i].at = stand_frames[i].origin

func _lay_stand(index:int):
	var half:Vector2 = [Vector2(30,30),Vector2(30,26),Vector2(62,20),Vector2(30,30)][index]
	_flat(index,0,0,half.x,half.y,TOPS[index])
	match index:
		BIG_TOP: _ramp(index,Vector2(0,30),0,12,TOPS[index],0,84)
		BIG_WHEEL: _ramp(index,Vector2(0,26),0,11,TOPS[index],0,62)
		COASTER:
			for side in [-1,1]: _ramp(index,Vector2(side*40,20),0,11,TOPS[index],0,42)
		HELTER: _ramp(index,Vector2(0,30),0,11,TOPS[index],0,42)

# A hill to ride over.
func lay_block(index:int, frame:Transform3D):
	stand_frames.append(frame)
	stands.append(STANDS[BLOCK_EAST+index%2].duplicate())
	stands[index].at = frame.origin
	_flat(index,0,0,9,9,6)
	for turn in [1,3]: _ramp(index,Vector2(sin(turn*PI/2)*9,0),turn,9,6,0,22)

# Origin at the foot of each jump ramp, facing the lip along -z.
func lay_jump(frame:Transform3D):
	jump_frames.append(frame)
	_add(KICKER,frame*Transform3D(Basis.IDENTITY,Vector3(0,0,-KICK_LENGTH/2)),Vector2(KICK_HALF,KICK_LENGTH/2),KICK_HEIGHT,0,Color("1c8fb8"))

func lay_ring():
	_ring_jumps()
	_rollers()

func _ring_jumps():
	for i in kickers:
		var angle := kicker_start+TAU*i/kickers
		lay_jump(Transform3D(Basis(Vector3.UP,angle-PI/2),Vector3(sin(angle),0,cos(angle))*ring))
		# Back to back, so the road can be ridden both ways.
		lay_jump(jump_frames[-1]*Transform3D(Basis(Vector3.UP,PI),Vector3(0,0,-KICK_LENGTH*2)))

# Low hills between the jumps on the ring road, for either direction.
func _rollers():
	for i in kickers:
		var angle := kicker_start+TAU*(i+0.56)/kickers
		for turn in [0,PI]:
			var frame := Transform3D(Basis(Vector3.UP,angle+PI/2+turn),Vector3(sin(angle),0,cos(angle))*ring)
			_add(RAMP,frame*Transform3D(Basis.IDENTITY,Vector3(0,0,ROLLER/2)),Vector2(7,ROLLER/2),ROLLER_HEIGHT,0,Color("d8432f") if i%2 else Color("f0a41c"))

func _flat(owner_stand:int, x:float, z:float, half_x:float, half_z:float, y:float):
	_add(FLAT,stand_transform(owner_stand)*Transform3D(Basis.IDENTITY,Vector3(x,0,z)),Vector2(half_x,half_z),y,y,stands[owner_stand].hue)

# edge: middle of the top edge. turn: quarter turns from +z toward +x.
func _ramp(owner_stand:int, edge:Vector2, turn:int, half:float, high:float, low:float, run:float):
	var basis := Basis(Vector3.UP,turn*PI/2)
	var top := Vector3(edge.x,0,edge.y)
	var frame := stand_transform(owner_stand)
	_add(RAMP,frame*Transform3D(basis,top+basis.z*run/2),Vector2(half,run/2),high,low,stands[owner_stand].hue)
	_ride(owner_stand,[top-basis.z*6+Vector3.UP*high,top+Vector3.UP*high,top+basis.z*run+Vector3.UP*low])

func _ride(owner_stand:int, points:Array):
	var out := PackedVector3Array()
	for p in points: out.append(stand_transform(owner_stand)*p)
	rides.append(out)

# Pose on a stand's edge, facing out. turn: quarter turns from +z toward +x.
func edge(owner_stand:int, at:Vector2, turn:int) -> Vector3:
	var frame := stand_transform(owner_stand)
	return Route.pose(frame*Vector3(at.x,0,at.y),frame.basis*Basis(Vector3.UP,turn*PI/2).z)

# From a stand to the ring road, joining it at an angle round the park.
# way: 1 to join anticlockwise, -1 clockwise.
func _spoke(kind:int, owner_stand:int, at:Vector2, turn:int, angle:float, way:int, radius:float):
	var foot := Vector3(sin(angle),cos(angle),0)*(ring-RING_HALF-10)
	foot.z = angle+way*(PI/2-0.3)
	var from := edge(owner_stand,at,turn)
	lay_run([kind,owner_stand,-1,from,_smooth(from,foot,radius)])

func _link(a:int, at_a:Vector2, turn_a:int, b:int, at_b:Vector2, turn_b:int, radius:float):
	var from := edge(a,at_a,turn_a)
	var to := edge(b,at_b,turn_b)
	to.z += PI
	lay_run([CHUTE,a,b,from,_smooth(from,to,radius)])

func lay_run(run:Array):
	runs.append(run)
	_run(run[0],run[3],run[4],9.0 if run[0]==RIDGE else 8.5,TOPS[run[1]],TOPS[run[2]] if run[2]>=0 else 0.0,STANDS[run[1]].hue)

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
	for n in kickers*2:
		var i := floori(n/2.0)
		var cuts := [0.56,0.93] if n%2==0 else [0.93,1.56]
		var line := PackedVector3Array()
		for k in 41:
			var angle:float = kicker_start+TAU*(i+cuts[0]+(cuts[1]-cuts[0])*k/40.0)/kickers
			var at := Vector3(sin(angle),0,cos(angle))*ring
			line.append(at+Vector3.UP*height(at))
		out.append({"name":"ring %d" % n,"points":line,"both":true})
	var number := 0
	for frame in jump_frames.slice(kickers*2):
		out.append({"name":"jump ramp %d" % number,"points":PackedVector3Array([frame*Vector3(0,0,8),frame.origin,frame*Vector3(0,KICK_HEIGHT,-KICK_LENGTH-1)]),"flies":true})
		number += 1
	return out

func _place(at:Vector3) -> String:
	const NAMES := ["Big Top","Big Wheel","Coaster","Helter Skelter","East Block","South Block"]
	if at.y>4:
		for i in stands.size():
			if at.distance_to(stands[i].at+Vector3.UP*at.y)<75: return NAMES[i] if i<NAMES.size() else "Hill %d" % i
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
			var middle := piece.locate(Vector3((x+0.5-span/2.0)*CELL,0,(z+0.5-span/2.0)*CELL))
			if not piece.covers(middle,CELL): continue
			_cells[z*span+x].append(pieces.size())
	pieces.append(piece)
	return piece

func _cell(p:Vector3) -> Vector2i:
	return Vector2i(clampi(floori(p.x/CELL+span/2.0),0,span-1),clampi(floori(p.z/CELL+span/2.0),0,span-1))

func height(pos:Vector3) -> float:
	var at := _cell(pos)
	var best := 0.0
	for i in _cells[at.y*span+at.x]:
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
	ground.size = Vector3(radius*2+60,4,radius*2+60)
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
