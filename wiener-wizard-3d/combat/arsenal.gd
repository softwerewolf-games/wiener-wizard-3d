extends RefCounted

# Only the host runs these spells. Persistent objects use the field stride
# and an ID offset. Renderers receive the spell ID independently of damage.
const B = preload("spellbook.gd")
const R = preload("rules.gd")
const OBJECT = 32
const Tomes = preload("tomes.gd")
const SWEEP_BACK := 16.0 # Roller Skates: how much of the last stretch a swing or pulse covers.
static var GLANCE := R.Balance.rule("skate_pass") # Damage to bodies passed along that stretch.
static var SHARD := R.Balance.rule("shard_power")
static var SECOND_SHOT := R.Balance.rule("second_shot_book")
static var GUTTER_GAIN := R.Balance.rule("gutter_gain")
static var ROLLER_POWER := R.Balance.rule("roller_power")
static var KILL_POWER := R.Balance.rule("kill_power")
static var KILL_POWER_TOP := R.Balance.rule("kill_power_tier_5")
static var FERMENT_POWER := R.Balance.rule("ferment_power")
const CREW_SOLO := 16
const CREW_SQUAD := 8
var tier := 1 # Of whichever spell is acting right now.
var top:bool:
	get: return tier>=5
var ripeness := 0.0 # How long the Ferment being thrown has brewed, 0 to 1.
var last_hit := {}
var fermented := {}
var retaliation := {}
var trails := {} # Where each wizard last swung or pulsed each spell, and when.
var carry := Vector3.ZERO # Ground speed of the wizard casting right now.
func forget(id:int):
	last_hit.erase(id)
	fermented.erase(id)
	retaliation.erase(id)
	trails.erase(id)

func on_hurt(d,id:int,p):
	last_hit[id] = d.kills
	if p.hp<=0 or not p.build.held.any(func(slot): return slot.x==B.BACKSPLASH): return
	if d.game.elapsed<retaliation.get(id,0.0): return
	for slot in p.build.held:
		if slot.x==B.BACKSPLASH: tier = maxi(tier,slot.y)
	retaliation[id] = d.game.elapsed+B.cooldown(B.BACKSPLASH,p.haste*(1+B.TIER_SPEED*(tier-1)))
	var power:float = d.cast_power(id,p,tier)
	var count := 16 if top else 8
	for i in count:
		var dir := Vector3.FORWARD.rotated(Vector3.UP,i*TAU/count)
		var shot = d._shoot(R.GREASE,p.position+Vector3.UP,dir*15+Vector3.DOWN*3,power,id)
		# Keep the classic grease contact path, including its flammable field.
		if shot: shot.visual = B.BACKSPLASH
	tier = 1

func _hit(d,id:int,spell:int,e,from:Vector3,power:float,base:float):
	var school = B.SPELLS[spell].schools[0]
	var damage := power*base
	var player = d.game.players.get(id)
	var stats = player.build.stats if player else {}
	# Read the setup before the finisher consumes it.
	var reaction := -1
	if stats.has("ChainReaction"):
		if spell in B.SHATTERS and (e.ice>0 or e.cube>0): reaction = R.SNOW
		elif school=="Storm" and e.wet>0: reaction = R.SHOCK
		elif school=="Flame" and e.oil>0 and e.wet<=0: reaction = R.FIRE
	damage = d.crack(e,damage,power,spell,player)
	if spell==B.FROST_AURA and top and (e.cube>0 or e.cold>1.5):
		damage += B.TOP_DAMAGE[spell]*(2 if e.cube>0 else 1)*power
		d._shatter(e.pos,power,e.cube>0,d.size_for(id))
		reaction = R.SNOW
		d.thaw(e)
	match school:
		"Flame":
			d.scorch(e,power,d.burn_bonus(player))
		"Frost":
			d.chill(e,1.1 if B.SPELLS[spell].kind=="Aura" else (2.4 if spell==B.FROST_CONTROL else 1.9),stats)
		"Storm":
			var amp:float = d.amps(stats,power)
			d.jolt(e,1.0,amp,d.Ground.CHARGE_TIME*0.9)
			d.ground.electrify(e.pos,0.5,1.0,amp,stats.get("ChargeLinger",0)*0.2)
		"Sticky":
			e.goo = maxf(e.goo,4.0)
			if spell==B.FRYER: e.oil = maxf(e.oil,4.0)
			if top and spell in [B.FRYER,B.STICKY_BOUNCE]: e.stuck = maxf(e.stuck,0.35 if spell==B.FRYER else 1.0)
		"Tide":
			e.burn = 0.0
			e.oil = 0.0
			e.wet = 5.0+stats.get("SoakDuration",0)/60.0
		"Rot":
			e.toxic = 3.0
			e.venom = power*R.POISON*(1+stats.get("AcidPotency",0)*0.01)
			if spell==B.ROT_AURA and top: e.venom *= 2
			e.toxic_by = id
		"Gristle":
			if spell in [B.GRISTLE_AURA,B.GRISTLE_ON_HIT,B.GRISTLE_SWEEP]:
				var double:bool = top and player and (spell==B.GRISTLE_ON_HIT or (spell==B.GRISTLE_AURA and player.hp*2<player.max_hp))
				d.heal(id,2 if double else 1,true,B.SPELLS[spell].title)
	if spell in [B.KINETIC_TRAP,B.FLAME_TRAP,B.STICKY_TRAP,B.STICKY_CONTROL]:
		e.stuck = 2.5 if spell==B.STICKY_CONTROL else 1.3
	if reaction>=0: d.chains.start(id,reaction,spell,e.pos,damage)
	d._damage(e,damage,from,spell,id)
	if spell==B.STICKY_THRUST: e.push *= -8 if top else -4
	if spell==B.SKEWER and top: e.push *= 3
	if spell==B.CLEAVE: e.push *= 3

