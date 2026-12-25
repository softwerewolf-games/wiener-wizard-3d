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

# Stands face the plaza: local +z points at it, x runs along the front.
enum {BIG_TOP, BIG_WHEEL, COASTER, HELTER, BLOCK_EAST, BLOCK_SOUTH}
const STAND_DEFS := [
	{"at":Vector3(-105,0,-105),"hue":Color("d8432f"),"grass":Color("cf8a3e"),"spread":120.0,"min_r":144.0,"max_r":154.0},
	{"at":Vector3(120,0,-35),"hue":Color("139aa6"),"grass":Color("4f9f78"),"spread":110.0,"min_r":124.0,"max_r":136.0},
	{"at":Vector3(12,0,112),"hue":Color("f0a41c"),"grass":Color("c9a336"),"spread":105.0,"min_r":112.0,"max_r":126.0},
	{"at":Vector3(-135,0,70),"hue":Color("8b43b0"),"grass":Color("9a6699"),"spread":85.0,"min_r":142.0,"max_r":156.0},
	{"at":Vector3(168,0,98),"hue":Color("6fae2e"),"grass":Color("8c9f38"),"spread":50.0,"min_r":176.0,"max_r":194.0},
	{"at":Vector3(-30,0,195),"hue":Color("e2672a"),"grass":Color("b99a3a"),"spread":50.0,"min_r":178.0,"max_r":196.0},
]
# Backwards-compatible alias for scripts inspecting default metadata.
const STANDS := STAND_DEFS

enum {
	STATION_RELIC,
	STATION_CHEST,
	STATION_SHRINE,
	STATION_RUSH_BELL,
	STATION_SIZZLE_PRESS,
	STATION_BOSS_BELL,
}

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

var map_seed := 0
var stands:Array[Dictionary] = []
var stand_frames:Array[Transform3D] = []
var pieces:Array[Piece] = []
# Centre lines a wizard can slide without leaving the course.
var rides:Array[PackedVector3Array] = []
var jump_frames:Array[Transform3D] = []
var strikers:Array = [] # [from:Vector3, stand_index:int, local_target:Vector3, world_target:Vector3]
var pads:Array[Vector3] = []
var stations:Array[Dictionary] = [] # {id, kind, pos, yaw, meta}
var path_angles:Array[float] = []
var kicker_start := KICKER_START
var _cells:Array[PackedInt32Array] = []

static func stand(index:int) -> Transform3D:
	var at:Vector3 = STAND_DEFS[index].at
	return Transform3D(Basis(Vector3.UP,atan2(-at.x,-at.z)),at)

static func prize(index:int) -> Vector3:
	return [stand(BIG_TOP).origin,stand(BIG_WHEEL)*Vector3(-18,0,-14),stand(COASTER)*Vector3(0,0,-11)][index]

func stand_transform(index:int) -> Transform3D:
	return stand_frames[index]

func _init(seed_value:int = 0):
	generate(seed_value)

func generate(seed_value:int = 0) -> Dictionary:
	map_seed = seed_value
	var last_report := {"ok":false,"issues":[]}
	for attempt in 16:
		_build_candidate(seed_value, attempt)
		last_report = validate()
		if last_report.ok:
			return last_report
	# Deterministic fallback to seed 0 classic layout if an extreme seed fails all retries.
	_build_candidate(0, 0)
	return validate()

func _reset():
	stands.clear()
	stand_frames.clear()
	pieces.clear()
	rides.clear()
	jump_frames.clear()
	strikers.clear()
	pads.clear()
	stations.clear()
	path_angles.clear()
	_cells.clear()
	_cells.resize(SPAN*SPAN)

