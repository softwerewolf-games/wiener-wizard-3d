extends Node3D

const Parade = preload("res://combat/parade.gd")
const Rules = preload("res://combat/rules.gd")
const Book = preload("res://combat/spellbook.gd")
const Arsenal = preload("arsenal.gd")
const Ground = preload("ground.gd")
const Fusion = preload("fusion.gd")
const Grounds = preload("res://arena/grounds.gd")
const Player = preload("res://actors/player.gd")
const MOB_RADIUS := 0.56 # At grunt scale, matching the crowd's spacing.
const MAX_MOBS = 384
const MAX_SHOTS = 96
const MAX_FIELDS = 96
const MAX_DROPS = 80
const STRAGGLER_RANGE := 90.0
const CELL = 2.5
const STEER_INTERVAL = 3
const CELL_SAMPLES = 8
const TARGET_RANGE = 27.0
const SHOT_SPEED := 36.0

var arsenal := Arsenal.new()
var ground := Ground.new(self)
var fusion := Fusion.new(self)
var chains := preload("chain_reaction.gd").new(self)
var loyalty := preload("loyalty_card.gd").new(self)
var statuses := preload("statuses.gd").new(self)
var gravy := preload("gravy_boat.gd").new(self)
# Whose spell is acting right now, or -1. Puddles and statuses remember it, so
# a slow death still counts for the wizard who caused it.
var culprit := -1
# Roller Skates remembers a wizard's best speed through a landing or turn.
const COAST := 0.75
var paces := {}
var game
var terrain := Callable()
var twin := false

const Progress = preload("res://progression.gd")
var damage_dealt := 0.0
var run_log = null # Set while the run is being recorded.
var menace := {} # The enemy or status about to hurt a wizard, for the recording.
var blame := "" # Names damage from something other than the spell that carries it.
var deeds := {}

const SNAP := 4.0 # Longer steps are teleports, not movement.

func record(key:String,amount:=1):
	deeds[key] = deeds.get(key,0)+amount

func dash_fire(pos:Vector3,power:float,id:=-1):
	culprit = id
	_field(Rules.INFERNO,pos,power)
	culprit = -1

func _height(pos:Vector3) -> float:
	return terrain.call(pos) if terrain.is_valid() else 0.0
var parade
var enemy_count := 0
var kills := 0
var rewarded_kills := 0
var boss_name := ""
var boss_ratio := 0.0
const Build = preload("res://combat/build.gd")
# Each stage runs on its own clock. Enemies keep growing on the run clock.
const STAGES := 3
const STAGE_DURATION := 600.0 # Then Last Call, which gets worse until you leave.
const BILL_TIMES := [180.0,480.0]
const SWARMS := [240.0,420.0]
const SWARM_LENGTH := 30.0
static var OVERTIME := Rules.Balance.rule("last_call_growth") # Extra seconds of enemy growth per second of Last Call.
static var STAGE_HP := [1,2,3].map(func(n): return Rules.Balance.rule("stage_%d_health"%n))
static var STAGE_DAMAGE := [1,2,3].map(func(n): return Rules.Balance.rule("stage_%d_damage"%n))
const STAGE_VALUE := [1,2,3] # XP and tickets per pickup.
static var SPICE_HP := Rules.Balance.rule("spice_health")
static var SPICE_DAMAGE := Rules.Balance.rule("spice_damage")
static var SPICE_SPAWNS := Rules.Balance.rule("spice_spawns")
static var GROWTH := Rules.Balance.rule("growth_seconds")
static var GROWTH_CURVE := Rules.Balance.rule("growth_curve")
static var COOK_HP := Rules.Balance.rule("cook_health")
static var COOK_HEAT := Rules.Balance.rule("cook_heat")
static var BOSS_CROWD := Rules.Balance.rule("boss_health_per_player")
static var SQUAD_SPAWNS := Rules.Balance.rule("squad_spawns")
static var TIER_POWER := Rules.Balance.rule("tier_power")
static var MASTER_POWER := Rules.Balance.rule("master_power")
static var HEALTH_POWER := Rules.Balance.rule("health_power")
static var STREAK := int(Rules.Balance.rule("streak_hits")) # Double Dip
static var STREAK_TIME := Rules.Balance.rule("streak_seconds")
const SPICE_TICKETS := 0.1
const COOK_TITLES := ["The Cook","The Head Chef","The Last Cook"]
const TRIAL_HP := 1.5
# The Cook is as tough as he would be at the end of the stage, however early he is called.
const COOK_TIME_FLOOR := 660.0
static var COOK_STAGE := Rules.Balance.rule("cook_stage_seconds")
static var DAMAGE_GROWTH := Rules.Balance.rule("damage_growth")
static var BOSS_SLOW := Rules.Balance.rule("boss_spawn_slow")
static var FURY_AFTER := Rules.Balance.rule("boss_fury_after")
static var FURY := Rules.Balance.rule("boss_fury")
static var COOK_LEAP := Rules.Balance.rule("cook_leap_range")
static var HEART_KILLS := maxi(1,int(Rules.Balance.rule("heart_kills")))
static var HEART_STAGE := Rules.Balance.rule("heart_stage")
static var HEART_HEALTH := Rules.Balance.rule("heart_health")
static var HEART_FLY := Rules.Balance.rule("heart_fly")
const HEART_LIFE := 24.0
static var AIM_LEAD := Rules.Balance.rule("aim_lead")
static var ENEMY_SHOT := Rules.Balance.rule("shot_speed")
static var SPAWN_AHEAD := Rules.Balance.rule("spawn_ahead")
const AHEAD_SPEED := 4.0 # Slower wizards are surrounded instead.
static var TURN := Rules.Balance.rule("enemy_turn")
const NOTICE := 0.5 # Seconds enemies take to catch on to a change of direction.
var habits := {} # How each wizard has been moving lately, which is all enemies aim by.
var wave := 0
var wave_ticks := 1800
var rush_bonus := 0.0
# Damage the squad has dealt, counted in seconds of arriving enemies. It grows by about
# one a second while the squad keeps pace with the crowd. Every peer adds it up from the
# damage numbers it receives, for the music.
var carnage := 0.0
var last_call := false
var next_bill_time:float = BILL_TIMES[0]
var stage := 1
var stage_start := 0.0
var spice := 0 # Ghost Peppers eaten this run.
var swarm := false
var automatic := {}
var enemies := {}
var fallen := {} # Rush Bell index to where the last of its elites died.
var shots := {}
var fields := {}
var drops := {}
var cells := {}
var indexed := false
var step := 0
var serial := 0
var spawn_interval := 1.0
var next_spawn := 40.0/60.0
var round_number := 0
var boss_id := -1
var events := []
var combo_time := 0.0
var rng := RandomNumberGenerator.new()

func setup(owner_game):
	game = owner_game
	parade = Parade.new()
	add_child(parade)
	parade.setup(self)

func _id() -> int:
	serial = (serial + 1) % 65536
	# An endless run can wrap the wire ID while a boss or drop remains alive.
	while enemies.has(serial) or shots.has(serial) or fields.has(serial) or drops.has(serial):
		serial = (serial + 1) % 65536
	return serial

func tick(dt:float, commands:Dictionary):
	if not game.host or game.players.is_empty(): return
	if automatic.size()!=game.players.size():
		for id in automatic.keys():
			if not game.players.has(id):
				automatic.erase(id)
				arsenal.forget(id)
				chains.forget(id)
				loyalty.forget(id)
				gravy.forget(id)
				paces.erase(id)
				habits.erase(id)
	_direct()
	step += 1
	# Menus cannot change during this loop. Health can, so check it per attack.
	var targets := {}
	for id in game.players:
		if not _is_busy(id): targets[id] = game.players[id]
	# Steering reads last tick's buckets. Rebuild after movement so projectile
	# collisions always query the exact current positions.
	var mobs = enemies.values()
	culprit = -1
	statuses.prepare()
	for id in game.players:
		var now := _flat(game.players[id].velocity)
		habits[id] = habits.get(id,now).lerp(now,minf(1.0,dt/NOTICE))
	for e in mobs:
		_enemy_step(e,dt,targets)
	_index_enemies(mobs)
	indexed = true
	for id in game.players:
		var p = game.players[id]
		if p.hp > 0 and not _is_busy(id): _cast_step(id,p,dt,commands.get(id,{}))
	for s in shots.values(): _fly(s,dt)
	for f in fields.values(): _field_step(f,dt)
	fusion.flow(dt)
	ground.flow(dt)
	loyalty.step()
	gravy.step()
	chains.step()
	culprit = -1
	if step%6==0:
		for id in game.players: ground.expose(id,game.players[id])
	indexed = false
	var numbers := []
	for e in mobs:
		# A total that rounds to zero stays pending and counts toward later hits.
		if roundi(e.pending_damage)>0 and (step>=e.show_at or e.hp<=0):
			if numbers.size()<Parade.MAX_NUMBERS:
				var height:float = 2.1*Rules.SIZE[e.type]+Rules.LEAP_HEIGHT*4*e.hop*(1-e.hop)
				numbers.append(["damage",e.pos+Vector3.UP*height,e.pending_damage,e.hp<=0])
			e.pending_damage = 0.0
		if e.hp <= 0: _die(e)
	for pickup in drops.values(): _collect(pickup,dt)
	enemy_count = enemies.size()
	if enemies.has(boss_id):
		var b = enemies[boss_id]
		boss_ratio = clampf(b.hp/b.full,0,1)
		if not b.has("furious") and fury(b)>1.0:
			b.furious = true
			_lead_boss()
			_vfx("blast",b.pos,Rules.FIRE,6.0)
			if run_log: run_log.note("furious",{"name":b.title})
	# Append last so damage numbers never crowd out spell or death effects.
	events.append_array(numbers)
	if not events.is_empty():
		game.fx(events)
		events = []

func _process(dt):
	var frozen:bool = game.is_frozen() if game and game.has_method("is_frozen") else (game and game.paused and game.kind=="solo")
	if not game or game.mode != "playing" or frozen: return
	if not game.host:
		for group in [enemies,shots,fields,drops]:
			for item in group.values():
				item.pos = item.pos.lerp(item.goal,minf(1,dt*24))
		# Carry a leap through the gaps between snapshots.
		for e in enemies.values():
			if e.hop>0: e.hop = minf(1,e.hop+dt/Rules.LEAP_TIME)
		parade.draw_frame(dt)
	else: draw_between(Engine.get_physics_interpolation_fraction(),dt)

func hold():
	for e in enemies.values():
		e.from = e.pos
		e.from_hop = e.hop
	for group in [shots,fields,drops]:
		for item in group.values(): item.from = item.pos

