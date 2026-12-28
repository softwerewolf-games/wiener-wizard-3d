extends MultiMeshInstance3D

# The coat of blood a fight leaves behind. Each peer paints its own from the
# deaths it sees. On the host these same pools feed Blood Sausage, so it drinks
# what players see. Peers dry theirs when the sausage shows up in a snapshot.
const Kit = preload("kit.gd")
const Grounds = preload("res://arena/grounds.gd")
const POOLS := 768
const DROPS := 768
const STREAKS := 256 # Lengths of trail behind wizards who slide through blood.
const LIFE := 150.0
const FADE := 4.0 # Matches gore.gdshader.
const LARGEST := 5.5
const CELL := 6.0 # At least the largest pool, so merges only search neighbours.
const LIFT := 0.028
const DRINK := 5.0 # A sausage empties every pool centred this close to it.
const BLOTS := 32 # Matches blots.gdshaderinc, and so does the life.
const BLOT_LIFE := 8.0
const TRAIL := 16.0 # Metres a soaked wizard smears before running dry.
const STREAK := 1.4

class Spot:
	var pos:Vector3
	var radius := 0.0
	var blood := 0.0 # In bodies the size of a grunt.
	var born := 0.0
	var ends := 0.0
	var start := 0.0 # Share of the radius it spreads from.
	var slope:Basis
	var cell:Vector2i
	# Streaks only. They run along slope.x and taper from the radius to the tip.
	var half := 0.0
	var tip := 0.0

# Blood a wizard carries out of a pool.
class Smear:
	var wet := 0.0 # Share of a full soaking.
	var at := Vector3.INF # Where the trail has got to, unless it is broken.
	var from:Vector3 # Start of the streak being drawn, and its width there.
	var width := 0.0
	var slot := -1

var spots:Array[Spot] = []
var cells := {}
var next_pool := 0
var next_drop := 0
var next_streak := 0
var smears := {} # by player
var clock := 0.0
var turn := 0.0
var water:ShaderMaterial # Whatever draws standing water also draws the blots.
var blots := PackedVector4Array() # x, z, size, birth, oldest first
var eaten := [] # Bodies the host said were eaten: position and expiry.

func setup(kit, surface:ShaderMaterial):
	water = surface
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = kit.material(preload("gore.gdshader"))
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = PlaneMesh.new()
	multimesh.instance_count = (POOLS+DROPS+STREAKS)*2
	# Unused slots expired long ago, so they draw nothing.
	multimesh.custom_aabb = AABB(Vector3(-260,-5,-260),Vector3(520,80,520))
	for i in POOLS+DROPS+STREAKS:
		spots.append(Spot.new())
		_write(i)

# A new stage starts clean.
func reset():
	for i in spots.size():
		if spots[i].ends<=clock: continue
		spots[i] = Spot.new()
		_write(i)
	cells.clear()
	smears.clear()
	eaten.clear()
	blots.clear()
	_cloud()

func advance(time:float):
	clock = time
	material_override.set_shader_parameter("clock",clock)
	if not blots.is_empty() and blots[0].w<clock-BLOT_LIFE:
		blots.remove_at(0)
		_cloud()

func wet(spot:Spot) -> bool:
	return spot.ends>clock

func _write(i:int):
	var s := spots[i]
	var basis := Basis(s.slope.x*(s.radius+s.half),Vector3(s.born,s.ends,s.start),s.slope.z*s.radius)
	for fill in 2:
		multimesh.set_instance_transform(i*2+fill,Transform3D(basis,s.pos+Vector3.UP*(LIFT+0.012*fill)))
		multimesh.set_instance_custom_data(i*2+fill,Color(1-fill,s.half,s.radius,s.tip))

func _cell(pos:Vector3) -> Vector2i:
	return Vector2i(floori(pos.x/CELL),floori(pos.z/CELL))

# Largest size up to radius that neither hangs over an edge nor cuts into a step.
func _fit(pos:Vector3, slope:Basis, radius:float, terrain:Callable) -> float:
	while radius>0.9:
		var flat := true
		for i in 8:
			var out := (slope.x*cos(i*PI/4)+slope.z*sin(i*PI/4))*radius
			if absf(terrain.call(pos+out)-pos.y-out.y)>0.12:
				flat = false
				break
		if flat: return radius
		radius *= 0.7
	return radius

func _place(i:int, pos:Vector3, slope:Basis, radius:float):
	var s := spots[i]
	s.pos = pos
	s.slope = slope
	s.radius = radius
	s.born = clock
	s.ends = clock+LIFE
	s.start = 0.25
	_write(i)