func _build_candidate(seed_value:int, attempt:int):
	_reset()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(seed_value) * 2654435761 + attempt * 1013904223 + 17
	var procedural := seed_value != 0

	# 1. Place the 4 major stands and 2 minor blocks.
	for i in STAND_DEFS.size():
		stands.append(STAND_DEFS[i].duplicate())

	if procedural:
		var base_rot := rng.randf_range(0.0, TAU)
		var mirror := -1.0 if rng.randi_range(0, 1) == 1 else 1.0
		var swap_wings := rng.randi_range(0, 1) == 1
		var base_angles := {
			BIG_TOP: atan2(-105.0, -105.0),
			BIG_WHEEL: atan2(120.0, -35.0),
			COASTER: atan2(12.0, 112.0),
			HELTER: atan2(-135.0, 70.0),
		}
		var base_radii := {
			BIG_TOP: 148.5,
			BIG_WHEEL: 125.0,
			COASTER: 112.6,
			HELTER: 152.0,
		}
		var angle_map := {
			BIG_TOP: base_angles[BIG_WHEEL] if swap_wings else base_angles[BIG_TOP],
			BIG_WHEEL: base_angles[BIG_TOP] if swap_wings else base_angles[BIG_WHEEL],
			COASTER: base_angles[COASTER],
			HELTER: base_angles[HELTER],
		}
		for idx in [BIG_TOP, BIG_WHEEL, COASTER, HELTER]:
			var angle:float = base_rot + mirror * angle_map[idx] + rng.randf_range(-0.06, 0.06)
			var dist:float = clampf(base_radii[idx] + rng.randf_range(-4.0, 5.0), STAND_DEFS[idx].min_r, STAND_DEFS[idx].max_r)
			stands[idx].at = Vector3(sin(angle)*dist, 0.0, cos(angle)*dist)
		# Place minor blocks relative to the rotated/mirrored frame with jitter.
		for pair in [[BLOCK_EAST, atan2(168.0, 98.0), 194.5], [BLOCK_SOUTH, atan2(-30.0, 195.0), 197.3]]:
			var idx:int = pair[0]
			var angle:float = base_rot + mirror * pair[1] + rng.randf_range(-0.07, 0.07)
			var dist:float = clampf(pair[2] + rng.randf_range(-5.0, 3.0), STAND_DEFS[idx].min_r, STAND_DEFS[idx].max_r)
			stands[idx].at = Vector3(sin(angle)*dist, 0.0, cos(angle)*dist)
		kicker_start = wrapf(base_rot + mirror * KICKER_START, 0.0, TAU)
		for a in [2.75, 1.05, -0.45, -1.75]:
			path_angles.append(base_rot + mirror * a)
	else:
		kicker_start = KICKER_START
		path_angles = [2.75, 1.05, -0.45, -1.75]

	for i in stands.size():
		var at:Vector3 = stands[i].at
		stand_frames.append(Transform3D(Basis(Vector3.UP, atan2(-at.x, -at.z)), at))

	# 2. Build terrain pieces for each stand.
	_big_top()
	_big_wheel()
	_coaster()
	_helter()
	for i in [BLOCK_EAST, BLOCK_SOUTH]:
		_flat(i, 0, 0, 13, 13, 6)
		for turn in 4:
			_ramp(i, Vector2(sin(turn*PI/2), cos(turn*PI/2))*13, turn, 8, 6, 0, 16)

	# 3. Stepping stones (classic for seed 0; dynamic bridge if clear for procedural seeds).
	if not procedural:
		for stone in [[Vector3(-8,14,-182),0.35],[Vector3(24,12,-170),0.4],[Vector3(54,12,-155),0.5],[Vector3(80,12,-138),0.6]]:
			var at:Vector3 = stone[0]
			_add(FLAT, Transform3D(Basis(Vector3.UP, stone[1]), Vector3(at.x, 0, at.z)), Vector2(10, 10), at.y, at.y, Color("e08a35"))
	else:
		_place_stepping_stones()

	# 4. Ring kickers + validated meadow kickers.
	for i in KICKERS:
		var angle := kicker_start + TAU * i / KICKERS
		var frame := Transform3D(Basis(Vector3.UP, angle - PI/2), Vector3(sin(angle), 0, cos(angle)) * RING)
		_add_kicker(frame)
	if not procedural:
		for spot in [[Vector3(4,0,-58),PI],[Vector3(34,0,180),PI*0.5]]:
			_add_kicker(Transform3D(Basis(Vector3.UP, spot[1]+PI), spot[0]))
	else:
		_place_meadow_kickers(rng)

	# 5. High strikers aimed at the 4 major stands.
	_place_strikers(procedural)

	# 6. Star pads on validated open floor.
	_place_pads(procedural, rng)

	# 7. Stations & POIs (Relics, Prize Chests, High-Striker Shrines, Rush Bells, Sizzle Presses, Last Call Bell).
	_place_stations(procedural, rng)

