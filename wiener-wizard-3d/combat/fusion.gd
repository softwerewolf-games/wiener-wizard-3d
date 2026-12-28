extends RefCounted

# Fused master spells. The first three prime an area and set it off a moment
# later, then jump to another crowd. The other three send out moving parts,
# which are ordinary constructs marked as fused so clients draw them as is.
const Build = preload("build.gd")
const B = preload("spellbook.gd")
const R = preload("rules.gd")
const OBJECT = 32
enum { TRIPLE, MONSOON, PLATTER, SAUSAGE, CANDY, DYNAMO }
# Numbers from balance/masters.csv, in the order above.
const NAMES = ["triple_fried","mustard_monsoon","shatter_platter","frankensausage","rotten_candy","dijon_dynamo"]
static var SECONDS := B.Balance.column("masters",NAMES,"cooldown")
static var DAMAGE := B.Balance.column("masters",NAMES,"damage")
static var EXTRA := B.Balance.column("masters",NAMES,"extra_damage",true)
static var FINISH := B.Balance.column("masters",NAMES,"finish_damage",true)
const FUSE = 0.3
const LAST = 2 # Chains stop after this many jumps.
const PRIME = 3.5
const BLAST = 4.6
const LEAP = 18.0
const MAX_REACTIONS = 64
const MAX_SAUSAGES = 12
const MAX_CANDIES = 16
const MAX_RINGS = 12
var d
var reactions := []
var longest := 0

func _init(director):
	d = director

static func cooldown(recipe:int,haste:float) -> float:
	return maxf(0.75,SECONDS[recipe]/haste)

func _stats(id:int) -> Dictionary:
	var p = d.game.players.get(id)
	return p.build.stats if p else {}

func _parts(spell:int,id:=-1) -> Array:
	return d.fields.values().filter(func(f): return f.type==OBJECT+spell and f.has("fused") and (id<0 or f.owner==id))

# Removing a master also stops its pending chain and any persistent summons.
func cancel(id:int,recipe:int):
	reactions = reactions.filter(func(r): return r.owner!=id or r.recipe!=recipe)
	for spell in Build.RECIPES[recipe].slice(1):
		for f in _parts(spell,id): d.fields.erase(f.id)
	if recipe==CANDY:
		for e in d.enemies.values():
			if e.candy>=0 and e.sweet[0]==id:
				e.candy = -1
				e.erase("sweet")

func _part(spell:int,id:int,pos:Vector3,power:float,radius:float,life:float):
	var f = d._make_field(OBJECT+spell,pos.limit_length(d.Grounds.RIM),power,0,radius,life)
	if not f: return null
	f.fused = true
	f.owner = id
	f.age = 0.0
	f.gen = 0
	return f

func cast(id:int,p,recipe:int,at:Vector3,power:float) -> bool:
	match recipe:
		SAUSAGE:
			if not _parts(B.TORNADO,id).is_empty(): return false
			var reach:Vector3 = d._flat(at-p.position).limit_length(22)
			var f = _part(B.TORNADO,id,p.position+reach,power,6.0,5.0*(1+_stats(id).get("Duration",0)*0.01))
			if not f: return false
			f.tick = 0.5
			f.fuel = 2
		CANDY: return _toss(id,p.position,at,power,0)
		DYNAMO:
			if _parts(B.ONION_RING,id).any(func(f): return f.gen==0): return false
			var goals := [at]
			for e in spread(at,2,25,6): goals.append(e.pos)
			while goals.size()<3: goals.append(at+Vector3.RIGHT.rotated(Vector3.UP,goals.size()*TAU/3)*9)
			for i in 3: _ring(id,p.position,goals[i],power,0,0.6+i*0.2,i)
		_: _queue(recipe,at,0,id,power,false,0.0)
	return true

func _queue(recipe:int,at:Vector3,gen:int,id:int,power:float,set_off:bool,wait:float):
	if reactions.size()>=MAX_REACTIONS: return
	reactions.append({"recipe":recipe,"pos":at,"gen":gen,"owner":id,"power":power,"set_off":set_off,"wait":wait})

func flow(dt:float):
	if reactions.is_empty(): return
	var now := reactions
	reactions = []
	var budget := 8
	d.arsenal.tier = 5
	for r in now:
		r.wait -= dt
		if r.wait>0 or budget<=0:
			reactions.append(r)
			continue
		budget -= 1
		d.culprit = r.owner
		if r.recipe==CANDY: _pop(r)
		elif r.set_off: _set_off(r)
		else: _prime(r)
	d.arsenal.tier = 1

