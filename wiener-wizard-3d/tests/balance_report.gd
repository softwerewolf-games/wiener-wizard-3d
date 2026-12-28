extends SceneTree

# Plays builds and single spells against the live balance numbers and prints
# one WW_BALANCE line of JSON for each. Run it with: python3 tools/ww.py balance
#   -- build "Kitchen Fire"         boss and crowd results for one build
#   -- tomes "Kitchen Fire" 0 3    every third tome on that build, from the first
#   -- spells 0 2                   every second spell on its own
#   -- squad 4 0 late              four wizards with four builds, from the first
const Balance = preload("res://combat/balance.gd")
const Build = preload("res://combat/build.gd")
const B = preload("res://combat/spellbook.gd")
const R = preload("res://combat/rules.gd")
const Fusion = preload("res://combat/fusion.gd")
const T = Build.Tomes
const DT := 1.0/60
const PHASES := ["early","middle","late"]
const TRIALS := 3
const BOSS_TRIALS := 8 # Single fights vary more than crowds do.
const BOSS_LIMIT := 150 # Seconds before a boss fight is called off.
const WARM := 8 # Seconds for a crowd to gather. Also about how long one takes to walk up.
const CROWD_TIME := 30
const SQUAD_TRIALS := 2 # Squads take longer to play and average out more.
const SQUAD_BOSS_TRIALS := 3
const LAP := 14.0

# The real session, with nothing that would stop play. A wizard who falls gets
# straight back up and the fall is counted.
class Session extends "res://main.gd":
	var taken := 0.0
	var downs := 0
	func _refresh_mouse(): pass
	func sound(_cue:String): pass
	func award(_amount:int): pass
	func boost(_id:int,_impulse:Vector3): pass
	func toast(_message:String): pass
	func _announce(_message): pass
	func on_bill_defeated(_pos:Vector3): pass
	func hurt(id:int,amount:float,impulse:Vector3=Vector3.ZERO,grace:float=0.45) -> bool:
		var before:float = players[id].hp
		var hit := super(id,amount,impulse,grace)
		_count(id,before)
		return hit
	func scald(id:int,amount:float):
		var before:float = players[id].hp
		super(id,amount)
		_count(id,before)
	func _count(id:int,before:float):
		var p = players[id]
		taken += before-p.hp
		if p.hp>0: return
		downs += 1
		p.hp = p.max_hp

var game:Session
var d
var p
var hp := 0.0
var power := 0.0
var haste := 0.0
var speed_mult := 0.0

func _initialize():
	_run.call_deferred()

func _run():
	var args := OS.get_cmdline_user_args()
	seed(1)
	game = Session.new()
	root.add_child(game)
	game.set_physics_process(false)
	game.fixed_seed = 0
	game.start_run("solo")
	game.debug_run = true
	p = game.players[1]
	d = game.combat
	d.set_process(false)
	p.hold()
	hp = p.max_hp
	power = p.power
	haste = p.haste
	speed_mult = p.speed_mult
	await process_frame
	var faults := faults()
	for fault in faults: push_error(fault)
	if not faults:
		if args[0]=="build": _build(args[1])
		elif args[0]=="squad": _squad(int(args[1]),int(args[2]),args[3])
		elif args[0]=="tomes": _tomes(args[1],int(args[2]),int(args[3]))
		else: for spell in range(int(args[1]),B.SPELLS.size(),int(args[2])): _solo(spell)
	await game.ui.audio.finish_playback()
	game.queue_free()
	await process_frame
	await process_frame
	quit(1 if faults else 0)

# "roller:2 cleave:1" as [["roller",2],["cleave",1]].
static func picks(text:String) -> Array:
	return Array(text.split(" ",false)).map(func(part): return [part.get_slice(":",0),int(part.get_slice(":",1))])

static func spell_id(name:String) -> int:
	return B.SPELLS.find_custom(func(s): return s.id==name)

static func tome_id(name:String) -> int:
	return T.BOOKS.find_custom(func(b): return b[0].to_lower().replace(" ","_")==name)

static func item_id(name:String) -> int:
	return Build.ITEMS.find_custom(func(i): return i[0].to_lower().replace(" ","_")==name)