func _within(d,e,at:Vector3,radius:float) -> bool:
	return e.hp>0 and d._center(e).distance_to(at)<=radius+R.SIZE[e.type]*0.5

func _area(d,id:int,spell:int,at:Vector3,radius:float,power:float,base:float) -> int:
	radius *= d.size_for(id)
	if B.SPELLS[spell].schools[0]=="Flame" and d.ground.burn_area(at,radius,power):
		d.chains.start(id,R.FIRE,spell,at,base*power)
	if B.SPELLS[spell].schools[0]=="Frost": d.ground.chill_area(at,radius)
	if B.SPELLS[spell].schools[0]=="Storm":
		var owner = d.game.players.get(id)
		d.ground.electrify(at,radius*0.5,1.0,d.amps(owner.build.stats if owner else {},power))
	d._vfx("blast",at,B.SPELLS[spell].style,radius,Vector3.ZERO,spell)
	var hits := 0
	for e in d.enemies.values():
		if not _within(d,e,at,radius): continue
		_hit(d,id,spell,e,at,power,base)
		hits += 1
	return hits

# Start of the stretch covered since this spell last fired. Without the tome,
# or after a pause, that is wherever the wizard stands now.
func _trail(d,id:int,p,spell:int,origin:Vector3) -> Vector3:
	if d.loyalty.active or not p.build.tomes.ranks.has(Tomes.SPEED): return origin
	var mine:Dictionary = trails.get_or_add(id,{})
	var last = mine.get(spell)
	mine[spell] = [origin,d.game.elapsed]
	if last==null or d.game.elapsed-last[1]>1.2: return origin
	return origin+(last[0]-origin).limit_length(SWEEP_BACK)

# Hit whoever was passed too quickly for the swing at the end of the stretch.
func _passed(d,id:int,spell:int,from:Vector3,to:Vector3,radius:float,power:float,base:float,skip:Callable):
	var gap := from.distance_to(to)
	if gap<2.0: return
	for e in d.enemies.values():
		if e.hp<=0 or skip.call(e): continue
		var near := Geometry3D.get_closest_point_to_segment(d._center(e),from,to)
		if _within(d,e,near,radius): _hit(d,id,spell,e,near,power*GLANCE,base)
	var steps := mini(3,ceili(gap/(radius*1.6)))
	for i in range(1,steps): d._vfx("blast",to.lerp(from,float(i)/steps),B.SPELLS[spell].style,radius,Vector3.ZERO,spell)

# Extra Staff. Extra hands stop at a limit, so a crowded crew never costs a teammate room.
func hands(d,id:int,p) -> int:
	var extra := Tomes.staff(p.build.tomes.ranks.get(Tomes.STAFF,0))
	if not extra: return 0
	var crew := 0
	for f in d.fields.values():
		if f.type>=OBJECT and f.get("owner",-1)==id and not f.has("fused") and B.SPELLS[f.type-OBJECT].kind in ["Summon","Deployable"]: crew += 1
	return clampi((CREW_SOLO if d.game.players.size()==1 else CREW_SQUAD)-crew-1,0,extra)