func _pool(pos:Vector3) -> int:
	var at := _cell(pos)
	for x in range(at.x-1,at.x+2):
		for z in range(at.y-1,at.y+2):
			for i in cells.get(Vector2i(x,z),[]):
				var s := spots[i]
				if s.ends<=clock+FADE or absf(s.pos.y-pos.y)>1.0: continue
				if s.pos.distance_to(pos)<s.radius*0.75: return i
	return -1

func _near(at:Vector3, reach:float) -> Array[Spot]:
	var found:Array[Spot] = []
	var lo := _cell(at-Vector3(reach,0,reach))
	var hi := _cell(at+Vector3(reach,0,reach))
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			for i in cells.get(Vector2i(x,z),[]):
				var s := spots[i]
				if s.blood>0 and s.ends>clock+FADE and Vector2(s.pos.x-at.x,s.pos.z-at.z).length()<=reach: found.append(s)
	return found

# Middles of the pools within reach.
func pools(at:Vector3, reach:float) -> Array:
	return _near(at,reach).map(func(s): return s.pos)

func pooled(at:Vector3) -> float:
	var total := 0.0
	for s in _near(at,DRINK): total += s.blood
	return total

# Dry up everything a sausage drinks. Returns where the blood came from.
func drink(at:Vector3) -> Array:
	var from := []
	for i in spots.size():
		var s := spots[i]
		if s.ends<=clock+FADE or Vector2(s.pos.x-at.x,s.pos.z-at.z).length()>DRINK: continue
		if i>=POOLS+DROPS:
			_retire(i)
			continue
		from.append([s.pos,s.radius])
		# Draw in from the size on screen.
		s.start = _shown(s)/0.05
		s.radius = 0.05
		s.blood = 0.0
		s.born = clock
		s.ends = clock+FADE+1.0
		_write(i)
	return from

func _shown(s:Spot) -> float:
	return s.radius*lerpf(s.start,1.0,1.0-pow(1.0-clampf((clock-s.born)/0.9,0,1),3))

# Blood in standing water spreads as a cloud and clears. The water stays water.
func _blot(at:Vector3, size:float):
	if blots.size()==BLOTS: blots.remove_at(0)
	blots.append(Vector4(at.x,at.z,size,clock))
	_cloud()

func _cloud():
	water.set_shader_parameter("blot_count",blots.size())
	if blots.is_empty(): return
	var padded := blots.duplicate()
	padded.resize(BLOTS)
	water.set_shader_parameter("blots",padded)

# The next body to vanish here was eaten and leaves nothing.
func spare(at:Vector3):
	eaten.append([at,clock+0.6])

func _spared(at:Vector3) -> bool:
	eaten = eaten.filter(func(row): return row[1]>clock)
	for i in eaten.size():
		if Vector2(eaten[i][0].x-at.x,eaten[i][0].z-at.z).length()>1.5: continue
		eaten.remove_at(i)
		return true
	return false

# standing says whether a point lies in standing water.
func spill(at:Vector3, size:float, terrain:Callable, standing:Callable):
	if _spared(at): return
	var pos := Vector3(at.x,terrain.call(at),at.z)
	var slope := Grounds.tilt(pos,terrain)
	var radius := 1.9*size
	turn += 2.4
	var i := _pool(pos)
	if standing.call(pos): _blot(pos,1.5*size)
	elif i>=0:
		# More blood spreads the pool that is already there.
		var s := spots[i]
		# Carry on from the size on screen, even if it is still spreading.
		var before := _shown(s)
		var room := _fit(s.pos,s.slope,minf(LARGEST,sqrt(s.radius*s.radius+radius*radius*0.7)),terrain)
		s.radius = maxf(s.radius,room)
		s.blood += size*size
		s.start = before/s.radius
		s.born = clock
		s.ends = clock+LIFE
		_write(i)
	else:
		i = next_pool
		next_pool = (next_pool+1)%POOLS
		var s := spots[i]
		if cells.has(s.cell): cells[s.cell].erase(i)
		_place(i,pos,slope,_fit(pos,slope,radius,terrain))
		s.blood = size*size
		s.cell = _cell(pos)
		if not cells.has(s.cell): cells[s.cell] = []
		cells[s.cell].append(i)
		_retire((next_pool+24)%POOLS)
	# Loose splashes around the body tie separate pools together.
	for j in 3:
		var reach := size*(2.0+1.1*absf(sin(turn*1.7+j*2.1)))
		var spot := pos+Vector3.RIGHT.rotated(Vector3.UP,turn+j*2.1)*reach
		spot.y = terrain.call(spot)
		if absf(spot.y-pos.y)>reach*0.9 or standing.call(spot): continue
		var lean := Grounds.tilt(spot,terrain)
		_place(POOLS+next_drop,spot,lean,_fit(spot,lean,size*(0.45+0.5*absf(sin(turn+j*4.3))),terrain))
		next_drop = (next_drop+1)%DROPS
		_retire(POOLS+(next_drop+48)%DROPS)