static func builds() -> Array:
	var names := []
	for key in Balance.sheet("report_builds"):
		var name:String = key.get_slice("/",0)
		if name not in names: names.append(name)
	return names

# Every build must be legal and cost the same upgrades as its rivals.
static func faults() -> Array:
	var found := []
	for name in builds():
		for phase in PHASES:
			var at := "report_builds.csv, %s, %s: "%[name,phase]
			var row = Balance.sheet("report_builds").get(name+"/"+phase)
			if row==null:
				found.append(at+"missing row")
				continue
			for head in ["speed","distance"]: Balance.number("report_builds",name+"/"+phase,head)
			var cost := 0
			var spells := picks(row.spells)
			var tomes := picks(row.tomes)
			if spells.size()>6 or tomes.size()>T.LIMIT: found.append(at+"too many spells or tomes")
			for pick in spells:
				var master:bool = pick[0] in Fusion.NAMES
				if not master and spell_id(pick[0])<0: found.append(at+"unknown spell "+pick[0])
				if pick[1]<1 or pick[1]>5 or (master and pick[1]!=5): found.append(at+"bad tier for "+pick[0])
				cost += 11 if master else pick[1] # Two top tier spells and the fusion.
			for pick in tomes:
				if tome_id(pick[0])<0: found.append(at+"unknown tome "+pick[0])
				if pick[1]<1 or pick[1]>T.MAX_RANK: found.append(at+"bad rank for "+pick[0])
				cost += pick[1]
			var allowed := int(Balance.number("report_phases",phase,"picks"))
			if cost!=allowed: found.append(at+"uses %d upgrades, not %d"%[cost,allowed])
	for phase in PHASES:
		for head in ["minute","stage","boss_seconds_min","boss_seconds_max","keep_up_min","downs_max"]: Balance.number("report_phases",phase,head)
		var row:Dictionary = Balance.sheet("report_phases").get(phase,{})
		if row.get("boss","") not in ["bill","cook"]: found.append("report_phases.csv, %s: boss must be bill or cook"%phase)
		for pick in picks(row.get("items","")): if item_id(pick[0])<0: found.append("report_phases.csv, %s: unknown item %s"%[phase,pick[0]])
	return found

# The wizards playing, each with a row of report_builds.csv.
var crew := []

func _enlist(rows:Array):
	crew = rows
	for i in range(1,rows.size()):
		game._spawn(i+1,i,game.profile.hero)
		game.players[i+1].hold()

func _setup(phase:String,trial:int,spells:Array,tomes:Array):
	var row:Dictionary = Balance.sheet("report_phases")[phase]
	var time := float(row.minute)*60
	seed(trial+1)
	game.map_seed = 1
	game.elapsed = time
	d.enter_stage(int(row.stage),time) # Bill and the swarms come minutes later.
	d.step = 0
	d.next_spawn = INF
	d.kills = 0
	d.damage_dealt = 0.0
	d.automatic.clear()
	d.events.clear()
	d.arsenal.last_hit.clear()
	d.arsenal.fermented.clear()
	d.arsenal.retaliation.clear()
	d.wave = d.rush_tier()
	d.rng.seed = 47173+trial
	game.ticket_change.clear()
	game.invulnerable.clear()
	game.taken = 0.0
	game.downs = 0
	for i in range(crew.size()-1,0,-1):
		p = game.players[i+1]
		_equip(row,picks(crew[i].spells),picks(crew[i].tomes))
		_stand(Vector3(LAP,0,0).rotated(Vector3.UP,TAU*i/crew.size()))
	p = game.players[1]
	_equip(row,spells,tomes)

func _equip(row:Dictionary,spells:Array,tomes:Array):
	p.build = Build.new()
	p.max_hp = hp
	p.hp = hp
	p.power = power
	p.haste = haste
	p.speed_mult = speed_mult
	p.ail = 0
	for pick in spells:
		var master := Fusion.NAMES.find(pick[0])
		p.build.held.append(Vector2i(-1-master,5) if master>=0 else Vector2i(spell_id(pick[0]),pick[1]))
	for pick in tomes: p.build.tomes.change(p,tome_id(pick[0]),pick[1])
	for pick in picks(row.items):
		var stats:Dictionary = Build.ITEMS[item_id(pick[0])][3]
		for stat in stats: p.build.add(p,stat,stats[stat]*pick[1])
	p.velocity = Vector3.ZERO
	_stand(Vector3(LAP,0,0))

