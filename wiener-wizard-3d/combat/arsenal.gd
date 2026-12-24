extends RefCounted

# Only the host runs these spells. Persistent objects use the field stride
# and an ID offset. Renderers receive the spell ID independently of damage.
const B = preload("spellbook.gd")
const R = preload("rules.gd")
const OBJECT = 32
var last_hit := {}
var fermented := {}
var retaliation := {}
var blood := []
func forget(id:int):
	last_hit.erase(id)
	fermented.erase(id)
	retaliation.erase(id)

func on_hurt(d,id:int,p):
	last_hit[id] = d.kills
	if p.hp<=0 or not p.build.held.any(func(slot): return slot.x==B.BACKSPLASH): return
	if d.game.elapsed<retaliation.get(id,0.0): return
	retaliation[id] = d.game.elapsed+B.cooldown(B.BACKSPLASH,p.haste)
	for i in 8:
		var dir := Vector3.FORWARD.rotated(Vector3.UP,i*TAU/8)
		var shot = d._shoot(R.GREASE,p.position+Vector3.UP,dir*15+Vector3.DOWN*3,p.power,id)
		# Keep the classic grease contact path, including its flammable field.
		if shot: shot.visual = B.BACKSPLASH

func on_death(pos:Vector3,now:float):
	if blood.size()>=32: blood.pop_front()
	blood.append({"pos":pos,"until":now+12})

func _heal(p,amount:float):
	if p and p.hp>0: p.hp = minf(p.max_hp,p.hp+amount)

func _hit(d,id:int,spell:int,e,from:Vector3,power:float,base:float):
	var school = B.SPELLS[spell].schools[0]
	var damage := power*base
	var player = d.game.players.get(id)
	var stats = player.build.stats if player else {}
	if e.ice>0 and school!="Frost":
		e.ice = 0.0
		damage += ((32 if player and player.get("hero")==3 else 27)+stats.get("ShatterDamage",0))*power
		d._shatter([e.pos],e.pos,power)
	match school:
		"Flame":
			if e.oil>0:
				damage *= 2
				e.oil = 0.0
			e.burn = 2.5
			e.heat = 10*power+stats.get("BurnDamage",0)+(2 if d.game.players.has(id) and d.game.players[id].get("hero")==2 else 0)
		"Frost":
			e.ice = (3.2 if e.wet>0 else 1.65)*(1+stats.get("ChillPotency",0)*0.01)
			e.burn = 0.0
		"Storm":
			var amp:float = d.amps(stats,power)
			d.jolt(e,1.0,amp,d.Ground.CHARGE_TIME*0.9)
			d.ground.electrify(e.pos,0.5,1.0,amp,stats.get("ChargeLinger",0)*0.2)
		"Sticky": e.oil = 4.0
		"Tide": e.wet = 5.0+stats.get("SoakDuration",0)/60.0
		"Rot":
			e.toxic = 3.0
			e.venom = power*8*(1+stats.get("AcidPotency",0)*0.01)
		"Gristle":
			if spell in [B.GRISTLE_AURA,B.GRISTLE_ON_HIT,B.GRISTLE_SWEEP]:
				_heal(d.game.players.get(id),1)
	if spell in [B.KINETIC_TRAP,B.FLAME_TRAP,B.STICKY_TRAP,B.STICKY_CONTROL]:
		e.stuck = 2.5 if spell==B.STICKY_CONTROL else 1.3
		if d.game.players.has(id): e.stuck *= 1+d.game.players[id].build.stats.get("Cling",0)*0.01
	d._damage(e,damage,from,spell)
	if spell==B.STICKY_THRUST: e.push *= -4
	if spell==B.CLEAVE: e.push *= 3

func _area(d,id:int,spell:int,at:Vector3,radius:float,power:float,base:float) -> int:
	if B.SPELLS[spell].schools[0]=="Flame": d.ignite_grease(at,radius,power)
	if B.SPELLS[spell].schools[0]=="Storm":
		var owner = d.game.players.get(id)
		d.ground.electrify(at,radius*0.5,1.0,d.amps(owner.build.stats if owner else {},power))
	d._vfx("blast",at,B.SPELLS[spell].style,radius,Vector3.ZERO,spell)
	var hits := 0
	for e in d.enemies.values():
		if e.hp<=0 or d._center(e).distance_to(at)>radius+R.SIZE[e.type]*0.5: continue
		_hit(d,id,spell,e,at,power,base)
		hits += 1
	return hits