func _reach(at:Vector3,radius:float) -> Array:
	return d._near(at,radius+2).filter(func(e): return e.hp>0 and d._flat(e.pos-at).length()<radius+R.SIZE[e.type]*0.5)

# Nearest living enemies, kept apart so a chain visits separate crowds.
func spread(at:Vector3,count:int,reach:float,skip:float,gap:=6.0,favour:=Callable()) -> Array:
	var ranked := []
	for e in d.enemies.values():
		if e.hp<=0: continue
		var far:float = d._flat(e.pos-at).length()
		if far<=skip or far>=reach: continue
		ranked.append([far-(1000.0 if favour.is_valid() and favour.call(e) else 0.0),e])
	ranked.sort_custom(func(a,b): return a[0]<b[0])
	var chosen := []
	for row in ranked:
		if chosen.any(func(e): return e.pos.distance_to(row[1].pos)<gap): continue
		chosen.append(row[1])
		if chosen.size()==count: break
	return chosen

func _note(gen:int,at:Vector3,title:String):
	longest = maxi(longest,gen+1)
	d.events.append(["combo",title if gen==0 else "CHAIN x%d!" % (gen+1),at])

func _prime(r):
	var first:int = Build.RECIPES[r.recipe][1]
	var liquid:int = [R.GREASE,R.WATER,R.ICE][r.recipe]
	var extent:float = d.size_for(r.owner)
	d.ground.pour(liquid,r.pos,PRIME*extent,r.power,4.0)
	d._vfx("blast",r.pos,B.SPELLS[first].style,PRIME*extent,Vector3.ZERO,first)
	for e in _reach(r.pos,4.0*extent):
		match r.recipe:
			TRIPLE:
				e.oil = maxf(e.oil,3.0)
				e.wet = 0.0
			MONSOON:
				e.wet = maxf(e.wet,3.0)
				e.burn = 0.0
			PLATTER: d.encase(e)
	r.set_off = true
	r.wait = FUSE
	reactions.append(r)

func _set_off(r):
	var second:int = Build.RECIPES[r.recipe][2]
	var player = d.game.players.get(r.owner)
	var stats := _stats(r.owner)
	var amp:float = d.amps(stats,r.power)
	var hit:float = DAMAGE[r.recipe]*r.power
	var killed := false
	var blocks := 0
	var extent:float = d.size_for(r.owner)
	var radius := BLAST*extent
	if r.recipe==TRIPLE: d.ground.burn_area(r.pos,radius,r.power)
	if r.recipe==MONSOON: d.ground.electrify(r.pos,2.9*extent,1.0,amp,stats.get("ChargeLinger",0)*0.2)
	d._vfx("blast",r.pos,B.SPELLS[second].style,radius,Vector3.ZERO,second)
	for e in _reach(r.pos,radius):
		var blow := hit
		match r.recipe:
			TRIPLE: d.scorch(e,r.power,d.burn_bonus(player),3.0)
			MONSOON:
				blow += stats.get("ChargeDamage",0)*r.power
				d.jolt(e,1.0,amp,1.0)
			PLATTER:
				# A few blocks throw shards. More would only repeat the same hits.
				if e.cube>0 or e.ice>0:
					if blocks<4: d._shatter(e.pos,r.power,e.cube>0,extent)
					blocks += 1
					blow = blow*(R.FROZEN if e.cube>0 else R.CHILLED)+stats.get("ShatterDamage",0)*r.power
					d.thaw(e)
		d.blame = Build.RECIPES[r.recipe][0]
		d._damage(e,blow,r.pos,second,r.owner)
		d.blame = ""
		killed = killed or e.hp<=0
	_note(r.gen,r.pos,Build.RECIPES[r.recipe][0].to_upper()+"!")
	if r.gen>=LAST or (not killed and r.recipe!=MONSOON): return
	var storm:bool = r.recipe==MONSOON
	for e in spread(r.pos,2 if storm else 1,LEAP*extent,radius,radius*2,_ready.bind(r.recipe)):
		if storm: _trail(r.pos,e.pos,r.power,amp)
		else: d._vfx("ray",r.pos+Vector3.UP,B.SPELLS[second].style,1.0,d._center(e),second)
		_queue(r.recipe,e.pos,r.gen+1,r.owner,r.power,false,FUSE)

func _ready(e,recipe:int) -> bool:
	match recipe:
		TRIPLE: return e.oil>0 or e.burn>0
		MONSOON: return e.wet>0 or e.shock>0
	return e.ice>0 or e.cube>0 or e.wet>0