func _stand(at:Vector3):
	at = d._flat(at).limit_length(d.Grounds.RIM)
	at.y = d._height(at)
	p.position = at

func _walk(step:Vector3):
	p.velocity = step
	_stand(p.position+step*DT)

func _beat():
	game.elapsed += DT
	d.tick(DT,{})
	d.events.clear()

# Seconds to beat the boss of this phase while circling it, with the usual
# waves arriving around it.
func _boss(phase:String,trial:int,row:Dictionary,tomes:Array) -> Dictionary:
	_setup(phase,trial,picks(row.spells),tomes)
	var type:int = R.BILL if Balance.sheet("report_phases")[phase].boss=="bill" else R.COOK
	d.next_spawn = game.elapsed
	_laps(WARM*60)
	d._spawn_boss(type,d._flat(p.position)*0.3,false)
	var boss = d.enemies[d.boss_id]
	game.downs = 0
	var ticks := 0
	while boss.hp>0 and ticks<BOSS_LIMIT*60:
		_each(func(who):
			var away:Vector3 = d._flat(p.position-boss.pos)
			var out := away.normalized() if away.length()>0.1 else Vector3.RIGHT
			var drift := clampf((float(who.distance)-away.length())*0.5,-1,1)
			_walk((out.rotated(Vector3.UP,PI/2)+out*drift*1.5).normalized()*_pace(who)))
		_beat()
		ticks += 1
	# An unfinished fight is projected from the damage so far.
	var dealt:float = boss.full-maxf(0,boss.hp)
	return {"seconds":ticks/60.0*boss.full/maxf(dealt,1.0),"downs":game.downs*3600.0/ticks/crew.size()}

# Laps of the park, optionally topping the crowd back up to a set size. With
# nobody in reach the wizard goes after the nearest body, as a player would.
# Otherwise spitters, who keep their distance, end up filling the crowd.
func _laps(ticks:int,crowd:=0):
	for i in ticks:
		while d.enemies.size()<crowd: d._spawn(_type(),d._spawn_point(d.serial,d.rng.randf_range(12,20)))
		_each(_lap)
		_beat()

func _lap(who:Dictionary):
	var pace := _pace(who)
	var angle := atan2(p.position.z,p.position.x)+pace*DT/LAP
	var step:Vector3 = (Vector3(cos(angle),0,sin(angle))*LAP-d._flat(p.position)).limit_length(pace*DT*1.5)/DT
	var near = d._target(p.position,40.0)
	if near:
		var gap:Vector3 = d._flat(near.pos-p.position)
		if gap.length()>float(who.distance): step = gap.normalized()*pace
	_walk(step)

func _pace(who:Dictionary) -> float:
	return float(who.speed)*p.speed_mult

# Move every wizard in turn.
func _each(move:Callable):
	for i in crew.size():
		p = game.players[i+1]
		move.call(crew[i])
	p = game.players[1]

# Kills a minute in a crowd that never runs out. It is as big as the one that
# would be on its way at this point of a run.
func _crowd(phase:String,trial:int,row:Dictionary,tomes:Array) -> Dictionary:
	_setup(phase,trial,picks(row.spells),tomes)
	var arriving:float = d.arrivals()*60
	var crowd := mini(roundi(arriving/60*WARM),d.MAX_MOBS-1)
	_laps(WARM*60,crowd)
	var began:int = d.kills
	game.taken = 0.0
	game.downs = 0
	_laps(CROWD_TIME*60,crowd)
	var minutes := CROWD_TIME/60.0
	return {"kills":(d.kills-began)/minutes,"arriving":arriving,"taken":game.taken/minutes/crew.size(),"downs":game.downs/minutes/crew.size()}

# The mix the director sends at this point of a run.
func _type() -> int:
	var roll:int = d.rng.randi_range(0,99)
	if d.wave>=7 and roll<12: return R.BRUTE
	if d.wave>=5 and roll<28: return R.SPITTER
	if d.wave>=3 and roll<48: return R.CHARGER
	return R.GRUNT

