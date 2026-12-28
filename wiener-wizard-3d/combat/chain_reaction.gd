extends RefCounted

# Host-only. Collect at most one trigger per wizard per tick so an early
# generic kill cannot hide a later ignition in the same area attack.
const R = preload("rules.gd")
const B = preload("spellbook.gd")
const Tomes = preload("tomes.gd")
const TRAVEL := 9 # 150 ms at 60 Hz
const RECOVERY := 24
const SPLASH := -1
static var SPLASHED := R.Balance.rule("splash_damage")
static var FALLOFF := R.Balance.rule("splash_falloff")
var d
var triggers := {}
var splashes := {}
var ready := {}
var flights := []

func _init(director):
	d = director

func reset():
	ready.clear()
	triggers.clear()
	splashes.clear()
	flights.clear()

func forget(id:int):
	ready.erase(id)
	triggers.erase(id)
	splashes.erase(id)
	flights = flights.filter(func(f): return f.owner!=id)

func start(id:int,element:int,spell:int,point:Vector3,hit:float):
	if d.step<ready.get(id,0) or hit<=0: return
	var pending := splashes if element==SPLASH else triggers
	if pending.has(id): return
	var p = d.game.players.get(id)
	if not p: return
	var rank:int = p.build.stats.get("ChainReaction",0)
	if not rank: return
	var scale:float = d.size_for(id)
	pending[id] = {"owner":id,"element":element,"spell":spell,"damage":hit*SPLASHED,
		"point":point,"radius":3.2*scale,"range":Tomes.reach(rank,scale),
		"left":Tomes.jumps(rank),"visited":[point],"hit":{},"due":d.step}

func step():
	for i in range(flights.size()-1,-1,-1):
		var f = flights[i]
		if f.due>d.step: continue
		flights.remove_at(i)
		if not d.game.players.has(f.owner): continue
		_burst(f)
		f.damage *= FALLOFF
		if f.left>0: _launch(f)
	for id in triggers:
		var f = triggers[id]
		if _launch(f): ready[id] = d.step+RECOVERY
	# A lethal combo with nowhere to jump still earns the kill splash.
	for id in splashes:
		if d.step<ready.get(id,0): continue
		_burst(splashes[id])
		ready[id] = d.step+RECOVERY
	triggers.clear()
	splashes.clear()

func _prepared(e,element:int) -> bool:
	match element:
		R.FIRE: return e.oil>0 and e.wet<=0
		R.SHOCK: return e.wet>0
		R.SNOW: return e.ice>0 or e.cube>0
	return false

func _fresh(f,at:Vector3) -> bool:
	if at.distance_squared_to(f.point)>f.range*f.range: return false
	for old in f.visited:
		if at.distance_squared_to(old)<(f.radius+1.0)*(f.radius+1.0): return false
	return true

# Prefer a prepared enemy, breaking ties by ID. Bare fuel or brine can
# bridge an empty lane. Ordinary blood must never generate a whole chain.
func _launch(f) -> bool:
	var goal = null
	var best := INF
	for e in d._near(f.point,f.range):
		if e.hp<=0 or f.hit.has(e.id) or not _prepared(e,f.element) or not _fresh(f,e.pos): continue
		var gap:float = f.point.distance_squared_to(e.pos)
		if gap<best or (gap==best and e.id<goal.id):
			best = gap
			goal = e
	if not goal and f.element!=R.SNOW:
		for pool in d.ground.around(f.point,f.range):
			if pool.get("hostile",false) or not _fresh(f,pool.pos): continue
			if f.element==R.FIRE:
				if pool.type not in [R.GREASE,R.SYRUP] or pool.cold>d.game.elapsed: continue
			elif pool.type not in [R.WATER,R.ACID]: continue
			var gap:float = f.point.distance_squared_to(pool.pos)
			if gap<best:
				best = gap
				goal = pool
	if not goal: return false
	var a:Vector3 = f.point+Vector3.UP
	var b:Vector3 = goal.pos+Vector3.UP
	match f.element:
		R.SHOCK: d._vfx("arc",a,R.SHOCK,1.0,b)
		R.FIRE: d._vfx("ray",a,R.FIRE,0.9,b,B.FLAME_BEAM)
		R.SNOW:
			var side := a.direction_to(b).cross(Vector3.UP)
			for k in [-1,0,1]: d._vfx("ray",a,R.SNOW,0.35,b+side*k,B.FROST_PIERCE)
	f.point = goal.pos
	f.visited.append(goal.pos)
	f.left -= 1
	f.due = d.step+TRAVEL
	flights.append(f)
	return true

func _burst(f):
	d.culprit = f.owner
	var at:Vector3 = f.point
	var radius:float = f.radius
	var power:float = f.damage/24.0
	var style:int = B.SPELLS[f.spell].style if f.element==SPLASH else f.element
	if f.element==R.FIRE: d.ground.burn_area(at,radius,power)
	if f.element==R.SHOCK: d.ground.electrify(at,radius,1.0,R.JOLT*power)
	d._vfx("shard" if f.element==R.SNOW else "blast",at+Vector3.UP*0.65,style,radius)
	for e in d._near(at,radius):
		if e.hp<=0 or f.hit.has(e.id) or at.distance_squared_to(e.pos)>radius*radius: continue
		f.hit[e.id] = true
		match f.element:
			R.FIRE: d.scorch(e,power)
			R.SHOCK: d.jolt(e,1.0,R.JOLT*power,0.2)
			R.SNOW: d.thaw(e)
		# Retain kill credit without allowing a burst to start another one.
		d.blame = "Chain Reaction" if f.element==SPLASH else "spell combo"
		d._damage(e,f.damage,at,f.spell)
		d.blame = ""