func _hustle(p) -> float:
	var rank:int = p.build.tomes.ranks.get(Tomes.STAFF,0)
	return maxf(1.0,p.haste)*(1+0.01*Tomes.HUSTLE[rank]) if rank else 1.0

func _line(d,id:int,spell:int,origin:Vector3,dir:Vector3,power:float):
	var kind = B.SPELLS[spell].kind
	var reach:float = B.REACH[spell]
	if top:
		if kind=="Beam": reach *= 1.5
		if spell==B.SKEWER: reach *= 2
	var extent:float = d.size_for(id)
	reach *= extent
	var end := origin+dir*reach
	var style = B.SPELLS[spell].style
	var caster = d.game.players.get(id)
	var source:Vector3 = caster.wand_tip() if caster is Node3D else origin
	if kind=="Sweep":
		# Show every direction the loop below hits.
		if top and spell==B.CLEAVE: d._vfx("spin",origin,style,reach,end,spell)
		else:
			d._vfx("sweep",origin,style,reach,end,spell)
			if tier>=2: d._vfx("sweep",origin,style,reach,origin-dir*reach,spell)
	else:
		d._vfx("ray",source,style,extent,end,spell)
	if kind=="Beam":
		# Beams work on whatever lies under them.
		var step := reach/8.0
		for i in range(1,9):
			var spot := origin+dir*step*i
			spot.y = d._height(spot)
			if spell==B.FLAME_BEAM: d.ground.burn_area(spot,0.8*extent,power)
			elif i==8: d.ground.electrify(spot,extent,1.0,d.amps(caster.build.stats if caster else {},power))
	if spell==B.FLAME_SWEEP and top:
		for i in range(-2,3):
			d.ground.pour(R.INFERNO,origin+d._flat(dir).normalized().rotated(Vector3.UP,i*0.5)*reach*0.7,1.2*extent,power,2.5)
	for e in d.enemies.values():
		if e.hp<=0: continue
		var center:Vector3 = d._center(e)
		if kind=="Sweep":
			var facing := dir.dot(origin.direction_to(center))
			# From tier 2 a second swing covers the back. A top Cleave goes all the way round.
			if tier>=2: facing = absf(facing)
			if center.distance_to(origin)>reach or (facing<0.45 and not (top and spell==B.CLEAVE)): continue
		elif center.distance_to(Geometry3D.get_closest_point_to_segment(center,origin,end))>0.7*extent+R.SIZE[e.type]*0.6:
			continue
		if spell==B.FROST_SWEEP: d.ground.chill_area(center,extent)
		if spell in [B.FLAME_SWEEP,B.FLAME_BEAM]: d.ground.burn_area(center,extent,power)
		_hit(d,id,spell,e,origin,power,B.DAMAGE[spell])
		if top and spell==B.FROST_SWEEP and dir.dot(origin.direction_to(center))>0.8: _hit(d,id,spell,e,origin,power,B.DAMAGE[spell])
		if top and spell==B.GRISTLE_SWEEP and e.hp<=0: d.ground.shed(e.pos,1.9,12.0)

func _launch(d,id:int,spell:int,origin:Vector3,dir:Vector3,power:float,ignore:=-1) -> bool:
	var shot = d._shoot(B.SPELLS[spell].style,origin,dir*(d.SHOT_SPEED+maxf(0.0,carry.dot(dir))),power,id)
	if not shot: return false
	shot.spell = spell
	shot.width = 0.3*d.size_for(id)
	shot.hit = {}
	shot.secondary = ignore>=0
	if spell==B.FERMENT: shot.ripe = ripeness
	if ignore>=0: shot.hit[ignore] = true
	if spell==B.DISCUS: shot.life = 1.4
	return true

