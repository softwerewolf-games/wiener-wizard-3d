extends RefCounted

# Liquids lie in small linked puddles. A splash pours several of them, and
# reactions travel between any two that touch. Host only: peers receive the
# finished puddles through the normal field snapshot.
const R = preload("rules.gd")
const Grounds = preload("res://arena/grounds.gd")
const BLOB = 1.95
const TILE = 4.0 # At least one full puddle, so touching pairs share a 3×3 block.
const CONTACT = 0.94 # Puddles have wavy edges. Require a visible overlap.
const HOP = 0.045 # Seconds for a charge to cross into the next puddle.
const CHARGE_TIME = 0.28
const PULSE = 0.1
static var SCALD := R.Balance.rule("wizard_burn")
static var VENOM := R.Balance.rule("wizard_poison")

# Share of a charge lost on entering a puddle, after mobile's field.rs.
# Mobile's blood is too thick to carry a spark past a cell or two. Ours never does.
const CHARGE_LOSS = {R.WATER:0.04,R.ACID:0.04}
# Drown fire and set molten cheese.
const WET = [R.WATER,R.ACID]
const STAINS = [R.BLOOD,R.CRUST,R.GAS]
const EDIBLE = [R.WATER,R.GREASE,R.SYRUP,R.BLOOD]

# What burns: seconds beside a fire before it catches, how long it lasts and
# how hot it gets. Order follows mobile's fuel values.
const FUEL = {
	R.GREASE: {"catch":0.16,"life":5.0,"hot":1.0},
	R.SYRUP: {"catch":0.4,"life":3.2,"hot":0.8},
	R.BLOOD: {"catch":1.0,"life":1.2,"hot":0.4},
}

# Blood a sausage costs, in bodies the size of a grunt.
const RAISE = 2.0
const RAISE_RANGE = 14.0

var d
var tiles := {}
var links := {}
var dirty := true
var stains := [] # Blood, crust and fumes, oldest first. May hold stale IDs.
var seeps := [] # Springs that keep a pool topped up.
var ails := {} # Statuses the ground has left on each wizard.

func _init(director):
	d = director

# Start over between waves.
func reset():
	dirty = true
	seeps.clear()
	ails.clear()

func seep(type:int,pos:Vector3,radius:float,life:float,power:float):
	if seeps.size()>=8: seeps.pop_front()
	seeps.append({"type":type,"pos":pos,"radius":radius,"life":life,"full":life,"tick":1.0,"power":power,"by":d.culprit})

# Pools spread to full size over the first three seconds.
func flow(dt:float):
	for s in seeps:
		s.life -= dt
		s.tick -= dt
		if s.tick>0: continue
		s.tick = 1.0
		d.culprit = s.by
		pour(s.type,s.pos,s.radius*clampf(0.55+(s.full-s.life)*0.15,0,1),s.power,2.5)
	seeps = seeps.filter(func(s): return s.life>0)

# Take a drink from the puddle under a point. Returns its type, or -1.
func drink(pos:Vector3,reach:float,amount:float) -> int:
	for f in around(pos,reach):
		if f.type in [R.ICE,R.CRUST]: continue
		var type:int = f.type
		f.life -= amount
		if f.life<=0: remove(f)
		return type
	return -1

# Blood dissolves in standing water. Ponds should answer here too.
func standing(pos:Vector3) -> bool:
	return around(pos,-0.2).any(func(f): return f.type==R.WATER and absf(f.pos.y-pos.y)<1.0)

# Blood from a spell or a fresh kill, at a point on the ground.
func bloody(pos:Vector3) -> bool:
	return around(pos,-0.2).any(func(f): return f.type==R.BLOOD and absf(f.pos.y-pos.y)<1.0)

# Blood for a sausage lies in the pools kills leave and in what spells pour.
# The puddle under a kill is the same blood as its pool, so it counts once.
func blood(pos:Vector3) -> float:
	var total:float = d.parade.spell_fx.gore.pooled(pos)
	for f in _poured(pos,d.parade.spell_fx.gore.DRINK): total += RAISE
	return total