# The host steps at 60 Hz. Draw everything part way from the last tick to this
# one, then put the real positions back.
func draw_between(part:float, dt:float):
	var moved := []
	var real := PackedVector3Array()
	var leapers := []
	for group in [enemies,shots,fields,drops]:
		var mobs := is_same(group,enemies)
		for item in group.values():
			if mobs and item.hop>0 and item.hop>item.get("from_hop",item.hop):
				leapers.append([item,item.hop])
				item.hop = lerpf(item.from_hop,item.hop,part)
			var to:Vector3 = item.pos
			var from:Vector3 = item.get("from",to)
			if from==to or from.distance_squared_to(to)>SNAP*SNAP: continue
			moved.append(item)
			real.append(to)
			item.pos = from.lerp(to,part)
			# The parade smooths sudden drops.
			if mobs and absf(from.y-to.y)>1.0: item.pos.y = to.y
	parade.draw_frame(dt)
	for i in moved.size(): moved[i].pos = real[i]
	for pair in leapers: pair[0].hop = pair[1]

func effect(data:Array):
	var arriving := 0.0
	for event in data:
		var kind = event[0]
		if kind == "boss":
			game.toast(event[1])
			game.sound("boss")
		elif kind == "cast":
			if event[1] == game.me: game.sound("cast")
		elif kind == "damage":
			parade.damage_number(event[1],event[2],event[3])
			if arriving==0: arriving = Rules.HP[Rules.GRUNT]*toughness(effective_time())*arrivals()
			carnage += event[2]/arriving
		elif kind == "combo":
			if game.elapsed >= combo_time:
				combo_time = game.elapsed + 1.4
				game.sound("combo")
				parade.caption(event[1],event[2])
		else:
			parade.burst(event)

func _vfx(kind:String, pos:Vector3, style:int, size:float, end:=Vector3.ZERO, spell:=-1):
	if events.size()>=36: return
	var event := [kind,pos,style,size,end]
	if spell>=0: event.append(spell)
	events.append(event)

# Check jumps relative to the ground under the target. On opposite
# sides of a hill the attacker and the target can be metres apart in Y.
func _clearance(id:int) -> float:
	var pos:Vector3 = game.players[id].position
	return pos.y-_height(pos)

func _flat(p:Vector3) -> Vector3:
	return Vector3(p.x,0,p.z)

func _is_busy(id:int) -> bool:
	return game.has_method("is_busy") and game.is_busy(id)

func _nearest(pos:Vector3,targets=null) -> int:
	var best := INF
	var target := -1
	var roster:Dictionary = game.players if targets==null else targets
	for id in roster:
		var p = roster[id]
		if p.hp<=0 or (targets==null and _is_busy(id)): continue
		var at:Vector3 = p.position
		var dist := at.distance_squared_to(pos)
		if dist < best:
			target = id
			best = dist
	return target

func _spawn_point(index:int, distance:float) -> Vector3:
	var roster := []
	for id in game.players:
		if game.players[id].hp > 0 and not _is_busy(id): roster.append(id)
	if roster.is_empty(): roster = game.players.keys()
	var center = _flat(game.players[roster[index%roster.size()]].position)
	var angle = index*2.399963 + rng.randf_range(-0.2,0.2)
	var pos = center + Vector3.FORWARD.rotated(Vector3.UP,angle)*distance
	if pos.length()>Grounds.spawn_limit: pos = center - center.normalized().rotated(Vector3.UP,rng.randf_range(-1,1))*distance
	return pos.limit_length(Grounds.spawn_limit)

# In front of a wizard on the move, and further out so the pack can be seen coming.
func _ambush_point(index:int,distance:float) -> Vector3:
	var roster:Array = game.players.keys().filter(func(id): return game.players[id].hp>0 and not _is_busy(id))
	if roster and SPAWN_AHEAD>0 and rng.randf()<SPAWN_AHEAD:
		var p_id:int = roster[index%roster.size()]
		var p = game.players[p_id]
		var way:Vector3 = habits.get(p_id,Vector3.ZERO)
		if way.length()>AHEAD_SPEED:
			return (_flat(p.position)+way.normalized().rotated(Vector3.UP,rng.randf_range(-0.8,0.8))*(distance+way.length()*0.6)).limit_length(Grounds.spawn_limit)
	return _spawn_point(index,distance)

# Where an enemy expects a wizard to be once the wind-up ends and the attack
# has covered the distance. Each attack misjudges it by its own amount.
func _guess(id:int,from:Vector3,windup:float,pace:float) -> Vector3:
	var start:Vector3 = game.players[id].position
	if AIM_LEAD<=0: return start
	var drift:Vector3 = habits.get(id,Vector3.ZERO)*AIM_LEAD*rng.randf_range(0.5,1.15)
	var at := start
	for i in 4: at = start+drift*(windup+minf(1.5,at.distance_to(from)/pace))
	return at

# Chasing enemies run at the wizard, each a little to its own side, and carry
# their momentum through turns instead of matching every step.
func _heading(e,delta:Vector3,dist:float,dt:float) -> Vector3:
	var straight := delta/maxf(dist,0.001)
	if TURN<=0: return straight
	var quirk := fposmod(e.id*0.618034,1.0)*2-1
	var wish := straight.rotated(Vector3.UP,quirk*0.5*smoothstep(3.0,14.0,dist))
	var way:Vector3 = e.get("way",wish)
	# Closer in they turn faster, so nobody ends up circling.
	var turn := TURN*(1+0.3*quirk)*(1+4.0/maxf(dist,1.0))*dt
	way = way.rotated(Vector3.UP,clampf(way.signed_angle_to(wish,Vector3.UP),-turn,turn)).normalized()
	e.way = way
	return way

func stage_time() -> float:
	return game.elapsed - stage_start

func effective_time() -> float:
	var late := maxf(0.0,stage_time()-STAGE_DURATION)*OVERTIME if last_call else 0.0
	return game.elapsed + rush_bonus + late

func swarming() -> bool:
	return SWARMS.any(func(at): return stage_time()>=at and stage_time()<at+SWARM_LENGTH)

func threat() -> float:
	return STAGE_DAMAGE[stage-1]*(1+SPICE_DAMAGE*spice)*_ripeness(effective_time())

func _ripeness(time:float) -> float:
	return 1.0+DAMAGE_GROWTH*time/60.0

func _cook_time() -> float:
	return maxf(effective_time(),COOK_TIME_FLOOR+COOK_STAGE*(stage-1))

# A boss left alive too long keeps getting angrier, so a weak build cannot win by circling.
func fury(e) -> float:
	return 1.0+FURY*maxf(0.0,game.elapsed-e.born-FURY_AFTER) if e.type>=Rules.BILL and e.has("born") else 1.0

# How much harder this enemy hits than threat() says.
func might(e) -> float:
	var early:float = _ripeness(_cook_time())/_ripeness(effective_time()) if e.type==Rules.COOK else 1.0
	return early*fury(e)

# Later stages bring far more kills, so a heart takes more of them.
func heart_every() -> int:
	return maxi(1,roundi(HEART_KILLS*(1+HEART_STAGE*(stage-1))))

func stage_value() -> int:
	return STAGE_VALUE[stage-1]

func enter_stage(number:int,time:float):
	stage = number
	stage_start = time
	for group in [enemies,shots,fields,drops,cells,fallen]: group.clear()
	ground.reset()
	parade.spell_fx.mop()
	fusion.reactions.clear()
	chains.reset()
	loyalty.reset()
	gravy.reset()
	paces.clear()
	habits.clear()
	arsenal.trails.clear()
	boss_id = -1
	boss_name = ""
	boss_ratio = 0.0
	enemy_count = 0
	last_call = false
	swarm = false
	next_bill_time = BILL_TIMES[0]
	next_spawn = time+2.0

func rush_tier() -> int:
	return maxi(1, 1 + int(effective_time() / 36.0))

func summon(type:=Rules.COOK):
	if enemies.has(boss_id): return
	_spawn_boss(type,_spawn_point(step,18))

# Later stages field more bosses, and each Double Order adds a Cook.
func summon_finals(near:Vector3,extra:=0):
	var types:Array = [[Rules.COOK],[Rules.COOK,Rules.BILL],[Rules.COOK,Rules.COOK]][stage-1].duplicate()
	for i in extra: types.append(Rules.COOK)
	var turn := rng.randf_range(0.0,TAU)
	for i in types.size():
		var offset := Vector3.FORWARD.rotated(Vector3.UP,turn+TAU*i/types.size())*12.0
		_spawn_boss(types[i],_flat(near+offset).limit_length(Grounds.spawn_limit),true)
	_lead_boss()

func finals_alive() -> bool:
	return enemies.values().any(func(e): return e.final)

# The health bar follows one boss at a time, and a final boss before Bill.
func _lead_boss():
	var bosses = enemies.values().filter(func(e): return e.has("title"))
	if bosses.is_empty():
		boss_id = -1
		boss_name = ""
		boss_ratio = 0.0
		return
	var lead = bosses[0]
	for boss in bosses:
		if boss.final and not lead.final: lead = boss
	boss_id = lead.id
	boss_name = ("Furious " if lead.has("furious") else "")+lead.title.trim_prefix("The " if lead.has("furious") else "")+("  ×%d"%bosses.size() if bosses.size()>1 else "")

func trial_left(index:int) -> int:
	return enemies.values().reduce(func(count,e): return count+int(e.get("trial",-1)==index),0)

func trigger_rush_horde(pos:Vector3,trial:=-1):
	rush_bonus += 30.0
	var types := [Rules.BRUTE, Rules.BRUTE, Rules.CHARGER, Rules.CHARGER, Rules.CHARGER, Rules.SPITTER, Rules.SPITTER, Rules.GRUNT, Rules.GRUNT, Rules.GRUNT, Rules.GRUNT]
	for i in types.size():
		if enemies.size() >= MAX_MOBS - 2: break
		var angle := TAU * i / types.size() + rng.randf_range(-0.15, 0.15)
		var at := _flat(pos + Vector3(sin(angle), 0, cos(angle)) * rng.randf_range(9.0, 15.0)).limit_length(Grounds.spawn_limit)
		var e := _spawn(types[i], at)
		if trial<0: continue
		e.trial = trial
		e.elite = true
		e.hp *= TRIAL_HP
		e.full = e.hp

func _spawn_boss(type:int,pos:Vector3,final:=type==Rules.COOK):
	var boss = _spawn(type,pos)
	boss.final = final
	boss.title = COOK_TITLES[stage-1] if type==Rules.COOK else "Bill the Grillmaster"
	boss_id = boss.id
	_lead_boss()
	events.append(["boss",boss.title+"!"])
	if run_log: run_log.note("boss",{"name":boss.title,"hp":roundi(boss.full),"final":final})
	round_number += 1