func cast(d,id:int,p,spell:int,origin:Vector3,dir:Vector3,target,power:float,point=null) -> bool:
	var entry = B.SPELLS[spell]
	var now:float = d.game.elapsed
	var extent:float = d.size_for(id)
	var at:Vector3 = d._center(target) if target else (point if point!=null else origin+dir*6)
	match entry.kind:
		"Thorns": return false # Triggered by actual damage, even between casts.
		"Sweep","Thrust":
			var from := _trail(d,id,p,spell,origin) if entry.kind=="Sweep" else origin
			_line(d,id,spell,origin,dir,power)
			var reach:float = B.REACH[spell]*extent
			_passed(d,id,spell,from,origin,reach*0.8,power,B.DAMAGE[spell],func(e): return d._center(e).distance_to(origin)<=reach)
		"Aura":
			var from := _trail(d,id,p,spell,origin)
			_area(d,id,spell,origin,B.REACH[spell],power,B.DAMAGE[spell])
			_passed(d,id,spell,from,origin,B.REACH[spell]*extent,power,B.DAMAGE[spell],func(e): return _within(d,e,origin,B.REACH[spell]*extent))
		"Control","Strike":
			if spell==B.FROST_CONTROL:
				# Look before casting. A refused cast is tried again every tick.
				if not d.enemies.values().any(func(e): return _within(d,e,origin,B.REACH[spell]*extent)): return false
				_area(d,id,spell,origin,B.REACH[spell],power,B.DAMAGE[spell])
				if top: d.ground.pour(R.ICE,p.position,5.0*extent,power,5.0)
				return true
			if not target and point==null: return false
			var start:Vector3 = origin if spell==B.STICKY_CONTROL else at+Vector3.UP*12
			d._vfx("ray",start,entry.style,1.5,at,spell)
			_area(d,id,spell,at,B.REACH[spell]*(1.4 if top and spell in [B.STICKY_CONTROL,B.FROST_STRIKE] else 1.0),power,B.DAMAGE[spell])
			if top:
				match spell:
					B.KINETIC_STRIKE:
						for side in [-1,1]:
							var beside:Vector3 = at+d._flat(dir).normalized()*9*side
							d._vfx("ray",beside+Vector3.UP*12,entry.style,1.5,beside,spell)
							_area(d,id,spell,beside,B.REACH[spell],power,B.DAMAGE[spell])
					B.FROST_STRIKE: d.ground.pour(R.ICE,at,4.5*extent,power,5.0)
					B.STORM_STRIKE:
						for e in d.enemies.values():
							if e.hp<=0 or e.wet<=0: continue
							d.chains.start(id,R.SHOCK,spell,e.pos,B.TOP_DAMAGE[spell]*power)
							d._damage(e,B.TOP_DAMAGE[spell]*power,e.pos,spell,id)
							d.jolt(e,1.0,d.amps(p.build.stats,power),0.25)
		"Trail","Pour":
			if spell==B.SQUEEZE_BOTTLE:
				var behind:Vector3 = p.position-d._flat(dir).normalized()*1.3
				var spread := (1.7+0.15*tier)*extent
				d.ground.pour(R.SYRUP,behind,spread,power,4.2)
				d._vfx("pour",origin,entry.style,spread,behind,spell)
			else:
				var spread := (4.4 if top else 2.7+0.2*tier)*extent
				d.ground.pour(R.LAVA,at,spread,power,4.5+0.5*tier)
				d._vfx("pour",origin,entry.style,spread,at,spell)
		"Orbit","Beam","Trap","Summon","Deployable","Drift":
			var mine:Array = d.fields.values().filter(func(f): return f.type==OBJECT+spell and f.owner==id and not f.has("fused"))
			var room:int = {"Summon":2 if top else 1,"Deployable":3,"Trap":4}.get(entry.kind,1)
			if spell==B.NECROMANCY: room = mini(5,1+tier)
			var extra := hands(d,id,p) if entry.kind in ["Summon","Deployable"] else 0
			room += extra
			if mine.size()>=room and entry.kind in ["Orbit","Summon"]: return false
			if entry.kind=="Orbit":
				return _cast_rings(d,id,p,power,tier,[])
			# One cast calls the whole shift. Every sausage still needs blood.
			for k in 1+extra:
				if mine.size()>=room:
					if entry.kind=="Summon": break
					d.fields.erase(mine.pop_front().id) # The oldest device makes room.
				var pos:Vector3 = p.position
				if spell==B.NECROMANCY:
					var pool = d.ground.bloodiest(pos)
					if pool==null: return k>0
					pos = pool
					d.ground.drain(pos)
				elif entry.kind=="Deployable" or spell==B.GRISTLE_TANK:
					var side := ceili(k*0.5)*(1 if k%2 else -1)
					pos = d._flat(pos+dir.rotated(Vector3.UP,side*0.8)*3).limit_length(d.Grounds.rim)
				elif entry.kind=="Drift": pos = d._flat(at).limit_length(d.Grounds.rim)
				# Traps and the pulsing devices fill their reach. The rest ignore the size.
				var size:float = B.REACH[spell] if entry.kind=="Trap" or spell in [B.FLAME_DEPLOYABLE,B.FROST_DEPLOYABLE] else 4.0
				var obj = d._make_field(OBJECT+spell,pos,power,0,size,B.duration(spell,tier))
				if not obj: return k>0
				if entry.kind=="Summon": d.record("raised")
				obj.life *= 1+p.build.stats.get("Duration",0)*0.01
				obj.owner = id
				obj.dir = dir
				obj.cargo = -1
				obj.stock = 0.0
				obj.lit = false
				# Allies of one kind take turns around the wizard.
				obj.post = 0
				while mine.any(func(f): return f.post==obj.post): obj.post += 1
				mine.append(obj)
		"Volley":
			var count := 16 if top else 4+tier
			var half := minf(0.6,0.07*(count-1))
			for i in count: _launch(d,id,spell,origin,dir.rotated(Vector3.UP,lerpf(-half,half,i/(count-1.0))),power)
		_:
			match spell:
				B.DOUBLE_SHOT:
					# Offset the muzzles, keeping both shots on the same aim point.
					var side := dir.cross(Vector3.UP).normalized()*0.48
					var left := _launch(d,id,spell,origin-side,(origin-side).direction_to(at),power)
					var right := _launch(d,id,spell,origin+side,(origin+side).direction_to(at),power)
					if top: _launch(d,id,spell,origin,dir,power)
					if d.twin: _launch(d,id,spell,origin,dir.rotated(Vector3.UP,0.16),power*SECOND_SHOT)
					return left or right
				B.ROLLER:
					var speed:float = d._flat(p.velocity).length()
					if speed<0.1: return false
					power *= 1+speed*ROLLER_POWER
				# A top tier streak counts the whole run and survives a hit.
				B.KILL_STREAK: power *= 1+(mini(200,d.kills)*KILL_POWER_TOP if top else mini(40,d.kills-last_hit.get(id,0))*KILL_POWER)
				B.BLOOD_PRICE:
					if (p.hp<=5 and not _free(p)) or not target: return false
				B.FERMENT:
					var age:float = now-fermented.get(id,0.0)
					if age<2 or not target or origin.distance_to(at)>14: return false
					power *= 1+minf(age,10)*FERMENT_POWER
					ripeness = minf(age,10)*0.1
			if not _launch(d,id,spell,origin,dir,power): return false
			if spell==B.FERMENT and top and ripeness>=1:
				for i in [-2,-1,1,2]: _launch(d,id,spell,origin,dir.rotated(Vector3.UP,i*0.25),power)
			if spell==B.ROLLER and top and target:
				var other = d._target(origin,d.TARGET_RANGE,{target.id:true})
				if other: _launch(d,id,spell,origin,origin.direction_to(d._center(other)),power)
			if spell==B.BLOOD_PRICE and not _free(p): p.hp -= 4
			if spell==B.FERMENT: fermented[id] = now
			if d.twin and spell!=B.BLOOD_PRICE:
				_launch(d,id,spell,origin,dir.rotated(Vector3.UP,0.16),power*SECOND_SHOT)
	return true