# A live stream of brine joins one burst to the next.
func _trail(from:Vector3,to:Vector3,power:float,amp:float):
	var steps := ceili(from.distance_to(to)/2.6)
	if d.fields.size()<d.MAX_FIELDS*3/4:
		for i in range(1,steps): d.ground._drop(R.WATER,from.lerp(to,float(i)/steps),1.6,power,3.0)
	d.ground.electrify(from.lerp(to,0.5),1.0,0.9,amp)
	d._vfx("arc",from+Vector3.UP,R.SHOCK,1.0,to+Vector3.UP)

func step(f,dt:float):
	var p = d.game.players.get(f.owner)
	if not p or p.hp<=0:
		d.fields.erase(f.id)
		return
	f.age += dt
	match f.type-OBJECT:
		B.TORNADO: _grind(f,dt)
		B.NECROMANCY: _bite(f,dt)
		B.STICKY_BOUNCE: _roll(f,dt)
		B.ONION_RING: _relay(f,p,dt)

func _grind(f,dt:float):
	var extent:float = d.size_for(f.owner)
	for e in d.enemies.values():
		if e.hp<=0 or e.type>=R.BILL: continue
		var span:Vector3 = d._flat(f.pos-e.pos)
		if span.length()<9*extent: e.push = span.normalized()*minf(span.length()*3,16)
	f.tick -= dt
	if f.tick>0: return
	f.tick = 0.5
	d.arsenal._area(d,f.owner,B.TORNADO,f.pos+Vector3.UP,4.2,f.power,DAMAGE[SAUSAGE])
	# Blood under the blades becomes more sausages, one for each body's worth.
	if _parts(B.NECROMANCY).size()>=MAX_SAUSAGES or f.fuel+d.ground.blood(f.pos)<1: return
	var link = _part(B.NECROMANCY,f.owner,f.pos,f.power,3.0,2.7)
	if not link: return
	# Peers dry their pools when a sausage appears, so drink on every launch.
	f.fuel = minf(4,f.fuel+d.ground.drain(f.pos))-1
	link.bites = 3
	link.mark = -1
	_note(0,f.pos,"FRANKENSAUSAGE!")

func _bite(f,dt:float):
	f.tick -= dt
	f.beat -= dt
	var target = d.enemies.get(f.mark)
	if f.beat<=0 or not target or target.hp<=0:
		f.beat = 0.3
		target = d._target(f.pos+Vector3.UP,30.0)
		f.mark = target.id if target else -1
	if target:
		f.pos = f.pos.move_toward(target.pos,dt*(18 if f.age<0.3 else 11))
		f.pos.y = d._height(f.pos)
		if f.tick<=0 and f.pos.distance_to(target.pos)<1.2+R.SIZE[target.type]*0.6:
			d.arsenal._area(d,f.owner,B.NECROMANCY,target.pos+Vector3.UP,2.1,f.power,EXTRA[SAUSAGE])
			f.bites -= 1
			f.tick = 0.37
	if f.bites>0 and f.life>dt: return
	d.arsenal._area(d,f.owner,B.NECROMANCY,f.pos+Vector3.UP,3.4,f.power,FINISH[SAUSAGE])
	d.ground.shed(f.pos,1.9,12.0)
	d.fields.erase(f.id)

func _toss(id:int,from:Vector3,to:Vector3,power:float,gen:int) -> bool:
	if _parts(B.STICKY_BOUNCE).size()>=MAX_CANDIES: return false
	var f = _part(B.STICKY_BOUNCE,id,from,power,1.0 if gen else 1.7,4.0)
	if not f: return false
	f.gen = gen
	f.hops = 3 if gen else 5
	f.dir = d._flat(to-from).normalized()
	if f.dir==Vector3.ZERO: f.dir = Vector3.FORWARD
	return true