func _poured(pos:Vector3,reach:float) -> Array:
	return around(pos,reach).filter(func(f): return f.type==R.BLOOD and f.has("poured") and d._flat(f.pos-pos).length()<=reach)

# The nearest pool with enough blood around it to raise a sausage, or null.
func bloodiest(pos:Vector3):
	var spots:Array = d.parade.spell_fx.gore.pools(pos,RAISE_RANGE)
	for f in _poured(pos,RAISE_RANGE): spots.append(f.pos)
	spots.sort_custom(func(a,b): return a.distance_squared_to(pos)<b.distance_squared_to(pos))
	for spot in spots: if blood(spot)>=RAISE: return spot
	return null

# Drink the ground dry around a point. Returns how much blood was there.
func drain(pos:Vector3) -> float:
	var total := blood(pos)
	for f in around(pos,d.parade.spell_fx.gore.DRINK):
		if f.type==R.BLOOD and d._flat(f.pos-pos).length()<=d.parade.spell_fx.gore.DRINK: remove(f)
	d.parade.spell_fx.drink(pos)
	return total

# Blood from a spell, which a sausage can drink like any other.
func shed(pos:Vector3,radius:float,life:float):
	var f = _drop(R.BLOOD,pos,radius,1.0,life)
	if f: f.poured = true

static func is_puddle(type:int) -> bool:
	return type<R.GROUND_TYPES and type not in [R.FIRE_WAVE,R.MARK]

# The oldest stain still on the ground.
func stain():
	while not stains.is_empty():
		var f = d.fields.get(stains.pop_front())
		if f!=null and f.type in STAINS: return f
	return null

func _tile(pos:Vector3) -> Vector2i:
	return Vector2i(floori(pos.x/TILE),floori(pos.z/TILE))

func _refresh():
	if not dirty: return
	dirty = false
	tiles.clear()
	links.clear()
	stains.clear()
	for f in d.fields.values():
		if is_puddle(f.type): _index(f)
		if f.type in STAINS: stains.append(f.id)

func _index(f):
	var tile := _tile(f.pos)
	if not tiles.has(tile): tiles[tile] = []
	tiles[tile].append(f)

# The director calls this for every new field.
func added(f):
	if f.type in STAINS: stains.append(f.id)
	if dirty or not is_puddle(f.type): return
	links.clear()
	_index(f)

# Every puddle whose edge comes within reach of a point.
func around(pos:Vector3,reach:float) -> Array:
	_refresh()
	var result := []
	if tiles.is_empty(): return result
	var spread := reach+BLOB
	var lo := _tile(Vector3(pos.x-spread,0,pos.z-spread))
	var hi := _tile(Vector3(pos.x+spread,0,pos.z+spread))
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			var bucket = tiles.get(Vector2i(x,z))
			if bucket==null: continue
			for f in bucket:
				var limit:float = reach+f.radius
				var dx:float = f.pos.x-pos.x
				var dz:float = f.pos.z-pos.z
				if dx*dx+dz*dz<=limit*limit: result.append(f)
	return result

# Neighbours hold until a puddle appears, moves or dries up.
func touching(f) -> Array:
	_refresh()
	if not links.has(f.id):
		var near := around(f.pos,f.full*CONTACT)
		near.erase(f)
		links[f.id] = near
	return links[f.id]

# Cover a disc with overlapping puddles, working inward from its rim.
func pour(type:int,pos:Vector3,radius:float,power:float,life:float):
	if type==R.WATER: d.deeds.water = maxf(d.deeds.get("water",0),PI*radius*radius)
	var size := minf(radius,clampf(radius*0.46,1.2,BLOB))
	var center = _drop(type,pos,size,power,life)
	if type==R.BLOOD and center: center.poured = true
	var ring := radius-size
	var turn := fposmod(pos.x*1.7+pos.z*2.3,TAU)
	while ring>size*0.6:
		var count := ceili(TAU*ring/(size*1.7))
		for i in count:
			_drop(type,pos+Vector3.RIGHT.rotated(Vector3.UP,turn+i*TAU/count)*ring,size,power,life)
		ring -= size*1.75
		turn += 1.1
	return center