func _line(d,id:int,spell:int,origin:Vector3,dir:Vector3,power:float):
	var kind = B.SPELLS[spell].kind
	var reach := 24.0 if kind=="Beam" else (5.5 if kind=="Sweep" else 8.0)
	var end := origin+dir*reach
	var style = B.SPELLS[spell].style
	var caster = d.game.players.get(id)
	var source:Vector3 = caster.wand_tip() if caster is Node3D else origin
	if kind=="Sweep":
		d._vfx("sweep",origin,style,reach,end,spell)
	else:
		d._vfx("ray",source,style,1.0,end,spell)
	for e in d.enemies.values():
		if e.hp<=0: continue
		var center:Vector3 = d._center(e)
		if kind=="Sweep":
			if center.distance_to(origin)>reach or dir.dot(origin.direction_to(center))<0.45: continue
		elif center.distance_to(Geometry3D.get_closest_point_to_segment(center,origin,end))>0.7+R.SIZE[e.type]*0.6:
			continue
		if spell in [B.FLAME_SWEEP,B.FLAME_BEAM]: d.ignite_grease(center,1.0,power)
		_hit(d,id,spell,e,origin,power,10 if kind=="Beam" else 29)

func _launch(d,id:int,spell:int,origin:Vector3,dir:Vector3,power:float,ignore:=-1) -> bool:
	var shot = d._shoot(B.SPELLS[spell].style,origin,dir*36,power,id)
	if not shot: return false
	shot.spell = spell
	shot.hit = {}
	shot.secondary = ignore>=0
	if ignore>=0: shot.hit[ignore] = true
	if spell==B.DISCUS: shot.life = 1.4
	return true

func cast(d,id:int,p,spell:int,origin:Vector3,dir:Vector3,target,power:float,point=null) -> bool:
	var entry = B.SPELLS[spell]
	var now:float = d.game.elapsed
	var at:Vector3 = d._center(target) if target else (point if point!=null else origin+dir*6)
	match entry.kind:
		"Thorns": return false # Triggered by actual damage, even between casts.
		"Sweep","Thrust": _line(d,id,spell,origin,dir,power)
		"Aura": _area(d,id,spell,origin,4.6,power,8)
		"Control","Strike":
			if spell==B.FROST_CONTROL:
				return _area(d,id,spell,origin,8,power,0)>0
			if not target and point==null: return false
			var start:Vector3 = origin if spell==B.STICKY_CONTROL else at+Vector3.UP*12
			d._vfx("ray",start,entry.style,1.5,at,spell)
			_area(d,id,spell,at,5,power,42 if entry.kind=="Strike" else 5)
		"Trail","Pour":
			if spell==B.SQUEEZE_BOTTLE:
				var behind:Vector3 = p.position-d._flat(dir).normalized()*1.3
				d.ground.pour(R.GREASE,behind,1.85,power,4.2)
				d._vfx("pour",origin,entry.style,1.85,behind,spell)
			else:
				var pool = d._field(R.INFERNO,at,power)
				if pool: d._vfx("pour",origin,entry.style,3.8,at,spell)
		"Orbit","Beam","Trap","Summon","Deployable","Drift":
			if entry.kind in ["Orbit","Summon"]:
				for active in d.fields.values():
					if active.type==OBJECT+spell and active.owner==id: return false
			var pos:Vector3 = p.position
			if spell==B.NECROMANCY:
				var pool = null
				for stain in blood:
					if stain.until>now and stain.pos.distance_to(pos)<14:
						pool = stain
						break
				if not pool: return false
				pos = pool.pos
				blood.erase(pool)
			elif entry.kind=="Deployable" or spell==B.GRISTLE_TANK:
				pos = d._flat(pos+dir*3).limit_length(d.Grounds.RIM)
			elif entry.kind=="Drift": pos = d._flat(at).limit_length(d.Grounds.RIM)
			var life := 7.0
			if entry.kind=="Beam": life = 0.85
			if entry.kind=="Drift": life = 3.0
			var obj = d._make_field(OBJECT+spell,pos,power,0,4.0,life)
			if not obj: return false
			if entry.kind=="Summon": d.record("raised")
			obj.life *= 1+p.build.stats.get("Duration",0)*0.01
			obj.owner = id
			obj.dir = dir
		"Volley":
			for i in range(-2,3):
				_launch(d,id,spell,origin,dir.rotated(Vector3.UP,i*0.14),power)
		_:
			match spell:
				B.ROLLER:
					var speed:float = d._flat(p.velocity).length()
					if speed<0.1: return false
					power *= 1+speed/10
				B.KILL_STREAK: power *= 1+mini(40,d.kills-last_hit.get(id,0))*0.05
				B.BLOOD_PRICE:
					if p.hp<=5 or not target: return false
				B.FERMENT:
					var age:float = now-fermented.get(id,0.0)
					if age<2 or not target or origin.distance_to(at)>14: return false
					power *= 1+minf(age,10)*0.25
			if not _launch(d,id,spell,origin,dir,power): return false
			if spell==B.BLOOD_PRICE: p.hp -= 4
			if spell==B.FERMENT: fermented[id] = now
			if d.twin and spell!=B.BLOOD_PRICE:
				_launch(d,id,spell,origin,dir.rotated(Vector3.UP,0.16),power*0.61)
	return true

func redirect(d,s,dt:float):
	var p = d.game.players.get(s.caster)
	if not p:
		s.life = 0.0
		return
	if s.life>1.0:
		s.vel = s.vel.rotated(Vector3.UP,dt*1.15)
	else:
		var home:Vector3 = p.position+Vector3.UP
		s.vel = s.pos.direction_to(home)*36
		if s.pos.distance_to(home)<0.8: s.life = 0.0

