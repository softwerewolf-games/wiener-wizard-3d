extends RefCounted

# Host-only. Direct hits punch a card. A full one casts another equipped spell
# where the last hit landed. The cast waits for the hit loops to finish.
const B = preload("spellbook.gd")
const Tomes = preload("tomes.gd")
const RECOVERY := 15 # 250 ms at 60 Hz
const REACH := 9.0
const ROOM := 24 # Shot slots left for ordinary casts.
# Punches by spell class. Anything missing counts as one.
const WEIGHTS = {"Volley":0.5,"Bounce":0.5,"Pierce":0.5,"Boomerang":0.5,"Chain":0.5,"OnHit":0.5,
	"Aura":0.3,"Summon":0.3,"Deployable":0.3,"Beam":0.1,"Orbit":0.1,"Drift":0.1}
const EXTRA := 0.2 # Share of a punch for each further body in the same tick.
var d
var active := false # A free cast, or something it threw, is landing.
var cards := {}
var hits := {}
var ready := {}
var turns := {}

func _init(director):
	d = director

func reset():
	for state in [cards,hits,ready,turns]: state.clear()

func forget(id:int):
	for state in [cards,hits,ready,turns]: state.erase(id)

func punch(id:int,spell:int,e):
	if active: return
	var rank:int = d.game.players[id].build.tomes.ranks.get(Tomes.LOYALTY,0)
	if not rank: return
	var weight:float = WEIGHTS.get(B.SPELLS[spell].kind,1.0)
	var hit = hits.get(id)
	if hit==null or hit.step!=d.step:
		hit = {"step":d.step,"spells":{}}
		hits[id] = hit
	# A crowded blast helps, without filling several cards at once.
	var bodies:int = hit.spells.get(spell,0)
	hit.spells[spell] = bodies+1
	if bodies>5: weight = 0.0
	elif bodies: weight *= EXTRA
	hit.target = e
	hit.spell = spell
	cards[id] = minf(cards.get(id,0.0)+weight,2.0*Tomes.punches(rank))

func step():
	for id in hits:
		var hit = hits[id]
		if hit.step!=d.step or d.step<ready.get(id,0): continue
		var p = d.game.players.get(id)
		if not p or p.hp<=0: continue
		var rank:int = p.build.tomes.ranks.get(Tomes.LOYALTY,0)
		# A sum of tenths can fall a hair short.
		if not rank or cards[id]+0.001<Tomes.punches(rank): continue
		if _cast(id,p,hit):
			cards[id] -= Tomes.punches(rank)
			ready[id] = d.step+RECOVERY

# Turns go round the loadout, passing over whichever spell filled the card.
func _pick(id:int,kit,spell:int) -> int:
	var count:int = kit.held.size()
	var spare := -1
	for k in count:
		var i:int = (turns.get(id,0)+k)%count
		if not Tomes.samplable(kit.held[i]): continue
		if kit.held[i].x!=spell: return i
		spare = i
	return spare

func _cast(id:int,p,hit) -> bool:
	var target = hit.target if hit.target.hp>0 else d._target(hit.target.pos+Vector3.UP,REACH)
	if not target or d.shots.size()>d.MAX_SHOTS-ROOM: return false
	var i := _pick(id,p.build,hit.spell)
	if i<0: return false
	turns[id] = i+1
	var slot = p.build.held[i]
	var at:Vector3 = d._center(target)
	var dir:Vector3 = d._flat(at-p.position).normalized()
	if dir==Vector3.ZERO: dir = Vector3.FORWARD
	var power:float = d.cast_power(id,p,slot.y)
	active = true
	d.culprit = id
	d.arsenal.tier = slot.y
	d._vfx("ticket",at,0,1.0)
	# Start just short of the body, so aimed shots and swings land on it.
	var from:Vector3 = at if B.SPELLS[slot.x].kind=="Aura" else at-dir*2.0
	from.y = maxf(from.y,d._height(from)+0.4)
	var aim := from.direction_to(at) if from!=at else dir
	if slot.x>d.Rules.GAS: d.arsenal.cast(d,id,p,slot.x,from,aim,target,power)
	elif slot.x==d.Rules.SHOCK: d._chain(p,from,target,power,{},id)
	else:
		d._shoot(slot.x,from,aim*d.SHOT_SPEED,power,-2-id)
		if slot.x==d.Rules.GAS: d._shoot(slot.x,from,aim.rotated(Vector3.UP,-0.18)*d.SHOT_SPEED,power*d.Rules.SECOND_SHOT,-2-id)
	d.arsenal.tier = 1
	active = false
	return true