func _mean(rows:Array) -> Dictionary:
	var out := {}
	for key in rows[0]: out[key] = rows.reduce(func(sum,r): return sum+r[key],0.0)/rows.size()
	return out

func _score(phase:String,row:Dictionary,tomes:Array,fights:=BOSS_TRIALS,crowds:=TRIALS) -> Dictionary:
	if crew.size()<2: crew = [row]
	var boss := _mean(range(fights).map(func(t): return _boss(phase,t,row,tomes)))
	var crowd := _mean(range(crowds).map(func(t): return _crowd(phase,t,row,tomes)))
	return {"boss_seconds":boss.seconds,"boss_downs":boss.downs,"kills":crowd.kills,"arriving":crowd.arriving,"taken":crowd.taken,"downs":crowd.downs}

func _tell(row:Dictionary):
	print("WW_BALANCE ",JSON.stringify(row))

func _build(name:String):
	for phase in PHASES:
		var row:Dictionary = Balance.sheet("report_builds")[name+"/"+phase]
		_tell({"what":"build","build":name,"phase":phase}.merged(_score(phase,row,picks(row.tomes))))

# Wizards with different builds, taken in order from the list. Damage and falls
# are for each wizard.
func _squad(size:int,first:int,phase:String):
	var names := range(size).map(func(i): return builds()[(first+i)%builds().size()])
	_enlist(names.map(func(name): return Balance.sheet("report_builds")[name+"/"+phase]))
	_tell({"what":"squad","size":size,"build":" + ".join(names),"phase":phase}.merged(
		_score(phase,crew[0],picks(crew[0].tomes),SQUAD_BOSS_TRIALS,SQUAD_TRIALS)))

# What each tome is worth at rank 3 in the middle of a run, beside the
# build's other tomes.
func _tomes(name:String,first:int,every:int):
	var row:Dictionary = Balance.sheet("report_builds")[name+"/middle"]
	var tomes := picks(row.tomes)
	var score := _score("middle",row,tomes)
	for id in range(first,T.BOOKS.size(),every):
		var key:String = T.BOOKS[id][0].to_lower().replace(" ","_")
		var rest := tomes.filter(func(pick): return pick[0]!=key)
		var held := rest.size()<tomes.size()
		var without := _score("middle",row,rest) if held else score
		var with := _score("middle",row,rest+[[key,3]])
		_tell({"what":"tome","build":name,"tome":T.BOOKS[id][0],"held":held,
			"boss":without.boss_seconds/with.boss_seconds,"crowd":with.kills/maxf(without.kills,1.0)})

# One tier 3 spell on its own, by damage a second to one body and to a crowd
# that stands still. Bodies cannot die, so nothing is lost to overkill.
func _solo(spell:int):
	var out := {"what":"spell","id":B.SPELLS[spell].id,"name":B.SPELLS[spell].title,"kind":B.SPELLS[spell].kind}
	for many in [false,true]:
		var total := 0.0
		for trial in TRIALS:
			_setup("middle",trial,[[B.SPELLS[spell].id,3]],[])
			game.invulnerable[1] = INF
			_stand(Vector3.ZERO)
			for i in 40 if many else 1:
				var at := Vector3.RIGHT.rotated(Vector3.UP,i*2.4+trial)*(2.0+i*0.35)
				var e = d._spawn(R.BRUTE,at)
				e.hp = 1e7
				e.full = 1e7
				e.stuck = INF
				e.post = at
			if spell==B.ROLLER: p.velocity = Vector3(20,0,0)
			for i in 1200:
				# Blood Sausage needs blood, and Backsplash needs to be hit.
				if spell==B.NECROMANCY and i%180==0: d.ground.shed(Vector3(2,0,2),2.0,6.0)
				if spell==B.BACKSPLASH and i%60==0: d.arsenal.on_hurt(d,1,p)
				_beat()
				for e in d.enemies.values(): e.pos = Vector3(e.post.x,e.pos.y,e.post.z) # Knockback moves them.
			total += d.enemies.values().reduce(func(sum,e): return sum+e.full-e.hp,0.0)/20
		out["crowd" if many else "single"] = total/TRIALS
	_tell(out)