func _direct():
	if wave > 0:
		wave = maxi(wave, rush_tier())
		wave_ticks = maxi(0, roundi((STAGE_DURATION - stage_time()) * 60.0))
		if not last_call and stage_time() >= STAGE_DURATION:
			last_call = true
			if game.has_method("_announce"):
				game._announce("LAST CALL! It only gets worse. Beat the boss and move on!")
		if game.has_method("on_bill_defeated") and stage_time() >= next_bill_time and not enemies.has(boss_id):
			next_bill_time = BILL_TIMES[1] if next_bill_time<BILL_TIMES[1] else next_bill_time+300.0
			summon(Rules.BILL)
		var rising := swarming()
		if rising and not swarm and game.has_method("_announce"): game._announce("Swarm! Here they all come!")
		swarm = rising
	if game.elapsed < next_spawn: return
	# A fast wizard can leave an entire capped wave several hills behind.
	# Free distant slots only on spawn beats. Preserve bosses, ongoing
	# damage and any pursuer still close to a living teammate.
	for e in enemies.values():
		if e.type>=Rules.BILL or e.burn>0 or e.toxic>0 or e.has("trial"): continue
		var nearest = _nearest(e.pos)
		if nearest>=0 and game.players[nearest].position.distance_squared_to(e.pos)>STRAGGLER_RANGE*STRAGGLER_RANGE:
			if run_log: run_log.world.fled += 1
			enemies.erase(e.id)
	var stage = clampi(wave,1,24)
	var pack := _pack()
	var interval := _spawn_ticks()
	next_spawn = game.elapsed+interval/60.0
	# All grunts on this beat share the original pack's drops, in kill order.
	var rewards := {"remaining":0}
	for i in pack:
		if enemies.size()>=MAX_MOBS-1: break
		var roll = rng.randi_range(0,99)
		var type = Rules.GRUNT
		if stage>=7 and roll<12: type = Rules.BRUTE
		elif stage>=5 and roll<28: type = Rules.SPITTER
		elif stage>=3 and roll<48: type = Rules.CHARGER
		var enemy = _spawn(type,_ambush_point(serial,rng.randf_range(12,20)))
		if type==Rules.GRUNT:
			rewards.remaining += 1
			enemy.rewards = rewards
	# Leave space for the boss and upcoming packs even if the team kills nothing.
	# A squad's extra packs do not count, or they would crowd out this one near the end.
	var reserve = roundi(maxi(0,wave_ticks-1)/interval*pack/crowding()) if wave > 0 and wave_ticks < 1800 else pack
	var reinforce = pack if enemies.has(boss_id) else pack * 2
	for i in reinforce:
		if enemies.size()>=MAX_MOBS-1-reserve: break
		var distance = rng.randf_range(44,54) if i<pack else rng.randf_range(58,68)
		var grunt = _spawn(Rules.GRUNT,_spawn_point(serial,distance))
		grunt.rewards = rewards

func _pack() -> int:
	return 2+clampi(wave,1,20)*4/5

# Ticks between packs. Peers work it out too, from state they already have.
func _spawn_ticks() -> int:
	var pack := _pack()
	var packs := (25+11*clampi(wave,1,20)+pack/2)/pack
	var boss_slow := BOSS_SLOW if enemies.has(boss_id) else 1.0
	var rush:bool = last_call or (wave>0 and swarming())
	var call_mult := (0.55 if rush else 1.0)/(1+SPICE_SPAWNS*spice)/crowding()
	return maxi(12,floori((1800.0/packs)*spawn_interval*boss_slow*call_mult)+1)

# Enemies a second: one pack nearby and two more further out on each beat.
func arrivals() -> float:
	return _pack()*3*60.0/_spawn_ticks()

# How much tougher enemies are now than at the start of a run.
func toughness(time:float) -> float:
	return (1.0+time/GROWTH+pow(time/GROWTH_CURVE,2))*STAGE_HP[stage-1]*(1+SPICE_HP*spice)

# Each extra wizard brings more enemies. Pickups pay a smaller share to match, so a
# squad that keeps up levels as fast as one wizard would.
func crowding() -> float:
	return 1.0+SQUAD_SPAWNS*maxi(0,game.players.size()-1)

func _spawn(type:int,pos:Vector3) -> Dictionary:
	var t = _cook_time() if type == Rules.COOK else effective_time()
	var hp = Rules.HP[type]*toughness(t)
	if type == Rules.COOK:
		var h:int = int(game.get("heat")) if game.get("heat") != null else 0
		hp *= COOK_HP + COOK_HEAT * h
	# More of the others come instead, but there is only one boss to share.
	if type>=Rules.BILL: hp *= 1+BOSS_CROWD*(game.players.size()-1)
	if terrain.is_valid(): pos.y = _height(pos)
	var e = {"id":_id(),"type":type,"pos":pos,"hp":hp,"full":hp,"face":0.0,"born":game.elapsed,
		"action":Rules.WALK,"wind":0.0,"dash":0.0,"wait":rng.randf_range(0.3,1.35),
		"target":Vector3.ZERO,"phase":0,"hit":{},"final":false,"elite":false,
		"ice":0.0,"oil":0.0,"wet":0.0,"toxic":0.0,"burn":0.0,"flash":0.0,
		"burn_by":-1,"toxic_by":-1,"jolt_by":-1,
		"stuck":0.0,"venom":0.0,"heat":0.0,"shock":0.0,"goo":0.0,"jolt":0.0,"cold":0.0,"cube":0.0,"slip":0.0,"beat":0.0,"volt":0.0,"amp":0.0,"sap":0.0,"push":Vector3.ZERO,"avoid":Vector3.ZERO,"blocked":false,"candy":-1,
		"stagger":0.0,"air":0.0,"hop":0.0,"mark":-1,"pending_damage":0.0,"show_at":0}
	enemies[e.id] = e
	if run_log: run_log.spawned(e)
	return e

func _cell(pos:Vector3) -> Vector2i:
	return Vector2i(floori(pos.x/CELL),floori(pos.z/CELL))

func _index_enemies(mobs:Array):
	cells.clear()
	for e in mobs:
		var tile = _cell(e.pos)
		if not cells.has(tile): cells[tile] = []
		cells[tile].append(e)

# Both host movement and client prediction use the same upright bodies.
# Clip the step against the near edge of each body before moving against
# terrain. Only the host applies the shove to enemies.
func clip_motion(pos:Vector3,flat:Vector3,dt:float) -> Vector3:
	if enemies.is_empty(): return flat
	var travel := flat.length()*dt
	var reach:float = Player.BODY_RADIUS + Rules.SIZE[Rules.COOK]*MOB_RADIUS + travel
	# The host still has last tick's buckets. Clients have interpolated poses.
	var nearby := _in_cells(pos,reach) if game.host and enemies.size()>=45 and not cells.is_empty() else enemies.values()
	for e in nearby:
		var away:Vector3 = pos-e.pos
		var dy:float = away.y
		away.y = 0
		var size:float = Rules.SIZE[e.type]
		var contact := Player.BODY_RADIUS + MOB_RADIUS*size
		if away.length_squared() > (contact+travel)*(contact+travel): continue
		if e.get("hp",1.0)<=0: continue
		dy -= Rules.LEAP_HEIGHT*4*e.hop*(1-e.hop)
		if dy >= size*1.65 or dy <= -Player.BODY_HEIGHT: continue
		var distance := away.length()
		var normal := away/distance if distance>0.001 else flat.normalized()
		if normal==Vector3.ZERO: normal = Vector3.RIGHT
		# Resolve existing overlaps gently, without multiplying crowd knockback.
		var closing := flat.dot(normal)
		var minimum := minf(3.0,(contact-distance)/dt)
		if closing >= minimum: continue
		# At slide speeds a step can cross the tangent plane beside the
		# enemy without actually hitting it. Leave those near misses alone.
		if distance>contact:
			var closest := away + flat*minf(dt,-away.dot(flat)/flat.length_squared())
			if closest.length_squared()>=contact*contact: continue
		if e.type<Rules.BILL and flat.length_squared()>=Player.BREAKTHROUGH_SPEED*Player.BREAKTHROUGH_SPEED:
			if game.host and closing<0:
				# Part the crowd to either side of the path. Split exact head-ons by ID.
				var side := Vector3(-flat.z,0,flat.x).normalized()
				var offset := side.dot(away)
				if offset>0 or (offset==0 and e.id%2==0): side = -side
				# Repeated contact tops up the lateral impulse without stacking it.
				e.push += side*maxf(0,16.0-side.dot(e.push))
			continue
		flat += normal*(minimum-closing)
	return flat

# Preserve the order of the nine cells and the rotating sample within each.
const NEIGHBORS := [Vector2i(-1,-1),Vector2i(-1,0),Vector2i(-1,1),
	Vector2i(0,-1),Vector2i.ZERO,Vector2i(0,1),
	Vector2i(1,-1),Vector2i(1,0),Vector2i(1,1)]

func _separate(e,forward:Vector3) -> Vector3:
	e.blocked = false
	var pos:Vector3 = e.pos
	var size:float = Rules.SIZE[e.type]
	var id:int = e.id
	var sample := id + step / STEER_INTERVAL
	var tile := _cell(pos)
	var push := Vector3.ZERO
	for offset:Vector2i in NEIGHBORS:
		var bucket = cells.get(tile+offset)
		if not bucket: continue
		var count:int = bucket.size()
		var first := sample % count
		for i in mini(count,CELL_SAMPLES):
			var other:Dictionary = bucket[(first+i)%count]
			var at:Vector3 = other.pos
			var diff := pos-at
			var d2 := diff.length_squared()
			var reach:float = 0.57*(size+Rules.SIZE[other.type])
			if d2>=reach*reach or other.id==id or other.hp<=0: continue
			# Queue behind the front row without forcing every walker through it.
			if diff.dot(forward)<-0.35*reach: e.blocked = true
			if d2<0.000001:
				push += Vector3.RIGHT.rotated(Vector3.UP,id*2.399963)*5
			else:
				push += diff*(reach/sqrt(d2)-1)*9
	return push.limit_length(5)

const WALL_STEP := 1.0
const CLIMB_SPEED := 9.0

# Allow normal uphill attacks, but not contact through a steep ledge.
func _across_wall(origin:Vector3,target:Vector3,dist:float) -> bool:
	var rise := maxf(WALL_STEP,dist*0.9+0.3)
	return absf(target.y-origin.y)>rise and absf(_height(target)-origin.y)>rise

func _enemy_step(e,dt:float,targets=null):
	var start:Vector3 = e.pos
	var leaping:bool = e.action==Rules.LEAP
	_steer(e,dt,targets)
	if e.has("ledge"): return
	var floor_y := _height(e.pos)
	# Keep the feet on the outside of the wall until they reach the lip.
	if floor_y-start.y>WALL_STEP and not leaping:
		e.ledge = Vector3(e.pos.x,floor_y,e.pos.z)
		e.pos = start
		e.dash = 0.0
		e.wind = 0.0
		e.action = Rules.WALK
	else:
		e.pos.y = floor_y