func _soaked(at:Vector3) -> bool:
	var home := _cell(at)
	for x in range(home.x-1,home.x+2):
		for z in range(home.y-1,home.y+2):
			for i in cells.get(Vector2i(x,z),[]):
				var s := spots[i]
				if s.ends<=clock+FADE or absf(s.pos.y-at.y)>1.0: continue
				if Vector2(s.pos.x-at.x,s.pos.z-at.z).length()<_shown(s)*0.8: return true
	return false

# Sliding through blood drags it along. The trail is only paint, so it feeds
# nobody. poured says whether a point lies in blood from a spell.
func drag(id:int, at:Vector3, sliding:bool, dt:float, terrain:Callable, standing:Callable, poured:Callable):
	var m:Smear = smears.get(id)
	if not sliding:
		if m==null: return
		# A hop keeps some blood on the robe. A walk soon loses it.
		m.wet -= dt/1.5
		m.at = Vector3.INF
		m.slot = -1
		if m.wet<=0: smears.erase(id)
		return
	if m==null:
		m = Smear.new()
		smears[id] = m
	var begin := m.at if m.at.is_finite() else at
	var gone := Vector2(at.x-begin.x,at.z-begin.z).length()
	if gone>8.0: # Moved, not slid.
		begin = at
		m.slot = -1
		m.at = at
	# Slow frames must not step over a pool or cut a corner off a hill.
	var steps := maxi(1,ceili(gone))
	for i in range(1,steps+1):
		var pos := begin.lerp(at,float(i)/steps)
		var floor_y:float = terrain.call(pos)
		if absf(floor_y-pos.y)>1.0:
			m.at = Vector3.INF
			m.slot = -1
			continue
		pos.y = floor_y
		_wipe(m,pos,terrain,standing,poured)

func _wipe(m:Smear, pos:Vector3, terrain:Callable, standing:Callable, poured:Callable):
	if standing.call(pos): m.wet = 0.0 # Rinsed off.
	elif _soaked(pos) or poured.call(pos): m.wet = 1.0
	elif m.wet>0 and m.at.is_finite():
		var step := Vector2(pos.x-m.at.x,pos.z-m.at.z).length()
		if step<0.05: return
		if m.slot<0:
			m.slot = POOLS+DROPS+next_streak
			next_streak = (next_streak+1)%STREAKS
			_retire(POOLS+DROPS+(next_streak+16)%STREAKS)
			m.from = m.at
			m.width = _width(m.wet)
		m.wet -= step/TRAIL
		_streak(m,pos,terrain)
		m.at = pos
		if Vector2(pos.x-m.from.x,pos.z-m.from.z).length()>=STREAK: m.slot = -1
		return
	# Inside a pool the trail does not show, so it starts from the last point there.
	m.at = pos
	m.slot = -1

func _width(share:float) -> float:
	return lerpf(0.2,0.62,sqrt(clampf(share,0,1)))

func _streak(m:Smear, to:Vector3, terrain:Callable):
	var s := spots[m.slot]
	var run := to-m.from
	var length := Vector2(run.x,run.z).length()
	if length<0.01: return
	var along := run/length
	var middle := (m.from+to)*0.5
	# Rest on a brow rather than cut through it.
	var crest:float = terrain.call(middle)
	if absf(crest-middle.y)<0.3: middle.y = maxf(middle.y,crest)
	var lean := Grounds.tilt(middle,terrain)
	s.slope = Basis(along,Vector3.UP,lean.z*along.x-lean.x*along.z)
	s.pos = middle
	s.half = length*0.5
	s.radius = m.width
	s.tip = _width(m.wet)
	s.start = 1.0
	s.born = clock
	s.ends = clock+LIFE
	_write(m.slot)

# Let the oldest dry up before its slot is needed again.
func _retire(i:int):
	var s := spots[i]
	if s.ends<=clock+FADE: return
	s.ends = clock+FADE
	_write(i)