func _add_kicker(frame:Transform3D):
	jump_frames.append(frame)
	var piece_frame:Transform3D = frame * Transform3D(Basis.IDENTITY, Vector3(0, 0, -KICK_LENGTH/2))
	_add(KICKER, piece_frame, Vector2(KICK_HALF, KICK_LENGTH/2), KICK_HEIGHT, 0, Color("1c8fb8"))

func _place_stepping_stones():
	# Try bridging Big Top's closest wing to Big Wheel's closest wing if they are adjacent.
	var best_pair := []
	var best_dist := INF
	for s1 in [-1, 1]:
		var a := stand_frames[BIG_TOP] * Vector3(s1 * 96, 16, -10)
		for s2 in [-1, 1]:
			var b := stand_frames[BIG_WHEEL] * Vector3(s2 * 86, 12, -10)
			var d := Vector2(a.x - b.x, a.z - b.z).length()
			if d < best_dist:
				best_dist = d
				best_pair = [a, b]
	if best_dist < 45.0 or best_dist > 145.0:
		return
	var a:Vector3 = best_pair[0]
	var b:Vector3 = best_pair[1]
	var steps := clampi(roundi(best_dist / 32.0) - 1, 2, 4)
	var yaw := atan2(b.x - a.x, b.z - a.z)
	for i in range(1, steps + 1):
		var frac := float(i) / (steps + 1)
		var pos := a.lerp(b, frac)
		var flat := Vector3(pos.x, 0, pos.z)
		if flat.length() > RING - 24.0 or clearance(flat) < 15.0:
			continue
		if _near_runout(flat, 14.0):
			continue
		var h := lerpf(14.0, 12.0, frac)
		_add(FLAT, Transform3D(Basis(Vector3.UP, yaw), flat), Vector2(9, 9), h, h, Color("e08a35"))

func _kicker_clear(frame:Transform3D) -> bool:
	for side in [-5, 0, 5]:
		for along in range(-14, 60, 4):
			var p:Vector3 = frame * Vector3(side, 0, -along)
			if Vector2(p.x, p.z).length() > RADIUS - 8.0:
				return false
			if along >= 0 and along <= KICK_LENGTH:
				if height(p) > 0.01 or clearance(p) < 2.0:
					return false
			else:
				if height(p) > 0.01:
					return false
	return true

func _place_meadow_kickers(rng:RandomNumberGenerator):
	var placed := 0
	for _try in 80:
		if placed >= 2: break
		var r := rng.randf_range(56.0, 185.0)
		var a := rng.randf_range(0.0, TAU)
		var origin := Vector3(sin(a)*r, 0, cos(a)*r)
		var heading := rng.randf_range(0.0, TAU)
		var frame := Transform3D(Basis(Vector3.UP, heading), origin)
		if _kicker_clear(frame) and not _near_runout(origin, 14.0):
			_add_kicker(frame)
			placed += 1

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
		for side in [-1.0, 1.0]:
			for ang_deg in [24.0, 32.0, 40.0, 18.0, 48.0]:
				for radius in [44.0, 48.0, 38.0, 54.0]:
					var cand:Vector3 = base_dir.rotated(Vector3.UP, deg_to_rad(side * ang_deg)) * radius
					if _striker_spot_clear(cand):
						chosen = cand
						found = true
						break
				if found: break
			if found: break
		if not found:
			chosen = base_dir.rotated(Vector3.UP, 0.55) * 44.0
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