func _steer(e,dt:float,targets=null):
	for status in STATUS:
		var remaining:float = e[status]
		if remaining!=0: e[status] = maxf(0,remaining-dt)
	if e.type>=Rules.BILL: e.sap = minf(e.full*BOSS_SAP,e.sap+e.full*BOSS_SAP*dt)
	if e.burn>0: statuses.hurt(e,e.burn_by,dt*e.heat,e.heat,Rules.FIRE,"fire")
	if e.toxic>0: statuses.hurt(e,e.toxic_by,dt*e.venom,e.venom,Rules.GAS,"poison")
	if e.jolt>0:
		e.jolt -= dt
		e.beat -= dt
		if e.beat<=0:
			e.beat = Ground.PULSE
			e.flash = 0.1
			var pulse:float = e.volt*e.amp*(Rules.SOAKED if e.wet>0 else 1.0)
			statuses.hurt(e,e.jolt_by,pulse,pulse,Rules.SHOCK,Book.SPELLS[Rules.SHOCK].id,"Chain")
	if e.hp<=0: return
	# Gently clear space around wizards who are busy opening a chest or picking a shrine boon.
	var busy_map = game.get("busy")
	if busy_map is Dictionary and not busy_map.is_empty():
		for bid in busy_map:
			var bp = game.players.get(bid)
			if not bp: continue
			var away := _flat(e.pos - bp.position)
			var d := away.length()
			if d < 5.0:
				var dir := away / d if d > 0.05 else Vector3.FORWARD.rotated(Vector3.UP, e.id * 1.618)
				e.pos = (e.pos + dir * (6.5 * dt)).limit_length(Grounds.mob_limit)
				e.pos.y = _height(e.pos)
	var id := _nearest(e.pos,targets)
	if id<0: return
	var p = game.players[id]
	var delta := _flat(p.position-e.pos)
	var dist := delta.length()
	var boss = e.type>=Rules.BILL
	if e.push!=Vector3.ZERO:
		e.erase("ledge")
		e.pos = (e.pos+e.push*dt).limit_length(Grounds.mob_limit)
		e.push = e.push.move_toward(Vector3.ZERO,dt*44)
	e.goo = maxf(0,e.goo-dt)
	e.slip = maxf(0,e.slip-dt)
	if e.cube<=0:
		e.cold = e.cold+dt*(2 if e.slip>0 else 1) if e.ice>0 else maxf(0,e.cold-dt*3)
		if e.cold>=Rules.ENCASE_COLD: encase(e)
	if boss and step%60==0: e.stagger = 0.0
	if e.cube>0:
		e.push = Vector3.ZERO
		# Ice holds a boss for at most 0.4 of any second.
		if boss:
			e.stagger += dt
			if e.stagger>=BOSS_HOLD: e.cube = 0.0
		return
	if e.stuck>0:
		e.stuck = maxf(0,e.stuck-dt)
		if not boss: return
	if e.shock>0:
		if not boss: return
		dt *= 0.55
	if e.has("ledge"):
		e.pos.y = move_toward(e.pos.y,e.ledge.y,CLIMB_SPEED*dt)
		if e.pos.y>=e.ledge.y:
			e.pos = e.ledge
			e.erase("ledge")
		return
	if e.action==Rules.LEAP:
		_leap(e,dt)
		return
	if e.dash>0:
		var dir = Vector3.FORWARD.rotated(Vector3.UP,e.face)
		e.pos = (e.pos+dir*dt*(30 if boss else 23)).limit_length(Grounds.mob_limit)
		for peer in game.players:
			var diff = game.players[peer].position-e.pos
			var reach := _flat(diff).length()
			if e.hit.has(peer) or reach >= (2.5 if boss else 1.15): continue
			if not _across_wall(e.pos,game.players[peer].position,reach) and _clearance(peer)<(3.2 if boss else 1.65):
				e.hit[peer] = true
				menace = e
				game.hurt(peer,Rules.DAMAGE[e.type]*might(e),dir*15+Vector3.UP*7)
		e.dash -= dt
		if e.dash<=0: e.action = Rules.WALK
		return
	if e.wind>0:
		e.wind -= dt
		if e.wind<=0: _attack(e)
		return
	e.wait -= dt*fury(e) # Warnings stay as long, only the rest between attacks shrinks.
	e.face = atan2(-delta.x,-delta.z)
	# Contact and ranged standoff only make sense on the same level.
	# Check the ground so jumping wizards don't pull enemies through them.
	var across_wall := _across_wall(e.pos,p.position,dist)
	if e.wait<=0 and not across_wall:
		var action = Rules.WALK
		if boss and dist<(COOK_LEAP if e.type==Rules.COOK else 45.0):
			if e.type==Rules.BILL: action = Rules.RUSH if dist>15 else Rules.WAVE
			else: action = Rules.LEAP if dist>22 or (dist>6.5 and rng.randf()<0.25) else Rules.FAN
		elif e.type==Rules.CHARGER and dist<13: action = Rules.RUSH
		elif e.type==Rules.SPITTER and dist<22: action = Rules.SPIT
		elif e.type==Rules.BRUTE and dist<3.5: action = Rules.SLAM
		elif dist<1.55: action = Rules.BITE
		if action!=Rules.WALK:
			e.action = action
			e.wind = Rules.WIND[action]
			e.target = p.position+Vector3.UP
			if AIM_LEAD>0 and action in [Rules.SPIT,Rules.FAN,Rules.RUSH]:
				# Committed from the first moment of the wind-up, so a late turn dodges it.
				e.target = _guess(id,e.pos,Rules.WIND[action],(30.0 if boss else 23.0) if action==Rules.RUSH else ENEMY_SHOT)+Vector3.UP
				e.face = atan2(e.pos.x-e.target.x,e.pos.z-e.target.z)
			if action==Rules.LEAP:
				# Mark the landing spot from the first moment of the wind-up.
				var path := _flat(_guess(id,e.pos,Rules.WIND[Rules.LEAP]+Rules.LEAP_TIME,INF)-e.pos)
				e.target = e.pos+path.limit_length(Rules.LEAP_REACH)
				var mark = _make_field(Rules.MARK,e.target,1,0,0.3,3.0)
				e.mark = mark.id if mark else -1
			return
	var speed:float = Rules.SPEED[e.type]+minf(3.6,effective_time()/285.0)
	if last_call and not boss: speed *= 1.2
	if e.goo>0: speed *= 0.46
	if e.oil>0: speed *= 0.75
	if e.wet>0: speed *= 0.82
	if e.slip>0: speed *= 1.18
	if e.ice>0: speed *= 0.55 if boss else 0.3
	if across_wall: speed = minf(speed,dist/maxf(dt,0.00001))
	elif e.type==Rules.SPITTER and dist<11: speed *= -0.4
	elif e.type==Rules.COOK and dist<11: speed *= -0.6
	elif boss and dist<2.3: speed = 0
	else:
		# Walking enemies stop at contact instead of pushing an idle wizard
		# backwards every tick. Rush attacks use their own movement above.
		var gap:float = dist-Player.BODY_RADIUS-MOB_RADIUS*Rules.SIZE[e.type]
		if gap < speed*dt: speed = maxf(0.0,gap/dt)
	var forward = delta.normalized()
	if speed>0 and not across_wall:
		forward = _heading(e,delta,dist,dt)
		if TURN>0:
			e.face = atan2(-forward.x,-forward.z)
			speed *= maxf(0.4,forward.dot(delta)/maxf(dist,0.001)) # Lose speed in a hard turn.
	if (step+e.id)%STEER_INTERVAL==0:
		e.avoid = _separate(e,forward*signf(speed))
	if e.blocked and not boss: speed = 0.0
	e.pos = (e.pos+(forward*speed+_flat(e.avoid))*dt).limit_length(Grounds.mob_limit)

# The Cook drops onto wherever his target stood when he crouched.
func _leap(e,dt:float):
	var mark = fields.get(e.mark)
	if e.air<=0:
		e.wind = maxf(0,e.wind-dt)
		if e.wind<=0:
			e.air = Rules.LEAP_TIME
			e.push = Vector3.ZERO
			e.leap = _flat(e.target-e.pos)/Rules.LEAP_TIME
	else:
		e.pos = (e.pos+e.leap*minf(dt,e.air)).limit_length(Grounds.mob_limit)
		e.air -= dt
		e.hop = clampf(1-e.air/Rules.LEAP_TIME,0,1)
		if e.air<=0:
			e.air = 0.0
			e.hop = 0.0
			e.action = Rules.WALK
			e.wait = Rules.RECOVERY[Rules.LEAP]
			_vfx("blast",e.pos,Book.SPELLS[Book.STONE_SHOT].style,Rules.LEAP_BLAST,Vector3.ZERO,Book.STONE_SHOT)
			for id in game.players:
				var diff:Vector3 = game.players[id].position-e.pos
				menace = {"type":e.type,"action":Rules.LEAP}
				if _flat(diff).length()<=Rules.LEAP_BLAST and _clearance(id)<1.25: game.hurt(id,Rules.SPECIAL[Rules.COOK]*might(e),_flat(diff).normalized()*9+Vector3.UP*6)
			fields.erase(e.mark)
			e.mark = -1
			return
	if mark: mark.radius = Rules.LEAP_BLAST*clampf(1-(e.wind if e.air<=0 else 0.0)/Rules.WIND[Rules.LEAP]*0.6-(e.air if e.air>0 else Rules.LEAP_TIME)/Rules.LEAP_TIME*0.4,0.05,1)

func _attack(e):
	var boss = e.type>=Rules.BILL
	var origin = e.pos+Vector3.UP*Rules.SIZE[e.type]*1.4
	var dir:Vector3 = (e.target-origin).normalized()
	e.wait = Rules.RECOVERY[e.action]
	match e.action:
		Rules.RUSH:
			e.dash = 0.8 if boss else 0.48
			e.hit.clear()
			return
		Rules.SPIT,Rules.FAN:
			for i in range(-Rules.BLADES,Rules.BLADES+1) if boss else [0]:
				_shoot(Rules.PAN if boss else Rules.GLOB,origin,dir.rotated(Vector3.UP,i*Rules.BLADE_STEP)*ENEMY_SHOT,might(e),-1)
		Rules.WAVE:
			# The sheet rises behind Bill. Its radius carries where the gaps fall.
			var ahead := Vector3.FORWARD.rotated(Vector3.UP,e.face)
			_make_field(Rules.FIRE_WAVE,e.pos-ahead*Rules.WALL_BEHIND,might(e),e.face,rng.randf_range(0,Rules.WALL_STEP),5.0)
		Rules.SLAM,Rules.BITE:
			var radius = Rules.reach(e.type,e.action)
			for id in game.players:
				var diff = game.players[id].position-e.pos
				var dist := _flat(diff).length()
				if dist>radius or _across_wall(e.pos,game.players[id].position,dist): continue
				if _clearance(id)<(1.25 if e.action==Rules.SLAM else 1.7):
					var away = _flat(diff).normalized()
					menace = e
					if e.action==Rules.BITE:
						# Keep rapid bites from juggling a trapped wizard above the crowd.
						game.hurt(id,Rules.DAMAGE[e.type],away*4+Vector3.UP*2,Rules.BITE_GRACE)
					else:
						game.hurt(id,Rules.DAMAGE[e.type],away*7+Vector3.UP*4)
			if e.action==Rules.SLAM:
				_vfx("blast",e.pos,Rules.PAN,radius)
	e.action = Rules.WALK