# Blood Price is free at the top tier while badly hurt.
func _free(p) -> bool:
	return top and p.hp*2<p.max_hp

func redirect(d,s,dt:float):
	_scoop(d,s,dt)
	var p = d.game.players.get(s.caster)
	if not p:
		s.life = 0.0
		return
	if s.life>1.0:
		s.vel = s.vel.rotated(Vector3.UP,dt*1.15)
	else:
		var home:Vector3 = p.position+Vector3.UP
		# Catch up even with a wizard who is surfing away.
		s.vel = s.pos.direction_to(home)*(36+d._flat(p.velocity).length())
		if s.pos.distance_to(home)<0.8: s.life = 0.0

# The croissant wets itself in one puddle and trails it across dry ground.
func _scoop(d,s,dt:float):
	if s.pos.y-d._height(s.pos)>2.2: return
	var type:int = d.ground.drink(s.pos,0,0.3) if s.get("stock",0.0)<3 else -1
	if type>=0:
		if type!=s.get("cargo",-1): s.stock = 0.0
		s.cargo = type
		s.stock = s.get("stock",0.0)+0.5
	elif s.get("stock",0.0)>0:
		s.beat = s.get("beat",0.0)-dt
		if s.beat>0: return
		s.beat = 0.06
		s.stock -= 0.5
		d.ground.pour(s.cargo,s.pos,1.2*d.size_for(s.caster),s.power,2.5)