# Return true when the shot has finished. Hits use the director's swept test.
func contact(d,s,victim) -> bool:
	var spell:int = s.spell
	var entry = B.SPELLS[spell]
	var pos:Vector3 = s.pos
	var id:int = s.caster
	if spell==B.BUSTED_KEG:
		d.ground.pour(R.WATER,pos,5.5,s.power,8.0)
		d._vfx("blast",pos,R.WATER,5.5,Vector3.ZERO,spell)
		return true
	if entry.kind=="Explosive" or spell in [B.KILL_STREAK,B.BLOOD_PRICE,B.FERMENT]:
		var bomb:bool = entry.kind=="Explosive"
		var count := _area(d,id,spell,pos,5 if bomb else 2.5,s.power,36 if bomb or spell==B.BLOOD_PRICE else 18)
		if spell==B.FLAME_BOMB: d._field(R.INFERNO,pos,s.power)
		if spell==B.BLOOD_PRICE and count>0: _heal(d.game.players.get(id),3)
		return true
	if entry.schools[0]=="Flame": d.ignite_grease(pos,1.0,s.power)
	if not victim:
		d._vfx("blast",pos,s.type,0.65,Vector3.ZERO,spell)
		return true
	s.hit[victim.id] = true
	_hit(d,id,spell,victim,pos-s.vel*0.05,s.power,28 if spell==B.STONE_SHOT else 17)
	d._vfx("blast",pos,s.type,1.1,Vector3.ZERO,spell)
	match entry.kind:
		"Pierce","Boomerang": return false
		"Bounce":
			if spell==B.TIDE_BOUNCE: d._field(R.WATER,pos,s.power)
			var next = d._target(pos,9.0,s.hit)
			if not next or s.hit.size()>=4: return true
			s.vel = pos.direction_to(d._center(next))*36
			s.life = 0.5
			return false
		"OnHit":
			if not s.secondary:
				for i in 4:
					var dir := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/4)
					_launch(d,id,spell,pos,dir,s.power*0.7,victim.id)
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
		f.face = wrapf(f.face+dt*4,-PI,PI)
		f.pos = p.position+Vector3.UP+Vector3.RIGHT.rotated(Vector3.UP,f.face)*3
	elif entry.kind=="Beam": f.pos = p.position+Vector3.UP
	elif entry.kind=="Summon":
		var goal:Vector3 = p.position+Vector3.RIGHT.rotated(Vector3.UP,spell*2.4)*2
		if spell in [B.GRISTLE_TANK,B.NECROMANCY]:
			var victim = d._target(f.pos,12.0)
			if victim: goal = victim.pos
		f.pos = f.pos.move_toward(goal,dt*6)
		f.pos.y = d._height(f.pos)
	elif entry.kind=="Drift":
		f.pos = d._flat(f.pos+f.dir*dt*2).limit_length(d.Grounds.RIM)
		f.pos.y = d._height(f.pos)
	f.tick -= dt
	if f.tick>0: return
	f.tick = 0.5
	var center:Vector3 = f.pos+Vector3.UP
	match entry.kind:
		"Orbit":
			f.tick = 0.12
			for e in d.enemies.values():
				if e.hp>0 and d._center(e).distance_to(f.pos)<1.5:
					_hit(d,id,spell,e,p.position,f.power,13)
		"Beam":
			f.tick = 0.12
			_line(d,id,spell,f.pos,f.dir,f.power)
		"Trap":
			f.tick = 0.1
			if d._target(center,2.4):
				_area(d,id,spell,center,f.radius,f.power,32)
				d.fields.erase(f.id)
		"Drift":
			f.tick = 0.15
			for e in d.enemies.values():
				if e.hp>0 and e.pos.distance_to(f.pos)<6:
					_hit(d,id,spell,e,f.pos,f.power,4)
					if e.type<R.BILL: e.push = e.pos.direction_to(f.pos)*12
			for pool in d.fields.values():
				if pool.type in [R.GREASE,R.WATER,R.GAS,R.INFERNO] and pool.pos.distance_to(f.pos)<6:
					pool.pos = pool.pos.move_toward(f.pos,0.75)
					pool.pos.y = d._height(pool.pos)
					d.ground.dirty = true
		_:
			if spell in [B.FLAME_DEPLOYABLE,B.FROST_DEPLOYABLE,B.NECROMANCY]:
				_area(d,id,spell,center,2.3 if spell==B.NECROMANCY else f.radius,f.power,13)
			elif spell==B.GRISTLE_TANK:
				f.tick = 0.16
				for e in d.enemies.values():
					if e.type<R.BILL and e.pos.distance_to(f.pos)<7:
						e.push = e.pos.direction_to(f.pos)*11
			else:
				f.tick = 0.75
				var target = d._target(center,22.0)
				if target: _launch(d,id,spell,center,d._lead(center,target),f.power)