func size_for(id:int) -> float:
	var player = game.players.get(id)
	if not player or not player.get("build"): return 1.0
	return 1.0+0.01*player.build.stats.get("FamilySize",0)

# Speed beyond an ordinary run is spell power, up to a very good slide.
func _pace(id:int,p):
	var speed:float = _flat(p.velocity).length()
	var pace = paces.get(id)
	if pace==null or speed>=pace[0] or game.elapsed-pace[1]>COAST: paces[id] = [speed,game.elapsed]

func momentum(id:int,p) -> float:
	var rank:int = p.build.tomes.ranks.get(Build.Tomes.SPEED,0)
	return 1.0+Build.Tomes.surge(rank,paces[id][0]) if rank and paces.has(id) else 1.0

# Thick Bun: health beyond what the wizard started with is spell power.
func heft(p) -> float:
	return 1.0+HEALTH_POWER*maxf(0.0,p.max_hp-p.base_hp) if p.build.tomes.ranks.has(Build.Tomes.HEALTH) else 1.0

# Every heal a wizard earns comes through here. Revives and new health do not.
func heal(id:int,amount:float,fills:=true,source:=""):
	var p = game.players.get(id)
	if not p or p.hp<=0: return
	if run_log:
		var gained := minf(amount,p.max_hp-p.hp)
		run_log.healed(id,source,gained,amount-gained)
	p.hp = minf(p.max_hp,p.hp+amount)
	if fills: gravy.fill(id,p,amount)

func cast_power(id:int,p,tier:int) -> float:
	var power:float = p.power*(1+TIER_POWER*(tier-1))*momentum(id,p)*heft(p)
	var stats = p.build.stats
	if stats.has("CritChance") and rng.randf()*100<stats.CritChance: power *= Rules.CRIT
	return power

# A wizard riding faster than their own shots would run into them. Add only
# the part of their speed that points along the shot, so it still flies true.
func shot_speed(p,dir:Vector3) -> float:
	return SHOT_SPEED+maxf(0.0,_flat(p.velocity).dot(dir))

# Host-only pulses for living, active wizards. Each rig can share or combine
# effects. Callbacks inherit the caster as culprit, just like spells.
const PASSIVE_INTERVAL := 12

func _passive_step(id:int,p):
	var perks := Progress.passives(p.get("hero"))
	if perks.has("soak_radius"): _soak_nearby(p,perks.soak_radius)
	if perks.has("trail_radius"): _water_trail(id,p,perks.trail_radius)

func _soak_nearby(p,radius:float):
	for nearby in _near(p.position,radius):
		if nearby.pos.distance_squared_to(p.position)<radius*radius: nearby.wet = maxf(nearby.wet,1.0)

func _water_trail(id:int,p,radius:float):
	var motion := _flat(p.velocity)
	if motion.length_squared()<1.0 or fields.size()>=MAX_FIELDS: return
	if p is CharacterBody3D:
		if not p.is_on_floor(): return
	elif _clearance(id)>0.1: return
	var behind:Vector3 = p.position-motion.normalized()*0.85
	# Never top up another spill or wash away a hazard with free water.
	if ground.around(behind,0.25).is_empty():
		ground.pour(Rules.WATER,behind,radius,1.0,1.2)

func _cast_step(id:int,p,dt:float,cmd:Dictionary):
	culprit = id
	_pace(id,p)
	if step%PASSIVE_INTERVAL==0: _passive_step(id,p)
	var muzzle:Vector3 = p.position+Vector3.UP*1.17
	var kit = p.build
	var timers = automatic.get(id,[])
	var nearest = null
	var sight = null
	while timers.size()<kit.held.size(): timers.append(0.0)
	for i in kit.held.size():
		timers[i] -= dt
		if timers[i]>0: continue
		var hand:int = kit.aimed.find(i)
		if hand>=0:
			if not (cmd.get("cast",0) & (1<<hand)): continue
			if sight==null: sight = _sight(p)
		var slot = kit.held[i]
		var delay := 0.0
		if slot.x<0:
			delay = _fuse_step(id,p,muzzle,-1-slot.x,hand,sight)
			timers[i] = delay
			if delay>0: events.append(["cast",id])
			continue
		for spell in Build.components(slot):
			if spell==Book.BACKSPLASH: continue
			var target = null
			if hand>=0:
				target = sight.target
				if target and target.hp<=0: target = null
			elif kit.stats.has("OilSense") or kit.stats.has("StormSense") or kit.stats.has("Volley"):
				target = _auto_target(muzzle,spell,kit.stats)
			else:
				if not nearest or nearest.hp<=0: nearest = _target(muzzle)
				target = nearest
			if not target and hand<0: continue
			var power := cast_power(id,p,slot.y)
			arsenal.tier = slot.y
			var heading:Vector3 = _lead(muzzle,target,shot_speed(p,muzzle.direction_to(_center(target)))) if target else muzzle.direction_to(sight.point)
			var caster:int = -2-id if hand<0 else id
			if spell>Rules.GAS:
				arsenal.carry = _flat(p.velocity)
				var accepted:bool = arsenal.cast(self,id,p,spell,muzzle,muzzle.direction_to(_center(target)) if target else heading,target,power,sight.point if hand>=0 else null)
				arsenal.carry = Vector3.ZERO
				if not accepted: continue
			elif spell==Rules.SHOCK and not target:
				if not _shock_ground(p,muzzle,sight.point,power,id): continue
			elif spell==Rules.SHOCK:
				var struck := {}
				_chain(p,muzzle,target,power,struck,id)
				if twin:
					var other = _target(muzzle,TARGET_RANGE,struck)
					if other: _chain(p,muzzle,other,power*Rules.SECOND_SHOT,struck,id)
			else:
				var speed := shot_speed(p,heading)
				_shoot(spell,muzzle,heading*speed,power,caster)
				if spell==Rules.GAS: _shoot(spell,muzzle,heading.rotated(Vector3.UP,-0.18)*speed,power*Rules.SECOND_SHOT,caster)
				if twin: _shoot(spell,muzzle,heading.rotated(Vector3.UP,0.16)*speed,power*Rules.SECOND_SHOT,caster)
			delay = maxf(delay,Book.cooldown(spell,p.haste*(1+Book.TIER_SPEED*(slot.y-1))))
		arsenal.tier = 1
		timers[i] = delay
		if delay>0: events.append(["cast",id])
	automatic[id] = timers

# Fused spells act as one. Returns the cooldown, or zero when nothing was cast.
func _fuse_step(id:int,p,muzzle:Vector3,recipe:int,hand:int,sight) -> float:
	var target = sight.target if hand>=0 else _target(muzzle)
	if target and target.hp<=0: target = null
	if not target and hand<0: return 0.0
	var power:float = p.power*MASTER_POWER*momentum(id,p)*heft(p)
	if p.build.stats.has("CritChance") and rng.randf()*100<p.build.stats.CritChance: power *= Rules.CRIT
	var at:Vector3 = target.pos if target else sight.point
	if not fusion.cast(id,p,recipe,at,power): return 0.0
	if twin and recipe<=Fusion.PLATTER:
		var other := fusion.spread(at,1,TARGET_RANGE,Fusion.BLAST)
		if other: fusion.cast(id,p,recipe,other[0].pos,power*Rules.SECOND_SHOT)
	return Fusion.cooldown(recipe,p.haste)

# What the crosshair covers. The ray matches the camera's shoulder offset, so
# it starts beside the wizard and ignores enemies between camera and wizard.
func _sight(p) -> Dictionary:
	var aim:Vector3 = p.aim
	var right := aim.cross(Vector3.UP).normalized()
	var eye:Vector3 = p.position+Vector3.UP*Player.CAMERA_PIVOT+right*Player.CAMERA_REST.x+right.cross(aim)*Player.CAMERA_REST.y
	var reach := 0.0
	while reach<TARGET_RANGE:
		reach += 0.5
		var spot := eye+aim*reach
		if spot.y<=_height(spot): break
	var point := eye+aim*reach
	point.y = maxf(point.y,_height(point))
	var target = null
	var best := INF
	for e in enemies.values():
		if e.hp<=0: continue
		var offset:Vector3 = _center(e)-eye
		var along := offset.dot(aim)
		# Feet meet the ground before the body does, hence the extra depth.
		if along<=0 or along>reach+2: continue
		var miss:float = (offset-aim*along).length()/(Rules.SIZE[e.type]+0.3+along*0.035)
		if miss>1: continue
		# Prefer the closest match to the crosshair, then the nearer body.
		var score:float = miss+along*0.03
		if score<best:
			best = score
			target = e
	return {"point":point,"target":target}

func _auto_target(origin,spell,stats):
	var oil = spell==Rules.FIRE and stats.has("OilSense")
	var wet = spell==Rules.SHOCK and stats.has("StormSense")
	var cluster = spell in [Rules.GREASE,Book.TORNADO] and stats.has("Volley")
	if not (oil or wet or cluster): return _target(origin)
	var best = null
	var score = INF
	for e in enemies.values():
		var distance = origin.distance_to(_center(e))
		if distance>=TARGET_RANGE or e.hp<=0: continue
		if (oil and e.oil>0) or (wet and e.wet>0): distance -= TARGET_RANGE
		if cluster: distance -= cells.get(_cell(e.pos),[]).size()*4
		if distance<score:
			score = distance
			best = e
	return best

func _center(e) -> Vector3:
	return e.pos+Vector3.UP*Rules.SIZE[e.type]

# Only query buckets between the movement pass and death cleanup.
func _near(origin:Vector3,radius:float) -> Array:
	if not indexed or enemies.size()<45 or radius>10: return enemies.values()
	return _in_cells(origin,radius)

func _in_cells(origin:Vector3,radius:float) -> Array:
	var extent = Vector3.ONE*radius
	var lo = _cell(origin-extent)
	var hi = _cell(origin+extent)
	var result := []
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			var bucket = cells.get(Vector2i(x,z))
			if bucket: result.append_array(bucket)
	return result

func _target(origin:Vector3,reach:=TARGET_RANGE,skip:Dictionary={}):
	var target = null
	var best := reach*reach
	for e in _near(origin,reach):
		if e.hp<=0 or skip.has(e.id): continue
		var score = origin.distance_squared_to(e.pos+Vector3.UP*Rules.SIZE[e.type])
		if score<best:
			best = score
			target = e
	return target

func _lead(origin:Vector3,e,speed:=SHOT_SPEED) -> Vector3:
	var d = _center(e)-origin
	if e.wind<=0 and e.cube<=0 and d.length()>4:
		d += Vector3.FORWARD.rotated(Vector3.UP,e.face)*Rules.SPEED[e.type]*(0.3 if e.ice>0 else 1.0)*d.length()/speed
	return d.normalized()