func _roll(f,dt:float):
	f.pos += f.dir*dt*(20+3*f.gen)
	if d._flat(f.pos).length()>d.Grounds.RIM:
		f.pos = d._flat(f.pos).limit_length(d.Grounds.RIM)
		f.dir = f.dir.bounce(-f.pos.normalized())
	f.pos.y = d._height(f.pos)
	f.tick -= dt
	if f.tick>0: return
	var victim = null
	var best := INF
	var extent:float = d.size_for(f.owner)
	for e in d._near(f.pos,f.radius*extent+3):
		var gap:float = d._flat(e.pos-f.pos).length()
		if e.hp>0 and gap<f.radius*extent+R.SIZE[e.type]*0.6 and gap<best:
			best = gap
			victim = e
	if not victim: return
	var at:Vector3 = victim.pos
	var radius:float = (f.radius+1.7)*extent
	for e in _reach(at,radius):
		e.goo = maxf(e.goo,3.0)
		d.poison(e,5.0,f.power*R.POISON*(1+_stats(f.owner).get("AcidPotency",0)*0.01))
		if e.candy<0 or f.gen<e.candy:
			e.candy = f.gen
			e.sweet = [f.owner,f.power]
		d.blame = Build.RECIPES[CANDY][0]
		d._damage(e,DAMAGE[CANDY]*f.power,at,B.ACID_SPRAY,f.owner)
		d.blame = ""
	d.ground.pour(R.ACID,at,f.radius*extent,f.power,3.0)
	d._vfx("blast",at,R.GAS,radius,Vector3.ZERO,B.STICKY_BOUNCE)
	f.hops -= 1
	f.tick = 0.13
	if f.hops<=0:
		d.fields.erase(f.id)
		return
	var next := spread(at,1,25,radius)
	f.dir = d._flat(next[0].pos-f.pos).normalized() if next else f.dir.rotated(Vector3.UP,PI/2)

# Coated enemies pop into smaller candies when they fall.
func died(e):
	if e.candy<0 or e.candy>=LAST or e.toxic<=0: return
	_queue(CANDY,e.pos,e.candy+1,e.sweet[0],e.sweet[1],true,FUSE)

func _pop(r):
	d._vfx("blast",r.pos,R.GAS,3.4,Vector3.ZERO,B.ROT_BOMB)
	d.ground._drop(R.GAS,r.pos,1.6,r.power,2.0)
	_note(r.gen,r.pos,"")
	for e in spread(r.pos,2,28,1.7): _toss(r.owner,r.pos,e.pos,r.power,r.gen)

func _ring(id:int,from:Vector3,to:Vector3,power:float,gen:int,orbit:float,slot:int):
	if _parts(B.ONION_RING).size()>=MAX_RINGS: return
	var f = _part(B.ONION_RING,id,from,power,6.0 if gen==0 else 4.8,5.0)
	if not f: return
	f.gen = gen
	f.orbit = orbit
	f.slot = slot
	f.source = f.pos
	f.goal = d._flat(to).limit_length(d.Grounds.RIM)
	f.pulses = 0

# Rings circle the wizard, fly out, trade lightning and burst.
func _relay(f,p,_dt:float):
	const FLIGHT = 0.33
	var landed:float = f.age-f.orbit-FLIGHT
	if f.age<=f.orbit:
		f.pos = p.position+Vector3.RIGHT.rotated(Vector3.UP,f.age*6+f.slot*TAU/3)*4
		f.source = f.pos
	elif landed<0: f.pos = d._flat(f.source).lerp(f.goal,1+landed/FLIGHT)
	else: f.pos = f.goal
	f.pos.y = d._height(f.pos)
	if landed<0: return
	if f.pulses<4 and landed>=f.pulses*0.4:
		f.pulses += 1
		var from:Vector3 = f.source
		var best := INF
		for other in _parts(B.ONION_RING):
			var gap:float = other.pos.distance_to(f.pos)
			if other.age>=other.orbit+FLIGHT and gap>3.4 and gap<best:
				best = gap
				from = other.pos
		_link(f,from)
	if landed<1.4: return
	d.arsenal._area(d,f.owner,B.ONION_RING,f.pos+Vector3.UP,3.7,f.power,DAMAGE[DYNAMO])
	d.fields.erase(f.id)
	_note(f.gen,f.pos,"DIJON DYNAMO!")
	if f.gen>=LAST: return
	var next := spread(f.pos,1,24*d.size_for(f.owner),5)
	if next: _ring(f.owner,f.pos,next[0].pos,f.power,f.gen+1,0.0,f.slot)

func _link(f,from:Vector3):
	var extent:float = d.size_for(f.owner)
	d._vfx("arc",from+Vector3.UP,R.SHOCK,1.0,f.pos+Vector3.UP)
	var reach := from.distance_to(f.pos)
	for e in d.enemies.values():
		if e.hp<=0: continue
		var close := Geometry3D.get_closest_point_to_segment(e.pos,from,f.pos)
		if d._flat(e.pos-close).length()<1.7*extent+R.SIZE[e.type]*0.4: d.arsenal._hit(d,f.owner,B.STORM_RANGED,e,from,f.power,EXTRA[DYNAMO])
	var amp:float = d.amps(_stats(f.owner),f.power)
	for i in range(1,4): d.ground.electrify(from.lerp(f.pos,i/3.0),0.8*extent,1.0,amp)
	if reach<0.1: d.ground.electrify(f.pos,0.8*extent,1.0,amp)
