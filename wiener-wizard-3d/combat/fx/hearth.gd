extends MultiMeshInstance3D

# Burning ground drawn as one fire. Tongues stand on a grid in world space, so
# puddles that touch share them, and one swell of heat rolls through the whole
# pool. Flames are tallest well inside it and gutter out towards the rim.
# hearth.gdshader does the moving. This only works when a puddle catches or dies.
# Cosmetic only: every peer works it out from the puddles it can see.
const R = preload("../rules.gd")
const Kit = preload("kit.gd")
const Brush = preload("brush.gd")
const SURFACE = preload("hearth.gdshader")
const SPACING := 0.68 # Close enough that the feet of the flames always touch.
const CAPACITY := 2560 # Every field on fire, spread out, and some dying.
const SMOKES := 0.08 # Share of the flames that smoke, and where sparks begin.
const SPARKS := 0.89
const GUTTER := 0.33 # Matches hearth.gdshader.
const NEVER := 1.0e9

class Tongue:
	var slot:int
	var pos:Vector3
	var luck := 0.0 # Fixed random share that sets it apart from its neighbours.
	var born := 0.0
	var dies := NEVER
	var depth := 0.0 # Distance in from the rim of the pool.
	var claims := {} # Every burning puddle that covers it: depth and position.

var tongues := {} # Grid cell to tongue.
var beds := {} # Puddle ID to the footprint it burns on and the cells it feeds.
var flares := {} # Brief fires under a blast, by negative ID: expiry.
var next_flare := -1
var dying := [] # Cells going out, oldest first.
var smoking := {} # The few that also give off smoke or sparks.
var free := PackedInt32Array()
var clock := 0.0

func setup(kit):
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = kit.material(SURFACE)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = QuadMesh.new()
	multimesh.instance_count = CAPACITY
	multimesh.visible_instance_count = 0
	# The basis holds data, so the engine cannot work out the bounds.
	multimesh.custom_aabb = AABB(Vector3(-260,-5,-260),Vector3(520,80,520))

func sync(fields:Dictionary, patches:Dictionary, time:float):
	clock = time
	material_override.set_shader_parameter("clock",clock)
	for id in flares.keys():
		if flares[id]>clock: continue
		_douse(id,flares[id])
		flares.erase(id)
	for id in beds.keys():
		if id<0: continue
		var f = fields.get(id)
		if f==null or f.type!=R.INFERNO or not patches.has(id) or beds[id][0]!=Vector4(f.pos.x,f.pos.y,f.pos.z,f.radius): _douse(id,clock)
	for id in patches:
		var f = fields[id]
		if f.type==R.INFERNO and not beds.has(id): _kindle(id,f.pos,f.radius,patches[id].slope)
	while not dying.is_empty():
		var tongue = tongues.get(dying[0])
		# It may have caught again, or died and been replaced.
		if tongue!=null and tongue.claims.is_empty():
			if tongue.dies>clock: break
			_release(dying[0],tongue)
		dying.pop_front()

# A blast lights the floor for a moment. It joins any pool already burning there.
func flare(pos:Vector3, radius:float, slope:Basis, life:float):
	flares[next_flare] = clock+life
	_kindle(next_flare,pos,radius,slope)
	next_flare -= 1

func _kindle(id:int, pos:Vector3, radius:float, slope:Basis):
	var cells := []
	var reach:float = radius-0.2 # The painted shore is ragged.
	var storey := floori(pos.y/2.0) # A deck and the ground below it burn apart.
	for x in range(floori((pos.x-reach)/SPACING),ceili((pos.x+reach)/SPACING)+1):
		for z in range(floori((pos.z-reach)/SPACING),ceili((pos.z+reach)/SPACING)+1):
			var luck := fposmod(sin(x*12.9898+z*78.233)*43758.5453,1.0)
			var offset := Vector3((x+0.62*(luck-0.5))*SPACING-pos.x,0,(z+0.62*(fposmod(luck*7.3,1.0)-0.5))*SPACING-pos.z)
			var depth := reach-offset.length()
			if depth<=0: continue
			var cell := Vector3i(x,storey,z)
			var tongue:Tongue = tongues.get(cell)
			if tongue==null:
				tongue = _claim_slot()
				if tongue==null: break
				tongue.luck = luck
				tongue.born = clock
				tongues[cell] = tongue
				if luck<SMOKES or luck>SPARKS: smoking[cell] = tongue
			elif tongue.claims.is_empty():
				# Catch again from whatever height it had sunk to.
				tongue.born = clock-0.22*clampf((tongue.dies-clock)/GUTTER,0,1)
				tongue.dies = NEVER
				tongue.depth = 0.0
			cells.append(cell)
			tongue.claims[id] = [depth,pos+slope*offset]
			if depth>tongue.depth:
				tongue.depth = depth
				tongue.pos = tongue.claims[id][1]
			_write(tongue)
	beds[id] = [Vector4(pos.x,pos.y,pos.z,radius),cells]

func _douse(id:int, time:float):
	for cell in beds[id][1]:
		var tongue:Tongue = tongues[cell]
		tongue.claims.erase(id)
		if tongue.claims.is_empty():
			tongue.dies = time+GUTTER
			dying.append(cell)
		else:
			tongue.depth = 0.0
			for claim in tongue.claims.values():
				if claim[0]<=tongue.depth: continue
				tongue.depth = claim[0]
				tongue.pos = claim[1]
		_write(tongue)
	beds.erase(id)

func _claim_slot() -> Tongue:
	var tongue := Tongue.new()
	if not free.is_empty():
		tongue.slot = free[free.size()-1]
		free.resize(free.size()-1)
	elif multimesh.visible_instance_count<CAPACITY:
		tongue.slot = multimesh.visible_instance_count
		multimesh.visible_instance_count += 1
	else: return null
	return tongue

func _release(cell:Vector3i, tongue:Tongue):
	tongues.erase(cell)
	smoking.erase(cell)
	free.append(tongue.slot) # Its time has passed, so the shader gives it no size.
	if tongues.is_empty():
		free.clear()
		multimesh.visible_instance_count = 0

func _write(tongue:Tongue):
	var data := Basis(Vector3(tongue.luck,tongue.depth,tongue.born),Vector3(tongue.dies,0,0),Vector3.ZERO)
	multimesh.set_instance_transform(tongue.slot,Transform3D(data,tongue.pos))

# Thin smoke and sparks need blending, so they go with the other stamps.
func draw(brush, visible_at:Callable, range_sq:float):
	var eye:Vector3 = brush.eye
	for tongue:Tongue in smoking.values():
		var pos := tongue.pos
		if eye.distance_squared_to(pos)>=range_sq or not visible_at.call(pos,2.0): continue
		var level := clampf((tongue.dies-clock)/GUTTER,0,1)
		var luck := tongue.luck
		if luck<SMOKES:
			# Smoke erodes instead of fading. A faint sprite dithers into a screen door.
			var t := fposmod(clock*0.36+luck*53.0,1.0)
			var size := (0.9+1.3*t)*level
			brush._stamp(Brush.SMOKE,Kit.ASH,pos+Vector3(0.5*t,0.6+1.7*t,0),size,size,0.3+0.45*t,0.34,0.75,0,0.25+0.6*t)
		else:
			var t := fposmod(clock*0.8+luck*17.0,1.0)
			var size := 0.26*(1.0-t)*level
			brush._stamp(Brush.SPARK,R.FIRE,pos+Vector3(0.3*sin(t*5.0+luck*40.0),0.4+1.5*t,0),size,size*1.8,0,1,0.85)