# Return true when the shot has finished. Hits use the director's swept test.
func contact(d,s,victim) -> bool:
	var spell:int = s.spell
	var entry = B.SPELLS[spell]
	var pos:Vector3 = s.pos
	var id:int = s.caster
	var extent:float = d.size_for(id)
	if spell==B.BUSTED_KEG:
		d.ground.pour(R.WATER,pos,3.6*extent,s.power,3.0)
		d.ground.seep(R.WATER,pos,(5.0+0.3*tier)*extent,60.0 if top else 6.0+2*tier,s.power)
		d._vfx("blast",pos,R.WATER,5.5*extent,Vector3.ZERO,spell)
		return true
	if entry.kind=="Explosive" or spell in [B.KILL_STREAK,B.BLOOD_PRICE,B.FERMENT]:
		var count := _area(d,id,spell,pos,B.REACH[spell],s.power,B.DAMAGE[spell])
		match spell:
			B.FLAME_BOMB:
				# Lay grease and light the middle, so the rest catches from there.
				d.ground.pour(R.GREASE,pos,3.5*extent,s.power,4.0)
				d.ground.burn_area(pos,1.2*extent,s.power)
				if top:
					for i in 3:
						var site:Vector3 = pos+Vector3.RIGHT.rotated(Vector3.UP,i*TAU/3)*6.5
						d.ground.pour(R.GREASE,site,2.4*extent,s.power,4.0)
						_area(d,id,spell,site,3.5,s.power,B.TOP_DAMAGE[spell])
			B.FROST_BOMB:
				if top:
					for e in d._near(pos,5*extent): if e.pos.distance_to(pos)<5*extent: d.chill(e,4.3)
			B.STORM_BOMB:
				if top: d.ground.electrify(pos,4.0*extent,1.0,d.amps({},s.power),0.8)
			B.ROT_BOMB:
				d.ground.pour(R.GAS,pos,3.4*extent,s.power,3.5)
				if top:
					var close := {}
					for e in d._near(pos,6): if e.pos.distance_to(pos)<6: close[e.id] = true
					var second = d._target(pos,16.0*extent,close)
					if second:
						_area(d,id,spell,second.pos,B.REACH[spell],s.power,B.DAMAGE[spell])
						d.ground.pour(R.GAS,second.pos,3.4*extent,s.power,3.5)
			B.FERMENT:
				d.ground.pour(R.ACID,pos,(1.4+1.4*s.ripe)*extent,1.0,2.5+3*s.ripe)
		if spell==B.BLOOD_PRICE and count>0: d.heal(id,3,true,"Blood Price")
		return true
	if entry.schools[0]=="Flame": d.ground.burn_area(pos,extent,s.power)
	if entry.schools[0]=="Frost": d.ground.chill_area(pos,extent)
	match spell:
		B.STONE_SHOT:
			if top:
				_area(d,id,spell,pos,3.6,s.power,B.TOP_DAMAGE[spell])
				return true
		B.ROT_RANGED: d.ground.pour(R.ACID,pos,(2.4 if top else 1.6)*extent,s.power,3.0)
		B.GRISTLE_ON_HIT: if not s.secondary: d.ground.pour(R.BLOOD,pos,1.9*extent,1.0,12.0)
		B.FLAME_ON_HIT: if top and s.secondary: d.ground.pour(R.INFERNO,pos,1.2*extent,s.power,2.5)
		B.SENTRY:
			if s.get("cargo",-1)>=0: d.ground.pour(s.cargo,pos,(1.5+0.15*tier)*extent,s.power,3.0)
	if not victim:
		d._vfx("blast",pos,s.type,0.65*extent,Vector3.ZERO,spell)
		return true
	s.hit[victim.id] = true
	var impact_power:float = s.power
	if spell==B.GUTTER_BALL: impact_power *= 1+mini(s.hit.size()-1,4)*GUTTER_GAIN
	_hit(d,id,spell,victim,pos-s.vel*0.05,impact_power,B.TOP_DAMAGE[spell] if spell==B.FLAME_DEPLOYABLE else B.DAMAGE[spell])
	d._vfx("blast",pos,s.type,1.1*extent,Vector3.ZERO,spell)
	match entry.kind:
		"Boomerang": return false
		"Pierce":
			# Keep bowling down the lane after aiming up or down at the first body.
			if spell==B.GUTTER_BALL and s.hit.size()==1:
				var lane:Vector3 = d._flat(s.vel)
				if not lane.is_zero_approx(): s.vel = lane.normalized()*s.vel.length()
			if spell==B.FROST_PIERCE and (top or s.hit.size()%3==0): d.chill(victim,3.0)
			if spell==B.STORM_PIERCE and top:
				for e in d._near(victim.pos,6*extent):
					if e!=victim and e.hp>0 and e.shock>0 and e.pos.distance_to(victim.pos)<6*extent: d._damage(e,B.TOP_DAMAGE[spell]*s.power,victim.pos,spell,id)
			if spell in [B.KINETIC_PIERCE,B.GUTTER_BALL] and top: return false
			return s.hit.size()>=4+2*tier
		"Bounce":
			if spell==B.TIDE_BOUNCE: d.ground.pour(R.WATER,pos,(4.2 if top else 2.6)*extent,s.power,4.2)
			# A top Pinball comes back for bodies it has already struck.
			s.hops = s.get("hops",0)+1
			if spell==B.RICOCHET and top:
				s.hit = {victim.id:true}
				s.power = minf(s.power*1.08,12.0)
			var next = d._target(pos,B.REACH[spell]*extent,s.hit)
			if not next or s.hops>=(24 if spell==B.RICOCHET and top else 3+tier): return true
			s.vel = pos.direction_to(d._center(next))*36
			s.life = 0.5
			return false
		"OnHit":
			if not s.secondary:
				var count := 4
				if top and spell!=B.GRISTLE_ON_HIT: count = 6 if spell==B.FLAME_ON_HIT else 8
				for i in count:
					var dir := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/count)
					_launch(d,id,spell,pos,dir,s.power*SHARD,victim.id)
	return true