# Only the host needs to distinguish enemy hazards from squad spells.
func _drop(type:int,pos:Vector3,radius:float,power:float,life:float,hostile:=false):
	# Coarse coordinates cost the eye nothing and pack smaller.
	pos = d._flat(pos).limit_length(Grounds.rim).snapped(Vector3.ONE*0.25)
	for f in around(pos,0):
		if d._flat(f.pos-pos).length()>0.62*maxf(radius,f.full): continue
		if f.type==type:
			# Friendly spells must never widen or prolong an enemy hazard.
			if f.get("hostile",false)!=hostile: continue
			# Topping up a puddle deepens it instead of stacking a second one.
			f.life = maxf(f.life,minf(f.life+life*0.35,life*2))
			f.power = maxf(f.power,power)
			f.full = maxf(f.full,radius)
			if d.culprit>=0: f.by = d.culprit
			return f
		if type==R.GAS or f.type==R.GAS: continue
		if type==R.BLOOD: return null # Dissolves into whatever is already there.
		if f.type in [R.BLOOD,R.CRUST]:
			if type==R.INFERNO and f.type==R.BLOOD: ignite(f,power)
			else: remove(f)
			continue
		if f.type==R.LAVA:
			if type==R.INFERNO: return f
			if type in WET:
				harden(f)
				return null
			continue # Fuel lands on top and catches at once.
		if type==R.LAVA:
			if FUEL.has(f.type): ignite(f,power)
			elif f.type==R.ICE: melt(f)
			elif f.type==R.INFERNO: remove(f)
			elif f.type in WET:
				f.life -= 3.0
				life *= 0.6
				if f.life<=0: remove(f)
			continue
		if type==R.INFERNO:
			if FUEL.has(f.type):
				ignite(f,power)
				return f
			if f.type in WET:
				boil(f,2.5)
				return null
			if f.type==R.ICE:
				melt(f)
				return null
			continue
		if f.type==R.ICE and type==R.WATER:
			f.life = maxf(f.life,7.0) # Freezes onto the sheet.
			return f
		if f.type==R.ICE or type==R.ICE: continue # Everything else lies on top.
		if f.type==R.INFERNO:
			remove(f)
			continue
		# Unlike liquids displace each other by depth.
		if f.life>life:
			f.life -= life
			return null
		life -= f.life
		remove(f)
		if life<=0.1: return null
	var field = d._make_field(type,pos,power,0.0,radius,life)
	if field and hostile: field.hostile = true
	return field

func remove(f):
	d.fields.erase(f.id)
	if dirty or not is_puddle(f.type): return
	var bucket = tiles.get(_tile(f.pos))
	if bucket==null or not f in bucket:
		dirty = true # The caller moved it, or replaced the whole field list.
		return
	links.clear()
	bucket.erase(f)

# Frosted fuel refuses to burn until it warms up again.
func ignite(f,power:float,hostile:=false) -> bool:
	if f.cold>d.game.elapsed: return false
	var fuel = FUEL[f.type]
	f.type = R.INFERNO
	if hostile: f.hostile = true
	if d.culprit>=0 or hostile: f.by = d.culprit
	f.power = maxf(f.power,power)
	f.hot = fuel.hot
	f.life = clampf(f.life,fuel.life*0.6,fuel.life)
	f.tick = 0.0
	f.beat = 0.0
	return true

# Water turns to ice and back in place, so its links stay as they were.
func freeze(f):
	f.type = R.ICE
	f.life = maxf(f.life,7.0)
	f.charge = 0.0
	f.warm = 0.0

func melt(f):
	f.type = R.WATER
	f.life = 4.0
	f.warm = 0.0

func harden(f):
	f.type = R.CRUST
	stains.append(f.id)
	f.life = 3.0

# Cold puts fires out, sets molten cheese, freezes water and keeps fuel from catching.
func chill_area(pos:Vector3,radius:float):
	for f in around(pos,radius):
		if absf(f.pos.y-pos.y)>radius+f.radius: continue
		match f.type:
			R.WATER,R.ICE: freeze(f)
			R.INFERNO: remove(f)
			R.LAVA: harden(f)
			_: if FUEL.has(f.type): f.cold = d.game.elapsed+4.0

