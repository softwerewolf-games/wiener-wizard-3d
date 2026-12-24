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

# Share of a charge lost on entering a puddle, after mobile's field.rs.
const CHARGE_LOSS = {R.WATER:0.04}

var d
var tiles := {}
var links := {}
var dirty := true

func _init(director):
	d = director

static func is_puddle(type:int) -> bool:
	return type<R.GROUND_TYPES and type!=R.FIRE_WAVE

func _tile(pos:Vector3) -> Vector2i:
	return Vector2i(floori(pos.x/TILE),floori(pos.z/TILE))

func _refresh():
	if not dirty: return
	dirty = false
	tiles.clear()
	links.clear()
	for f in d.fields.values():
		if is_puddle(f.type): _index(f)

func _index(f):
	var tile := _tile(f.pos)
	if not tiles.has(tile): tiles[tile] = []
	tiles[tile].append(f)

# The director calls this for every new field.
func added(f):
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
	var ring := radius-size
	var turn := fposmod(pos.x*1.7+pos.z*2.3,TAU)
	while ring>size*0.6:
		var count := ceili(TAU*ring/(size*1.7))
		for i in count:
			_drop(type,pos+Vector3.RIGHT.rotated(Vector3.UP,turn+i*TAU/count)*ring,size,power,life)
		ring -= size*1.75
		turn += 1.1
	return center

func _drop(type:int,pos:Vector3,radius:float,power:float,life:float):
	# Coarse coordinates cost the eye nothing and pack smaller.
	pos = d._flat(pos).limit_length(Grounds.RIM).snapped(Vector3.ONE*0.25)
	for f in around(pos,0):
		if d._flat(f.pos-pos).length()>0.62*maxf(radius,f.full): continue
		if f.type==type:
			# Topping up a puddle deepens it instead of stacking a second one.
			f.life = maxf(f.life,minf(f.life+life*0.35,life*2))
			f.power = maxf(f.power,power)
			f.full = maxf(f.full,radius)
			return f
		if type==R.GAS or f.type==R.GAS: continue
		if type==R.INFERNO:
			if f.type==R.WATER:
				f.life -= 2.5
				return null
			continue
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
	return d._make_field(type,pos,power,0.0,radius,life)

func remove(f):
	d.fields.erase(f.id)
	if dirty or not is_puddle(f.type): return
	var bucket = tiles.get(_tile(f.pos))
	if bucket==null or not f in bucket:
		dirty = true # The caller moved it, or replaced the whole field list.
		return
	links.clear()
	bucket.erase(f)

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
				for e in _standing(f): d.jolt(e,f.volt,f.amp,PULSE*0.95)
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
	match f.type:
		R.GREASE: e.oil = 3.0
		R.WATER:
			e.wet = maxf(e.wet,5.0)
			e.oil = 0.0
			e.burn = 0.0
		R.GAS:
			e.toxic = 2.8
			e.venom = 9*f.power
		R.INFERNO:
			e.burn = 2.25
			e.heat = 16*f.power

# Ground hurts every wizard alike, whoever poured it. Jumping clears it.
func expose(id:int,p):
	if p.hp<=0 or d._clearance(id)>0.6: return
	var volt := 0.0
	for f in around(p.position,0):
		if f.charge>0 and f.fuse<=0: volt = maxf(volt,f.volt)
	if volt>0: d.game.scald(id,4.0*volt)