func _shoot(type:int,pos:Vector3,velocity:Vector3,power:float,owner_id:int):
	if shots.size()>=MAX_SHOTS: return null
	var id = _id()
	shots[id] = {"id":id,"type":type,"pos":pos,"vel":velocity,"power":power,"caster":owner_id,"tier":arsenal.tier,
		"life":2.4 if owner_id==-1 else 0.86,"free":loyalty.active}
	return shots[id]

func _fly(s,dt:float):
	culprit = -2-s.caster if s.caster<-1 else s.caster
	var start = s.pos
	if s.get("spell",-1)==Book.DISCUS: arsenal.redirect(self,s,dt)
	s.life -= dt
	s.pos += s.vel*dt
	var ground = _height(s.pos)
	var impact = s.life<=0 or s.pos.y<ground+0.12 or s.pos.length()>Grounds.shot_limit
	if s.caster==-1:
		for id in game.players:
			var p = game.players[id]
			if p.hp<=0: continue
			var center = p.position+Vector3.UP*0.95
			var diff = center-Geometry3D.get_closest_point_to_segment(center,start,s.pos)
			diff.y *= 0.7
			if diff.length() < (1.12 if s.type==Rules.PAN else 0.84):
				menace = {"type":Rules.COOK if s.type==Rules.PAN else Rules.SPITTER,"action":Rules.FAN if s.type==Rules.PAN else Rules.SPIT}
				var hit:bool = game.hurt(id,Rules.DAMAGE[Rules.COOK if s.type==Rules.PAN else Rules.SPITTER]*s.power,s.vel.normalized()*6)
				if hit and s.type==Rules.GLOB: self.ground.afflict(id,"toxic",1.3)
				impact = true
				break
		if impact:
			if s.type==Rules.PAN:
				_vfx("blast",s.pos,Book.SPELLS[Book.DISCUS].style,1.0,Vector3.ZERO,Book.DISCUS)
			else:
				_vfx("blast",s.pos,s.type,1.0)
			# Spit leaves a small pool of acid, as long as spells have room.
			if s.type==Rules.GLOB and s.pos.y-ground<1.6 and fields.size()<MAX_FIELDS*2/3:
				self.ground._drop(Rules.ACID,s.pos,1.2,0.6,3.0,true)
	else:
		var victim = null
		var special:bool = s.has("spell")
		# Broad phase covers the swept segment plus the largest hitbox.
		var width:float = s.get("width",0.3)
		var margin := Vector3.ONE*(0.8*Rules.SIZE[Rules.COOK]+width)
		var lo = _cell(start.min(s.pos)-margin)
		var hi = _cell(start.max(s.pos)+margin)
		var nearest := INF
		var contact:Vector3 = s.pos
		for x in range(lo.x,hi.x+1):
			for z in range(lo.y,hi.y+1):
				var bucket = cells.get(Vector2i(x,z))
				if bucket == null: continue
				for e in bucket:
					if e.hp<=0 or (special and s.hit.has(e.id)): continue
					var center = e.pos+Vector3.UP*Rules.SIZE[e.type]
					var point = Geometry3D.get_closest_point_to_segment(center,start,s.pos)
					var radius = 0.8*Rules.SIZE[e.type]+width
					if center.distance_squared_to(point)<radius*radius and start.distance_squared_to(point)<nearest:
						nearest = start.distance_squared_to(point)
						victim = e
						contact = point
						impact = true
		s.pos = contact
		if impact:
			s.pos.y = maxf(s.pos.y,ground+0.1)
			arsenal.tier = s.tier
			loyalty.active = s.free
			var spent := true
			if special: spent = arsenal.contact(self,s,victim) or s.life<=0
			else: _impact(s.type,s.pos,s.power,s.caster,s.get("visual",-1))
			arsenal.tier = 1
			loyalty.active = false
			if not spent: return
	if impact: shots.erase(s.id)

# Set a body alight. Oil burns hotter and longer. Water has to dry off first.
# Any flame thaws.
func scorch(e,power:float,bonus:=0.0,time:=2.5):
	thaw(e)
	if e.wet>0:
		e.wet = maxf(0,e.wet-0.8)
		return
	var heat := Rules.BURN*power+bonus
	if e.oil>0:
		heat *= Rules.BURN_OIL
		time *= 1.6
	if e.burn<=0 or heat>=e.heat:
		e.heat = heat
		e.burn_by = culprit
	e.burn = maxf(e.burn,time)

# Poison keeps the stronger dose and whoever gave it.
func poison(e,time:float,venom:float):
	if e.toxic<=0 or venom>=e.venom: e.toxic_by = culprit
	e.toxic = maxf(e.toxic,time)
	e.venom = maxf(e.venom,venom)

func thaw(e):
	e.ice = 0.0
	e.cube = 0.0
	e.cold = 0.0

func chill(e,time:float,stats={}):
	time *= (1.3 if e.wet>0 else 1.0)*(1+stats.get("ChillPotency",0)*0.01)
	e.burn = 0.0
	e.ice = maxf(e.ice,time)
	if e.cube<=0: e.cold += time*0.25

func encase(e,time:=Rules.ENCASE_HOLD):
	if e.type>=Rules.BILL:
		if e.air>0 or e.stagger>=BOSS_HOLD: return
		time *= 0.25
	e.cube = maxf(e.cube,time)
	e.ice = maxf(e.ice,time)
	e.burn = 0.0
	e.cold = 0.0
	_vfx("blast",_center(e),Rules.SNOW,Rules.SIZE[e.type])

# Heavy hits break frozen bodies for double damage, or triple when encased.
func crack(e,hit:float,power:float,spell:int,player) -> float:
	if spell not in Book.SHATTERS or (e.ice<=0 and e.cube<=0): return hit
	var solid:bool = e.cube>0
	thaw(e)
	_shatter(e.pos,power,solid,1.0+0.01*player.build.stats.get("FamilySize",0) if player else 1.0)
	var bonus := 0.0
	if player: bonus = player.build.stats.get("ShatterDamage",0)+(5 if player.get("hero")==3 else 0)
	return hit*(Rules.FROZEN if solid else Rules.CHILLED)+bonus*power

func burn_bonus(actor) -> float:
	if not actor: return 0.0
	return actor.build.stats.get("BurnDamage",0)+(2 if actor.get("hero")==2 else 0)

func _impact(spell:int,pos:Vector3,power:float,caster:int,visual:=-1):
	# Negative IDs below -2 retain automatic cast ownership without blast jumping.
	var owner_id := -caster-2 if caster < -2 else caster
	var actor = game.players.get(owner_id)
	var hero = actor.get("hero") if actor else 0
	var stats = actor.build.stats if actor and actor.get("build") else {}
	var scale_factor:float = 1.0+0.01*stats.get("FamilySize",0)
	var radius:float = Book.REACH[spell]+stats.get("BlastRadius",0)
	var damage:float = power*Book.DAMAGE[spell if visual<0 else visual]
	var ignite = false
	var top:bool = arsenal.tier>=5
	match spell:
		Rules.FIRE: if arsenal.tier>=3: radius += 1.0
		Rules.WATER: if top: radius *= 1.8
		Rules.SNOW: if top: radius *= 1.7
	radius *= scale_factor
	_vfx("blast",pos,spell,radius,Vector3.ZERO,visual)
	if spell==Rules.SNOW:
		ground.chill_area(pos,radius)
		if top: ground.pour(Rules.ICE,pos,3.6*scale_factor,power,5.0)
	if spell in [Rules.GAS,Rules.GREASE,Rules.WATER]:
		var depth:float = 1+stats.get("FluidDepth",0)*0.01
		var spread:float = Book.REACH[spell]*sqrt(depth)*scale_factor
		if spell==Rules.WATER and top: spread *= 1.8
		if visual==Book.BACKSPLASH: spread *= 0.4
		var strength := power
		if spell==Rules.GAS:
			strength *= 1+stats.get("AcidPotency",0)*0.01
		ground.pour(Rules.ACID if spell==Rules.GAS else spell,pos,spread*(0.7 if spell==Rules.GAS else 1.0),strength,4.2*depth*(1.3 if hero==1 else 1.0))
		if spell==Rules.GREASE and top:
			if visual==Book.BACKSPLASH: ground.burn_area(pos,spread,power)
			else: ground.seep(spell,pos,spread*0.6,15.0,strength)
	if spell==Rules.FIRE:
		if top: ground.pour(Rules.INFERNO,pos,2.2*scale_factor,power,3.5)
		ignite = ground.burn_area(pos,radius,power)
	for e in _near(pos,radius+2):
		if e.hp<=0 or _center(e).distance_to(pos)>radius+Rules.SIZE[e.type]*0.6: continue
		var hit = damage
		match spell:
			Rules.FIRE:
				ignite = ignite or (e.oil>0 and e.wet<=0)
				scorch(e,power,burn_bonus(actor))
			Rules.GREASE: e.oil = 5.0
			Rules.WATER:
				e.burn = 0.0
				e.oil = 0.0
				e.wet = 5.0+stats.get("SoakDuration",0)/60.0
				if actor and actor.get("ranks"): e.wet += 0.2*actor.ranks[Progress.TOWEL]
			Rules.SNOW: chill(e,3.0,stats)
			Rules.GAS:
				e.toxic = 3.0
				e.venom = power*Rules.POISON*(1+stats.get("AcidPotency",0)*0.01)
				e.toxic_by = owner_id
		_damage(e,hit,pos,spell,owner_id)
		if spell==Rules.FIRE and arsenal.tier>=3: e.push *= 1.8
	if spell==Rules.FIRE and stats.has("OilResidue"):
		ground.pour(Rules.GREASE,pos,Book.REACH[Rules.GREASE]*scale_factor,power,4.2)
	if ignite:
		chains.start(owner_id,Rules.FIRE,spell,pos,damage)
		events.append(["combo","FLAMBÉ!",pos])
	if spell==Rules.FIRE and (caster>=0 or ignite):
		for id in game.players:
			var p = game.players[id]
			var delta = p.position-pos
			if p.hp>0 and delta.length()<3.6 and delta.y>=-0.7 and p.velocity.y<12:
				game.boost(id,_flat(delta).normalized()*8+Vector3.UP*(18-p.velocity.y))

# Solid blocks throw shards into the crowd around them.
func _shatter(pos:Vector3,power:float,solid:bool,extent:=1.0):
	events.append(["combo","SHATTER!",pos])
	_vfx("shard",pos+Vector3.UP,Rules.SNOW,(3 if solid else 1.8)*extent)
	if not solid: return
	for e in _near(pos,3.4*extent):
		var dist = pos.distance_to(e.pos)
		if dist>0 and dist<3.4*extent: _damage(e,power*Rules.SHARDS,pos)