func _place_pads(procedural:bool, rng:RandomNumberGenerator):
	if not procedural:
		for i in 4:
			pads.append(Vector3(sin(PI/4+TAU*i/4+0.62)*20, 0, cos(PI/4+TAU*i/4+0.62)*20))
		for spot in [Vector3(10,0,-135),Vector3(38,0,-138),Vector3(64,0,-60),Vector3(74,0,18),Vector3(-90,0,-6),
				Vector3(-62,0,84),Vector3(-34,0,150),Vector3(66,0,148),Vector3(92,0,68),Vector3(-190,0,22)]:
			pads.append(spot)
		for i in KICKERS:
			var a := kicker_start + TAU*(i+0.55)/KICKERS
			pads.append(Vector3(sin(a), 0, cos(a)) * (RING + 13))
		for i in pads.size():
			pads[i].y = height(pads[i])
		return

	# 4 plaza pads.
	for i in 4:
		var a := PI/4 + TAU*i/4 + rng.randf_range(-0.15, 0.15)
		var p := Vector3(sin(a)*20.0, 0, cos(a)*20.0)
		if _pad_clear(p): pads.append(p)
	# 7 outer ring pads between kickers.
	for i in KICKERS:
		var a := kicker_start + TAU*(i+0.55)/KICKERS
		var p := Vector3(sin(a), 0, cos(a)) * (RING + 13)
		if _pad_clear(p): pads.append(p)
	# 10 meadow / stand-flank pads.
	var added := 0
	for _try in 160:
		if added >= 10: break
		var a := rng.randf_range(0.0, TAU)
		var r := rng.randf_range(58.0, 205.0)
		var p := Vector3(sin(a)*r, 0, cos(a)*r)
		if _pad_clear(p):
			pads.append(p)
			added += 1

func _pad_clear(p:Vector3) -> bool:
	if p.length() > RADIUS - 6.0 or height(p) > 0.01 or clearance(p) <= 3.0:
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

	# 3. Prize Chests (8): elevated wing/terrace spots off the ride line + open midway/ring clearings.
	var elevated_chests := [
		[BIG_TOP, Vector3(-56, 0, -24)],
		[BIG_WHEEL, Vector3(52, 0, -22)],
		[COASTER, Vector3(36, 0, -10)],
		[HELTER, Vector3(24, 0, 26)],
	]
	var chest_count := 0
	for entry in elevated_chests:
		var pos:Vector3 = stand_frames[entry[0]] * entry[1]
		if _station_spot_valid(pos, true):
			_add_station(STATION_CHEST, pos, stand_frames[entry[0]].basis.get_euler().y, chest_count)
			chest_count += 1
	_scatter_ground_stations(STATION_CHEST, maxi(4, 8 - chest_count), 50.0, 212.0, rng)

	# 4. High-Striker Shrines (6): elevated terrace spots + open ground.
	var elevated_shrines := [
		[BIG_TOP, Vector3(56, 0, -24)],
		[BIG_WHEEL, Vector3(-52, 0, -22)],
	]
	var shrine_count := 0
	for entry in elevated_shrines:
		var pos:Vector3 = stand_frames[entry[0]] * entry[1]
		if _station_spot_valid(pos, true):
			_add_station(STATION_SHRINE, pos, stand_frames[entry[0]].basis.get_euler().y, shrine_count)
			shrine_count += 1
	_scatter_ground_stations(STATION_SHRINE, maxi(4, 6 - shrine_count), 48.0, 200.0, rng)

	# 5. Rush Bells (3 risk shrines) in open combat areas.
	_scatter_ground_stations(STATION_RUSH_BELL, 3, 46.0, 175.0, rng)

	# 6. Sizzle Presses (3 spell tier-up stations) at accessible midway hubs.
	_scatter_ground_stations(STATION_SIZZLE_PRESS, 3, 42.0, 155.0, rng)

func _scatter_ground_stations(kind:int, count:int, min_r:float, max_r:float, rng:RandomNumberGenerator):
	var placed := 0
	var sector := TAU / maxi(1, count)
	var offset := rng.randf_range(0.0, TAU)
	for slot in count:
		for _try in 48:
			var a := offset + slot * sector + rng.randf_range(-sector * 0.42, sector * 0.42)
			var r := rng.randf_range(min_r, max_r)
			var p := Vector3(sin(a)*r, 0, cos(a)*r)
			if _station_spot_valid(p, false):
				_add_station(kind, p, atan2(-p.x, -p.z), placed)
				placed += 1
				break

func _add_station(kind:int, pos:Vector3, yaw:float, meta:int):
	var flat := Vector3(pos.x, height(pos), pos.z)
	stations.append({
		"id": stations.size(),
		"kind": kind,
		"pos": flat,
		"yaw": yaw,
		"meta": meta,
	})