# Both peers ask this while they move a wizard, so prediction slides too.
func slick(pos:Vector3) -> bool:
	return around(pos,-0.1).any(func(f): return f.type==R.ICE)

func boil(f,time:float):
	f.life -= time
	f.warm = 3.0 if f.type==R.ACID else 1.0 # Hot acid fumes.

# Called when a puddle runs out of time. Ice thaws first. Heated water counts
# as boiled away.
func dried(f):
	if f.type==R.ICE:
		melt(f)
		return
	if f.type==R.LAVA:
		harden(f)
		return
	if f.type==R.WATER and f.warm>0: d.record("boiled",ceili(PI*f.full*f.full))
	remove(f)

# Light every fuel puddle a flame touches and steam away some of the water.
func burn_area(pos:Vector3,radius:float,power:float) -> bool:
	var lit := false
	for f in around(pos,radius):
		if absf(f.pos.y-pos.y)>radius+f.radius: continue
		if FUEL.has(f.type):
			var blood:bool = f.type==R.BLOOD
			if ignite(f,power) and not blood: lit = true
		elif f.type in WET: boil(f,1.5)
		elif f.type==R.ICE: melt(f)
	return lit

# Fire creeps into linked fuel and slowly boils the water beside it.
func _creep(f,dt:float):
	f.beat -= dt
	if f.beat>0: return
	f.beat = PULSE
	for next in touching(f):
		if FUEL.has(next.type):
			next.warm += PULSE
			if next.warm>=FUEL[next.type].catch: ignite(next,f.power,f.get("hostile",false))
		elif next.type in WET: boil(next,PULSE)
		elif next.type==R.ICE:
			next.warm += PULSE
			if next.warm>=0.6: melt(next)

# Molten cheese lights fuel on contact and sets against anything wet.
func _smelt(f,dt:float):
	f.beat -= dt
	if f.beat>0: return
	f.beat = PULSE
	for next in touching(f):
		if next.type in WET or next.type==R.BLOOD:
			boil(next,0.4)
			f.life -= 0.25
		elif FUEL.has(next.type): ignite(next,f.power)
		elif next.type==R.ICE: melt(next)

# Acid eats neighbouring liquids and gives off poison, faster while live or hot.
func _corrode(f,dt:float):
	f.vent -= dt
	if f.vent>0: return
	f.vent = 0.5
	for next in touching(f):
		if next.type in EDIBLE:
			next.life -= 0.4
			f.life -= 0.12
	f.warm += 2.0 if f.charge>0 else 0.5
	if f.warm<2.5: return
	f.warm = 0.0
	_drop(R.GAS,f.pos,1.5,f.power,2.2,f.get("hostile",false))

# Flood a charge outward through connected puddles. Keep the strongest path
# into each one. A puddle that is already live ignores weaker charges.
func electrify(pos:Vector3,reach:float,volt:float,amp:float,linger:=0.0) -> int:
	var queue := []
	var best := {}
	for f in around(pos,reach):
		if CHARGE_LOSS.has(f.type):
			queue.append([f,volt,0])
			best[f.id] = volt
	var at := 0
	while at<queue.size():
		var link = queue[at]
		at += 1
		var f = link[0]
		var strength:float = link[1]
		if strength<best[f.id]: continue
		if f.charge>CHARGE_TIME*0.5 and f.volt*f.amp>=strength*amp*0.99: continue
		if f.charge<=0:
			f.fuse = link[2]*HOP
			f.beat = 0.0
		f.charge = CHARGE_TIME+linger
		f.volt = strength
		f.amp = amp
		f.spark = d.culprit
		for next in touching(f):
			if not CHARGE_LOSS.has(next.type): continue
			var left:float = strength-CHARGE_LOSS[next.type]
			if left<0.12 or left<=best.get(next.id,0.0): continue
			best[next.id] = left
			queue.append([next,left,link[2]+1])
	return best.size()

