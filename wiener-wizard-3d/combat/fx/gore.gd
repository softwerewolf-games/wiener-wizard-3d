extends MultiMeshInstance3D

# The coat of blood a fight leaves behind. Each peer paints its own from the
# deaths it sees. On the host these same pools feed Blood Sausage, so it drinks
# what players see. Peers dry theirs when the sausage shows up in a snapshot.
const Kit = preload("kit.gd")
const Grounds = preload("res://arena/grounds.gd")
const POOLS := 768
const DROPS := 768
const LIFE := 150.0
const FADE := 4.0 # Matches gore.gdshader.
const LARGEST := 5.5
const CELL := 6.0 # At least the largest pool, so merges only search neighbours.
const LIFT := 0.028
const DRINK := 5.0 # A sausage empties every pool centred this close to it.
const BLOTS := 32 # Matches blots.gdshaderinc, and so does the life.
const BLOT_LIFE := 8.0

class Spot:
	var pos:Vector3
	var radius := 0.0
	var blood := 0.0 # In bodies the size of a grunt.
	var born := 0.0
	var ends := 0.0
	var start := 0.0 # Share of the radius it spreads from.
	var slope:Basis
	var cell:Vector2i

var spots:Array[Spot] = []
var cells := {}
var next_pool := 0
var next_drop := 0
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
	multimesh.instance_count = (POOLS+DROPS)*2
	# Unused slots expired long ago, so they draw nothing.
	multimesh.custom_aabb = AABB(Vector3(-260,-5,-260),Vector3(520,80,520))
	for i in POOLS+DROPS:
		spots.append(Spot.new())
		_write(i)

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
	var basis := Basis(s.slope.x*s.radius,Vector3(s.born,s.ends,s.start),s.slope.z*s.radius)
	for fill in 2:
		multimesh.set_instance_transform(i*2+fill,Transform3D(basis,s.pos+Vector3.UP*(LIFT+0.012*fill)))
		multimesh.set_instance_custom_data(i*2+fill,Color(1-fill,0,0,0))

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

# Let the oldest dry up before its slot is needed again.
func _retire(i:int):
	var s := spots[i]
	if s.ends<=clock+FADE: return
	s.ends = clock+FADE
	_write(i)