# Statuses and ground wear a boss down by at most a small share of its health a second.
static var BOSS_SAP := Rules.Balance.rule("boss_status_cap")
const BOSS_HOLD = 0.4
func _drain(e,amount:float,source:String,kind:="",by:=-1):
	if e.hp<=0: return
	if e.type>=Rules.BILL:
		amount = minf(amount,e.sap)
		e.sap -= amount
	var lost := _lose_hp(e,amount,false)
	if run_log and lost>0: run_log.dealt(by,"shock" if kind else {"fire":"burn"}.get(source,source),lost,amount-lost,e)
	if e.hp<=0:
		e.source = source
		if kind: e.kind = kind

# Root a body and run current through it for a moment.
func jolt(e,volt:float,amp:float,time:float):
	if e.jolt<=0:
		e.beat = 0.0
		e.volt = 0.0
	if volt*amp>=e.volt*e.amp:
		e.volt = volt
		e.amp = amp
		e.jolt_by = culprit
	e.jolt = maxf(e.jolt,time)
	e.shock = maxf(e.shock,time+0.05)

func amps(stats,power:float) -> float:
	return Rules.JOLT*power+stats.get("ChargeDamage",0)*0.5

# Group continuous damage over a quarter second. A direct hit or death
# releases the total immediately, including any earlier hits this tick.
func _lose_hp(e,amount:float,direct:bool) -> float:
	var lost := maxf(0,minf(amount,e.hp))
	e.hp -= amount
	if lost<=0: return 0.0
	if direct:
		damage_dealt += lost
		e.show_at = step
	elif roundi(e.pending_damage)==0 and step>e.show_at:
		e.show_at = step+14
	e.pending_damage += lost
	return lost

# Only primary hits carry an owner. The previous hit can be a teammate's,
# but the finishing wizard supplies the bonus. Status ticks never count.
func _damage(e,amount:float,from:Vector3,spell:=-1,owner_id:=-1):
	if owner_id>=0 and spell>=0 and amount>0 and e.hp>0 and game.players.has(owner_id):
		var stats = game.players[owner_id].build.stats
		var streak:int = e.streak if game.elapsed-e.get("last_time",-INF)<=STREAK_TIME else 0
		if stats.has("DoubleDip"): amount *= 1+stats.DoubleDip*0.01*streak
		e.streak = mini(streak+1,STREAK)
		e.last_time = game.elapsed
		if stats.has("TheWorks"): amount *= statuses.works(e,stats.TheWorks,true)
		if amount>=e.hp and stats.has("ChainReaction"):
			chains.start(owner_id,chains.SPLASH,spell,e.pos,amount)
		loyalty.punch(owner_id,spell,e)
	if e.hp>0 and amount>=e.hp and spell>=0:
		e.source = Book.SPELLS[spell].id
		e.kind = Book.SPELLS[spell].kind
	var lost := _lose_hp(e,amount,true)
	if run_log and lost>0: run_log.dealt(owner_id if owner_id>=0 else culprit,blame if blame else (Book.SPELLS[spell].title if spell>=0 else "ice shards"),lost,amount-lost,e)
	e.flash = 0.1
	if e.type<Rules.BILL and e.wind<=0 and e.cube<=0:
		e.push = _flat(e.pos-from).normalized()*4/Rules.SIZE[e.type]

# Resolve every link on the host. Each arc carries both endpoints so even
# a lethal strike is visible after the victim disappears from a snapshot.
func _chain(caster, muzzle:Vector3, first, power:float, struck:Dictionary,owner_id:=-1):
	if owner_id<0: owner_id = game.players.find_key(caster) if caster in game.players.values() else -1
	var scale_factor := size_for(owner_id)
	var soaked := false
	var target = first
	var start := muzzle
	var share := 1.0
	# Animation affects only the visible bolt, never damage or targeting.
	var source:Vector3 = caster.wand_tip() if caster is Node3D and not loyalty.active else muzzle
	var links:int = Rules.ARC_TARGETS if arsenal.tier<5 else Rules.ARC_TARGETS_TOP
	for i in links:
		var end := _center(target)
		struck[target.id] = true
		var stats = caster.build.stats if caster.get("build") else {}
		var hit:float = (Book.DAMAGE[Rules.SHOCK]+stats.get("ChargeDamage",0))*power*share
		if target.get("charged",0)>game.elapsed: hit += stats.get("OverloadDamage",0)
		target.charged = game.elapsed+2+stats.get("ChargeLinger",0)
		_damage(target,hit,start,Rules.SHOCK,owner_id)
		var amp := amps(stats,power)
		var linked := ground.electrify(target.pos,0.5,share,amp,stats.get("ChargeLinger",0)*0.2)
		jolt(target,share,amp,Ground.CHARGE_TIME*0.9)
		if target.wet>0 or linked>0:
			soaked = true
			if stats.has("ChainReaction"): chains.start(owner_id,Rules.SHOCK,Rules.SHOCK,target.pos,hit)
		_vfx("arc",source,Rules.SHOCK,share,end)
		if i+1==links: break
		start = end
		source = end
		share = maxf(Rules.ARC_FLOOR,share*Rules.ARC_FALLOFF)
		target = _target(start,Book.REACH[Rules.SHOCK]*scale_factor,struck)
		if not target: break
	if soaked: events.append(["combo","HIGH VOLTAGE!",_center(first)])

# An aimed bolt can also set off a puddle with nobody under the crosshair.
func _shock_ground(caster,muzzle:Vector3,point:Vector3,power:float,owner_id:=-1) -> bool:
	if muzzle.distance_to(point)>TARGET_RANGE: return false
	var stats = caster.build.stats
	if not ground.electrify(point,0.6,1.0,amps(stats,power),stats.get("ChargeLinger",0)*0.2): return false
	if stats.has("ChainReaction"): chains.start(owner_id,Rules.SHOCK,Rules.SHOCK,point,Book.DAMAGE[Rules.SHOCK]*power)
	_vfx("arc",caster.wand_tip() if caster is Node3D else muzzle,Rules.SHOCK,1.0,point)
	return true

func _field(type:int,pos:Vector3,power:float,face:=0.0):
	if type==Rules.FIRE_WAVE: return _make_field(type,pos,power,face,0.0,5.0)
	return ground.pour(type,pos,Book.REACH[Rules.GREASE if type==Rules.INFERNO else type],power,4.2)

func _make_field(type:int,pos:Vector3,power:float,face:float,radius:float,life:float):
	if fields.size()>=MAX_FIELDS:
		if type==Rules.BLOOD: return null
		# Stains and fumes make way before anything somebody poured.
		var oldest = ground.stain()
		if oldest==null:
			for id in fields:
				if not Ground.is_puddle(fields[id].type): continue
				oldest = fields[id]
				break
		if oldest!=null: ground.remove(oldest)
		if fields.size()>=MAX_FIELDS: return null
	var id = _id()
	fields[id] = {"id":id,"type":type,"pos":_flat(pos)+Vector3.UP*_height(pos),"face":face,"power":power,
		"tier":arsenal.tier,"radius":radius,"full":radius,"life":life,"tick":0.0,"hit":{},
		"charge":0.0,"fuse":0.0,"beat":0.0,"volt":0.0,"amp":0.0,"warm":0.0,"cold":0.0,"vent":0.0,"hot":1.0,
		"by":culprit,"spark":-1}
	ground.added(fields[id])
	return fields[id]

func _field_step(f,dt:float):
	culprit = f.get("owner",f.by)
	f.life -= dt
	if f.life<=0:
		ground.dried(f)
		return
	if f.type>=Arsenal.OBJECT:
		arsenal.tier = f.tier
		if f.has("fused"): fusion.step(f,dt)
		else: arsenal.step(self,f,dt)
		arsenal.tier = 1
		return
	if f.type==Rules.MARK: return
	if f.type==Rules.FIRE_WAVE:
		var ahead := Vector3.FORWARD.rotated(Vector3.UP,f.face)
		var across := Vector3.RIGHT.rotated(Vector3.UP,f.face)
		f.pos += ahead*dt*Rules.WALL_SPEED
		f.pos.y = _height(f.pos)
		if step%4==0:
			for puddle in ground.around(f.pos,Rules.WALL):
				var away := _flat(puddle.pos-f.pos)
				if absf(away.dot(ahead))>puddle.radius or not Ground.FUEL.has(puddle.type): continue
				if not Rules.gap(away.dot(across),f.radius): ground.ignite(puddle,1.0,true)
		for id in game.players:
			var diff = game.players[id].position-f.pos
			var delta = _flat(diff)
			var along := delta.dot(across)
			if f.hit.has(id) or absf(delta.dot(ahead))>1.0 or absf(along)>Rules.WALL or _clearance(id)>1.4: continue
			if Rules.gap(along,f.radius): continue
			var amount:float = Rules.SPECIAL[Rules.BILL]*f.power*Progress.passives(game.players[id].get("hero")).get("fire_taken",1.0)
			if game.players[id].get("ranks"):
				amount *= maxf(0,1-0.005*game.players[id].ranks[Progress.MITTS]-game.players[id].build.stats.get("FireResistance",0)*0.01)
			menace = {"type":Rules.BILL,"action":Rules.WAVE}
			if game.hurt(id,amount,ahead*10+Vector3.UP*5): ground.afflict(id,"burn",3.0)
			f.hit[id] = true
		return
	ground.step(f,dt)

func _die(e):
	if run_log: run_log.killed(e)
	enemies.erase(e.id)
	kills += 1
	record("kills")
	if e.elite: game.on_elite_defeated()
	if e.has("trial"): fallen[e.trial] = e.pos
	if e.has("source"): record(e.source)
	if e.has("kind"): record(e.kind)
	# Sausages eat what they kill.
	var eaten:bool = e.get("source","")==Book.SPELLS[Book.NECROMANCY].id
	if not eaten: _bleed(e)
	fusion.died(e)
	statuses.spread(e)
	culprit = e.toxic_by
	# Top tier kraut passes on everything, however little is left.
	var plague:bool = e.toxic>0 and game.players.values().any(func(p): return Vector2i(Book.ACID_SPRAY,5) in p.build.held)
	if e.toxic>0.75 or plague:
		# Corrosion jumps to whoever stands close, and the body lets out its gas.
		var reach := 3.0
		for actor in game.players.values(): reach = maxf(reach,3.0+actor.build.stats.get("Virulence",0))
		for near in _near(e.pos,reach):
			if near.hp<=0 or near.pos.distance_squared_to(e.pos)>=reach*reach: continue
			poison(near,e.toxic if plague else e.toxic*0.5,e.venom if plague else e.venom*statuses.fade(e.toxic_by))
		ground._drop(Rules.GAS,e.pos,1.4,1.0,2.0)
	culprit = e.burn_by
	if e.burn>0:
		# A burning body lights the ground and anybody pressed up against it.
		ground.burn_area(e.pos,0.5,1.0)
		if statuses.fade(e.burn_by)==1.0:
			for near in _near(e.pos,2.0):
				if near.hp>0 and near.pos.distance_squared_to(e.pos)<4.0: scorch(near,e.heat*0.07)
	# A body that drops while shocked discharges into whatever it lands in.
	culprit = e.jolt_by
	if e.shock>0 and e.volt>0: ground.electrify(e.pos,0.8,e.volt*0.75,e.amp)
	culprit = -1
	fields.erase(e.mark)
	var boss = e.type>=Rules.BILL and e.has("title")
	_vfx("pop",e.pos+Vector3.UP*Rules.SIZE[e.type],Rules.HEART,Rules.SIZE[e.type],Vector3.ZERO,Book.NECROMANCY if eaten else -1)
	if e.has("rewards"):
		if e.rewards.remaining==0: return
		e.rewards.remaining -= 1
	rewarded_kills += 1
	for id in game.players:
		var actor = game.players[id]
		if actor.get("build") and actor.hp>0 and actor.build.stats.has("Leech") and rng.randf()*100<actor.build.stats.Leech:
			heal(id,1,not e.has("gravied"),"Bite Back item")
	_drop(e.pos,Rules.XP,10 if boss else (3 if e.type==Rules.BRUTE else 1))
	if boss or rewarded_kills%heart_every()==0: _drop(e.pos+Vector3.RIGHT,Rules.HEART,1)
	if boss:
		record("boss")
		_lead_boss()
		if game.has_method("on_boss_defeated"): game.on_boss_defeated(e.pos)
		if e.final:
			if not game.endless and not finals_alive(): game.win()
		elif not e.final and game.has_method("on_bill_defeated"): game.on_bill_defeated(e.pos)