func _cast_rings(d,id:int,p,power:float,rank:int,rings:Array,dt:=0.0) -> bool:
	var count := rank+1
	var phase:float = rings[0].face if rings else 0.0
	var life:float = rings[0].life if rings else B.duration(B.ONION_RING,rank)*(1+p.build.stats.get("Duration",0)*0.01)
	var existing := rings.size()
	for i in range(existing,count):
		var ring = d._make_field(OBJECT+B.ONION_RING,p.position,power,0,4.0,life)
		if not ring:
			# Keep the previous orbit intact and retry when there is room.
			for j in range(existing,rings.size()): d.fields.erase(rings[j].id)
			return false
		ring.owner = id
		ring.lead = i==0
		rings.append(ring)
	for i in count:
		var ring = rings[i]
		ring.tier = rank
		ring.face = phase+TAU*i/count
		# New rings miss this tick's field loop when added during an upgrade.
		if i>=existing: ring.face += dt*4
		ring.pos = p.position+Vector3.RIGHT.rotated(Vector3.UP,ring.face)*3
	return true

func step(d,f,dt:float):
	var id:int = f.owner
	var p = d.game.players.get(id)
	if not p or p.hp<=0:
		d.fields.erase(f.id)
		return
	var spell:int = f.type-OBJECT
	var entry = B.SPELLS[spell]
	if entry.kind=="Orbit":
		# Level-ups can land mid-orbit. Keep the current cast's power and expiry.
		if f.lead:
			for slot in p.build.held:
				if slot.x==spell and slot.y>f.tier:
					var rings = d.fields.values().filter(func(r): return r.type==f.type and r.owner==id and not r.has("fused"))
					_cast_rings(d,id,p,f.power,slot.y,rings,dt)
		f.face = wrapf(f.face+dt*4,-PI,PI)
		f.pos = p.position+Vector3.RIGHT.rotated(Vector3.UP,f.face)*3
	elif entry.kind=="Beam": f.pos = p.position+Vector3.UP
	elif entry.kind=="Summon":
		var goal:Vector3 = p.position+Vector3.RIGHT.rotated(Vector3.UP,spell*2.4+f.post*1.1)*(2+f.post*0.5)
		if spell in [B.GRISTLE_TANK,B.NECROMANCY]:
			var victim = d._target(f.pos,12.0)
			if victim: goal = victim.pos+(Vector3.RIGHT.rotated(Vector3.UP,f.post*2.4) if f.post else Vector3.ZERO)
		f.pos = f.pos.move_toward(goal,dt*6)
		f.pos.y = d._height(f.pos)
	elif entry.kind=="Drift":
		f.pos = d._flat(f.pos+f.dir*dt*2).limit_length(d.Grounds.rim)
		f.pos.y = d._height(f.pos)
	f.tick -= dt
	if f.tick>0: return
	var hustle := _hustle(p) if entry.kind in ["Summon","Deployable"] else 1.0
	f.tick = 0.5/hustle
	var center:Vector3 = f.pos+Vector3.UP
	var extent:float = d.size_for(id)
	match entry.kind:
		"Orbit":
			f.tick = 0.12
			for e in d._near(center,B.REACH[spell]*extent):
				if e.hp>0 and d._center(e).distance_to(center)<B.REACH[spell]*extent:
					_hit(d,id,spell,e,p.position,f.power,B.DAMAGE[spell])
		"Beam":
			f.tick = 0.12
			_line(d,id,spell,f.pos,f.dir,f.power)
		"Trap":
			f.tick = 0.1
			if d._target(center,2.4*extent):
				if spell==B.FLAME_TRAP and top: d.ground.pour(R.GREASE,center,3.2*extent,f.power,4.0)
				_area(d,id,spell,center,f.radius*(1.5 if top and spell!=B.FLAME_TRAP else 1.0),f.power,B.DAMAGE[spell])
				d.fields.erase(f.id)
		"Drift":
			f.tick = 0.15
			_grind(d,f,extent)
			for e in d.enemies.values():
				if e.hp>0 and e.pos.distance_to(f.pos)<B.REACH[spell]*extent:
					_hit(d,id,spell,e,f.pos,f.power,B.DAMAGE[spell])
					if e.type<R.BILL: e.push = e.pos.direction_to(f.pos)*(17 if top else 12)
					if f.cargo>=0 and f.stock>0: d.ground._touch({"type":f.cargo,"power":f.power,"hot":1.0,"cold":INF,"life":1.0},e)
					if f.lit: d.scorch(e,f.power)
			if f.life<=0.16:
				if f.stock>0: d.ground.pour(f.cargo,f.pos,2.6*extent,f.power,4.0)
				if f.lit: d.ground.burn_area(f.pos,3.0*extent,f.power)
		_:
			if spell in [B.FLAME_DEPLOYABLE,B.FROST_DEPLOYABLE,B.NECROMANCY]:
				_area(d,id,spell,center,B.REACH[spell] if spell==B.NECROMANCY else f.radius,f.power,B.DAMAGE[spell])
				if top and spell==B.FROST_DEPLOYABLE:
					for e in d._near(f.pos,3.0*extent): if e.pos.distance_to(f.pos)<3.0*extent: d.chill(e,2.4)
				if top and spell==B.FLAME_DEPLOYABLE:
					var mark = d._target(center,22.0*extent)
					if mark: _launch(d,id,spell,center,d._lead(center,mark),f.power)
			elif spell==B.GRISTLE_TANK:
				f.tick = 0.16
				for e in d.enemies.values():
					if e.type<R.BILL and e.pos.distance_to(f.pos)<B.REACH[spell]*extent:
						e.push = e.pos.direction_to(f.pos)*11
			else:
				f.tick = (0.38 if top and spell==B.FLAME_RANGED else 0.75)/hustle
				var target = d._target(center,B.REACH[spell]*extent)
				if not target or not _launch(d,id,spell,center,d._lead(center,target),f.power): return
				if spell==B.SENTRY:
					# The cart draws its sauce from the puddle it stands in.
					var sauce:int = d.ground.drink(f.pos,0.6,0.4)
					if sauce>=0: d.shots.values().back().cargo = sauce

# Meat Grinder drinks the ground it crosses and flings it back out.
func _grind(d,f,extent:float):
	var type:int = d.ground.drink(f.pos,0.5,0.6)
	if type in [R.INFERNO,R.LAVA]: f.lit = true
	elif type in d.Ground.WET: f.lit = false
	if type>=0 and type!=R.INFERNO and f.stock<8:
		if type!=f.cargo: f.stock = 0.0
		f.cargo = type
		f.stock += 1.0
	if f.stock>0:
		f.stock -= 0.5
		f.face = wrapf(f.face+2.4,-PI,PI)
		d.ground.pour(f.cargo,f.pos+Vector3.RIGHT.rotated(Vector3.UP,f.face)*4.5*extent,1.2*extent,f.power,3.0)
	if f.lit: d.ground.burn_area(f.pos,3.5*extent,f.power)
