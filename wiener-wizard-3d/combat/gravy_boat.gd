extends RefCounted

# Host-only. Healing fills the boat, even at full health. A full one blasts
# everyone around the wizard once the hit loops have finished.
const B = preload("spellbook.gd")
const Tomes = preload("tomes.gd")
const RECOVERY := 24 # 400 ms at 60 Hz
const RADIUS := 6.0
var d
var filled := {}
var ready := {}
var spilled := 0.0 # Damage from blasts since the last Bite payout.

func _init(director):
	d = director

func reset():
	filled.clear()
	ready.clear()
	spilled = 0.0

func forget(id:int):
	filled.erase(id)
	ready.erase(id)

func fill(id:int,p,amount:float):
	var rank:int = p.build.tomes.ranks.get(Tomes.GRAVY,0)
	# Hold at most one spare helping, so a long rest is not a stockpile.
	if rank: filled[id] = minf(filled.get(id,0.0)+amount,2.0*Tomes.helping(rank))

func step():
	for id in filled:
		var p = d.game.players.get(id)
		if not p or p.hp<=0 or d.step<ready.get(id,0): continue
		var rank:int = p.build.tomes.ranks.get(Tomes.GRAVY,0)
		if not rank or filled[id]+0.001<Tomes.helping(rank): continue
		var at:Vector3 = p.position+Vector3.UP
		var radius:float = RADIUS*d.size_for(id)
		var close:Array = d._near(at,radius+2.0).filter(func(e): return d.arsenal._within(d,e,at,radius))
		if not close: continue # Nobody to serve. Keep it warm.
		filled[id] -= Tomes.helping(rank)
		ready[id] = d.step+RECOVERY
		_pour(id,p,at,radius,close,p.max_hp*Tomes.ladle(rank)*p.power)

func _pour(id:int,p,at:Vector3,radius:float,close:Array,damage:float):
	d._vfx("gravy",at,0,radius)
	var before:float = d.damage_dealt
	# Like a free cast, a blast adds no Loyalty Card punches.
	d.loyalty.active = true
	d.blame = "Gravy Boat"
	for e in close:
		e.gravied = true
		d._damage(e,damage,at,B.GRISTLE_AURA,id)
		if e.hp>0: e.erase("gravied")
	d.loyalty.active = false
	d.blame = ""
	spilled += d.damage_dealt-before