func step(f,dt:float):
	if f.charge>0:
		if f.fuse>0: f.fuse -= dt
		else:
			f.charge -= dt
			f.beat -= dt
			if f.beat<=0:
				f.beat = PULSE
				# Whoever sent the charge, not whoever poured the puddle.
				d.culprit = f.spark
				for e in _standing(f): d.jolt(e,f.volt,f.amp,PULSE*0.95)
				d.culprit = f.by
	elif f.type==R.INFERNO: _creep(f,dt)
	elif f.type==R.LAVA: _smelt(f,dt)
	if f.type==R.ACID: _corrode(f,dt)
	# Shrink away over the last moments.
	if f.life<0.8: f.radius = snappedf(f.full*(0.45+f.life*0.68),0.125)
	else: f.radius = f.full
	f.tick -= dt
	if f.tick>0: return
	f.tick = 0.32
	for e in _standing(f): _touch(f,e)

func _standing(f) -> Array:
	var result := []
	var limit:float = f.radius*f.radius
	var x:float = f.pos.x
	var z:float = f.pos.z
	for e in d._near(f.pos,f.radius):
		var dx:float = e.pos.x-x
		var dz:float = e.pos.z-z
		if dx*dx+dz*dz<=limit and e.hp>0: result.append(e)
	return result

func _touch(f,e):
	if e.burn>0 and FUEL.has(f.type):
		# Spilled blood has no owner, so it burns for whoever lit the body.
		if ignite(f,1.0) and d.culprit<0:
			f.by = e.burn_by
			d.culprit = f.by
	match f.type:
		R.GREASE: e.oil = 5.0
		R.SYRUP: e.goo = 1.5
		R.WATER:
			e.wet = maxf(e.wet,5.0)
			e.oil = 0.0
			e.burn = 0.0
			if e.ice>0: freeze(f) # A chilled body carries the cold in with it.
		R.ICE: e.slip = 0.7
		R.GAS:
			d.poison(e,1.0,R.GAS_POISON*f.power)
		R.ACID:
			d.poison(e,2.8,R.ACID_POISON*f.power)
			e.wet = maxf(e.wet,1.3)
		R.LAVA:
			e.wet = 0.0
			d.scorch(e,f.power*R.GROUND_BURN,0.0,6.0)
			d.statuses.hurt(e,d.culprit,R.LAVA_HEAT*f.power,R.LAVA_HEAT*f.power,R.FIRE,"fire")
		R.INFERNO:
			d.scorch(e,f.power*R.GROUND_BURN*f.hot)

func _ail(id:int) -> Dictionary:
	if not ails.has(id): ails[id] = {"burn":0.0,"wet":0.0,"toxic":0.0}
	return ails[id]

# Direct enemy hits and ground exposure share the same damage timers.
func afflict(id:int,key:String,time:float):
	var ail := _ail(id)
	ail[key] = maxf(ail[key],time)

# Keep water, ice and carried ignitions interactive for every wizard.
# Only enemy hazards inflict ailments. All electrical charges come from spells.
func expose(id:int,p):
	if p.hp<=0:
		ails.erase(id)
		p.ail = 0
		return
	var ail := _ail(id)
	for key in ail: ail[key] = maxf(0,ail[key]-PULSE)
	var icy := false
	if d._clearance(id)<=0.6:
		for f in around(p.position,0):
			if ail.burn>0 and FUEL.has(f.type): ignite(f,1.0)
			if f.type==R.ICE: icy = true
			if f.type==R.WATER:
				ail.wet = 3.5+p.build.stats.get("SoakDuration",0)/60.0
				ail.burn = 0.0
			if not f.get("hostile",false): continue
			match f.type:
				R.GAS: ail.toxic = maxf(ail.toxic,0.5)
				R.ACID:
					ail.toxic = 2.3
					ail.wet = maxf(ail.wet,1.3)
				R.INFERNO:
					# A soaking dries off before the fire can take hold.
					if ail.wet>0: ail.wet = maxf(0,ail.wet-0.5)
					else: ail.burn = maxf(ail.burn,2.2)
	if ail.burn>0:
		d.menace = {"cause":"burn"}
		d.game.scald(id,PULSE*SCALD)
	if ail.toxic>0:
		d.menace = {"cause":"poison"}
		d.game.scald(id,PULSE*VENOM)
	p.ail = int(ail.burn>0)|int(ail.wet>0)<<1|int(icy)<<4|int(ail.toxic>0)<<5