func _station_spot_valid(p:Vector3, allow_elevated:bool) -> bool:
	var flat := Vector3(p.x, 0, p.z)
	if flat.length() > RADIUS - 14.0 or flat.length() < 26.0:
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
	for ride in rides:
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
	for ride in rides:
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
		steepest = maxf(steepest, (piece.high - piece.low) / (piece.half.y * 2.0))
	if rad_to_deg(atan(steepest)) >= 45.0:
		issues.append("ramp too steep: %.1f deg" % rad_to_deg(atan(steepest)))

	# Spawn area must be flat ground.
	for sp in [Vector3(-3,0,6), Vector3(0,0,6), Vector3(3,0,6)]:
		if height(sp) > 0.01:
			issues.append("spawn obstructed at %s" % sp)

	# Jump ramps must have clear approach and landing.
	for frame in jump_frames:
		for side in [-5, 0, 5]:
			for along in range(-14, 60, 4):
				if along >= 0 and along <= KICK_LENGTH: continue
				if height(frame * Vector3(side, 0, -along)) >= 0.01:
					issues.append("jump ramp obstructed at %s" % frame.origin.round())
					break

	# Ramp run-outs must be clear for at least 24m.
	for ride in rides:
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
		if Vector2(p.x, p.z).length() > RADIUS - 10.0:
			issues.append("station outside arena at %s" % p.round())
		var h := height(p)
		for dir in [Vector3(1.2,0,0), Vector3(-1.2,0,0), Vector3(0,0,1.2), Vector3(0,0,-1.2)]:
			if absf(height(p + dir) - h) > 0.08:
				issues.append("station on slope at %s" % p.round())
				break
	if counts.get(STATION_BOSS_BELL, 0) != 1:
		issues.append("expected 1 boss bell")
	if counts.get(STATION_RELIC, 0) != 3:
		issues.append("expected 3 relic chests")
	if counts.get(STATION_CHEST, 0) < 6:
		issues.append("too few prize chests: %d" % counts.get(STATION_CHEST, 0))
	if counts.get(STATION_SHRINE, 0) < 4:
		issues.append("too few shrines: %d" % counts.get(STATION_SHRINE, 0))
	if counts.get(STATION_RUSH_BELL, 0) < 2:
		issues.append("too few rush bells: %d" % counts.get(STATION_RUSH_BELL, 0))
	if counts.get(STATION_SIZZLE_PRESS, 0) < 2:
		issues.append("too few sizzle presses: %d" % counts.get(STATION_SIZZLE_PRESS, 0))

	return {"ok": issues.is_empty(), "issues": issues}

# Origin at the foot of each jump ramp, facing the lip along -z.
static func kicker_frames() -> Array[Transform3D]:
	return Grounds_default_kickers()

static func Grounds_default_kickers() -> Array[Transform3D]:
	var out:Array[Transform3D] = []
	for i in KICKERS:
		var angle := KICKER_START + TAU * i / KICKERS
		out.append(Transform3D(Basis(Vector3.UP, angle - PI/2), Vector3(sin(angle), 0, cos(angle)) * RING))
	for spot in [[Vector3(4,0,-58),PI],[Vector3(34,0,180),PI*0.5]]:
		out.append(Transform3D(Basis(Vector3.UP, spot[1]+PI), spot[0]))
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
	_add(FLAT,stand_frames[owner_stand]*Transform3D(Basis.IDENTITY,Vector3(x,0,z)),Vector2(half_x,half_z),y,y,stands[owner_stand].hue)

# edge: middle of the top edge. turn: quarter turns from +z toward +x.
func _ramp(owner_stand:int, edge:Vector2, turn:int, half:float, high:float, low:float, run:float):
	var basis := Basis(Vector3.UP,turn*PI/2)
	var top := Vector3(edge.x,0,edge.y)
	var frame := stand_frames[owner_stand]
	_add(RAMP,frame*Transform3D(basis,top+basis.z*run/2),Vector2(half,run/2),high,low,stands[owner_stand].hue)
	_ride(owner_stand,[top-basis.z*6+Vector3.UP*high,top+Vector3.UP*high,top+basis.z*run+Vector3.UP*low])

func _ride(owner_stand:int, points:Array):
	var out := PackedVector3Array()
	for p in points: out.append(stand_frames[owner_stand]*p)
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