# Leave a third of the ground budget free for spells.
func _bleed(e):
	parade.spill(e)
	if ground.standing(e.pos): return
	record("blood",roundi(PI*Rules.SIZE[e.type]*Rules.SIZE[e.type]*4))
	if fields.size()<MAX_FIELDS*2/3: ground._drop(Rules.BLOOD,e.pos,minf(1.9,0.95*Rules.SIZE[e.type]),1.0,12.0)

func _drop(pos:Vector3,type:int,amount:int):
	if drops.size()>=MAX_DROPS:
		for item in drops.values():
			if item.type==Rules.XP:
				game.award(item.amount)
				drops.erase(item.id)
				break
		if drops.size()>=MAX_DROPS: return
	var id = _id()
	drops[id] = {"id":id,"pos":pos+Vector3.UP*0.48,"type":type,"amount":amount,"age":0.0}

func _collect(item,dt:float):
	item.age += dt
	var id = _nearest(item.pos)
	if id<0: return
	var p = game.players[id]
	var target = p.position+Vector3.UP*0.7
	var distance = item.pos.distance_to(target)
	var flies:bool = item.age>8
	if item.type==Rules.HEART:
		flies = HEART_FLY>0 and item.age>HEART_FLY
		if item.age>HEART_LIFE and (p.hp>=p.max_hp or not flies):
			drops.erase(item.id)
			return
		if p.hp>=p.max_hp: return
	var reach = 8.0
	if p.get("ranks"): reach += p.ranks[Progress.ARMS]*0.5+p.build.stats.get("PickupRange",0)*0.1
	if distance<reach or flies: item.pos = item.pos.move_toward(target,dt*24)
	if distance<1.15:
		if item.type==Rules.XP: game.award(item.amount)
		else: heal(id,HEART_HEALTH,true,"heart")
		drops.erase(item.id)
		_vfx("pickup",target,item.type,0.45)

# Store like bytes together for DEFLATE. IDs are deltas within this
# snapshot only, so losing a packet never invalidates a later frame.
# X/Z are signed 14-bit park coordinates at 1/16 m, so 512 m each way. Grounded enemies
# and fields sample the same terrain on both peers.
# Separate the high bytes from each other and from the action tag. These
# columns contain long runs of the same value in a dense crowd, so the
# compressed packet is smaller even with one extra byte per raw record.
const STRIDE = [10,12,10,9]
const STATUS = ["wet","oil","ice","toxic","burn","flash","shock","cube"]

func snapshot() -> Array:
	var data = [kills,boss_name,boss_ratio,boss_id]
	# Only climbers need an explicit height. Each pair is a u16 ID and half float.
	var climbs := PackedByteArray()
	var groups = [enemies,shots,fields,drops]
	for k in 4:
		var buf = PackedByteArray()
		var n:int = groups[k].size()
		buf.resize(n*STRIDE[k])
		var i = 0
		var previous := 0
		for obj in groups[k].values():
			var delta:int = (obj.id-previous)&65535
			previous = obj.id
			buf[i] = delta&255
			buf[n+i] = delta>>8
			var x = clampi(roundi(obj.pos.x*16)+8192,0,16383)
			var z = clampi(roundi(obj.pos.z*16)+8192,0,16383)
			buf[2*n+i] = x&255
			buf[3*n+i] = z&255
			buf[4*n+i] = x>>8
			buf[5*n+i] = z>>8
			# Ground effects use IDs 0–9. Constructs use their spell index
			# (16–56) so the host-only OBJECT offset cannot overwrite X.
			var tag:int = obj.type
			# Shot tags 0..5 are classics, 6/7 are hostile missiles. The
			# two spells at indices 6/7 are sweeps and never launch shots.
			if k==1:
				tag = obj.get("spell",obj.get("visual",obj.type))
				assert(tag<64 and (tag>Rules.PAN or tag==obj.type))
			if k==2 and tag>=Arsenal.OBJECT:
				tag -= Arsenal.OBJECT
				assert(tag>=Rules.GROUND_TYPES and tag<64)
			buf[6*n+i] = tag
			match k:
				0:
					if obj.has("ledge"):
						var offset := climbs.size()
						climbs.resize(offset+4)
						climbs.encode_u16(offset,obj.id)
						climbs.encode_half(offset+2,obj.pos.y)
					buf[6*n+i] |= obj.action<<3
					buf[7*n+i] = roundi(obj.face*256/TAU)&255
					# A leap in flight reuses the byte above any wind-up it could hold.
					# Everyone else uses that top bit for gum on their boots.
					if obj.air>0: buf[8*n+i] = 128+roundi(obj.hop*127)
					else:
						buf[8*n+i] = clampi(ceili(obj.wind*120),0,127)
						if obj.action!=Rules.LEAP and (obj.goo>0 or obj.stuck>0): buf[8*n+i] |= 128
					var mask = 0
					for b in STATUS.size():
						if obj[STATUS[b]]>0: mask |= 1<<b
					buf[9*n+i] = mask
				1,3:
					buf.encode_half(7*n+2*i,obj.pos.y)
					if k==1:
						# Clients only use velocity for trail direction.
						var dir:Vector3 = obj.vel.normalized()*127
						buf[9*n+i] = 127+roundi(dir.x)
						buf[10*n+i] = 127+roundi(dir.y)
						buf[11*n+i] = 127+roundi(dir.z)
				2:
					# Puddles have no facing, so the byte carries their state.
					buf[7*n+i] = int(obj.charge>0 and obj.fuse<=0) if Ground.is_puddle(obj.type) else roundi(obj.face*256/TAU)&255
					buf.encode_half(8*n+2*i,obj.radius)
			i += 1
		data.append(buf)
	data.append(_elite_bits())
	if not climbs.is_empty(): data.append(climbs)
	return data

# The enemy record has no spare bit. One bit each in snapshot order marks the
# elites, and nothing is sent while there are none.
func _elite_bits() -> PackedByteArray:
	var bits := PackedByteArray()
	var i := 0
	for e in enemies.values():
		if e.elite:
			if bits.is_empty(): bits.resize((enemies.size()+7)/8)
			bits[i>>3] |= 1<<(i&7)
		i += 1
	return bits

func apply_snapshot(data:Array):
	if game.host: return
	var deaths:int = data[0]-kills
	kills = data[0]
	boss_name = data[1]
	boss_ratio = data[2]
	boss_id = data[3]
	var elites:PackedByteArray = data[8]
	var heights := {}
	if data.size()>9:
		var climbs:PackedByteArray = data[9]
		for offset in range(0,climbs.size(),4):
			heights[climbs.decode_u16(offset)] = climbs.decode_half(offset+2)
	var groups = [enemies,shots,fields,drops]
	for k in 4:
		var buf:PackedByteArray = data[k+4]
		var group:Dictionary = groups[k]
		var fresh = {}
		var n = buf.size()/STRIDE[k]
		var id := 0
		for i in n:
			id = (id+buf[i]+(buf[n+i]<<8))&65535
			var tag = buf[6*n+i]
			var x = buf[2*n+i]+(buf[4*n+i]<<8)-8192
			var z = buf[3*n+i]+(buf[5*n+i]<<8)-8192
			var pos = Vector3(x,0,z)/16.0
			if k==0 and heights.has(id): pos.y = heights[id]
			elif k==0 or k==2: pos.y = _height(pos)
			else: pos.y = buf.decode_half(7*n+2*i)
			var obj = group.get(id,{"id":id,"pos":pos})
			obj.type = tag&63
			obj.goal = pos
			match k:
				0:
					obj.action = obj.type>>3
					obj.type &= 7
					obj.elite = not elites.is_empty() and bool(elites[i>>3]&(1<<(i&7)))
					obj.face = buf[7*n+i]*TAU/256
					obj.hop = 0.0
					obj.wind = (buf[8*n+i]&127)/120.0
					obj.goo = float(obj.action!=Rules.LEAP and buf[8*n+i]>=128)
					if obj.action==Rules.LEAP and buf[8*n+i]>=128:
						obj.hop = (buf[8*n+i]-128)/127.0
						obj.wind = 0.0
					for b in STATUS.size(): obj[STATUS[b]] = buf[9*n+i] & (1<<b)
				1:
					obj.visual = obj.type
					if obj.type>Rules.PAN:
						obj.type = Rules.GREASE if obj.visual==Book.BACKSPLASH else Book.SPELLS[obj.visual].style
					obj.vel = Vector3(buf[9*n+i]-127,buf[10*n+i]-127,buf[11*n+i]-127).normalized()
				2:
					if obj.type>=Rules.GROUND_TYPES: obj.type += Arsenal.OBJECT
					obj.face = buf[7*n+i]*TAU/256
					obj.live = Ground.is_puddle(obj.type) and bool(buf[7*n+i]&1)
					obj.radius = buf.decode_half(8*n+2*i)
					# It stood up out of the blood around it.
					if obj.type==Arsenal.OBJECT+Book.NECROMANCY and not group.has(id): parade.spell_fx.drink(pos)
			fresh[id] = obj
		if k==0 and deaths>0:
			# Death events can be lost or dropped. A body missing while the kill
			# count rises bled out, so the coat needs no traffic of its own.
			for body in group.values():
				if fresh.has(body.id): continue
				parade.spill(body)
				deaths -= 1
				if deaths==0: break
		group.clear()
		group.merge(fresh)
	ground.dirty = true
	enemy_count = enemies.size()
