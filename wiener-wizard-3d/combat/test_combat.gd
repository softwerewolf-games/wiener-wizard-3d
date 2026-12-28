# Run with godot --headless --path . --script res://combat/test_combat.gd
extends SceneTree

const Director = preload("res://combat/director.gd")
const R = preload("res://combat/rules.gd")

var players := {}
var me := 1
var host := true
var elapsed := 0.0
var duration := 1200.0
var mode := "playing"
var kind := "solo"
var endless := false
var xp := 0
var damage := {}
var scalds := {}
var wins := 0
var combat
var last_fx := []
var failed := false

func _initialize():
	call_deferred("_run")

func fx(data):
	last_fx = data
	combat.effect(data)

func scald(id,amount):
	scalds[id] = scalds.get(id,0.0)+amount

func boost(id,v):
	players[id].velocity += v

func hurt(id,d,_knockback=Vector3.ZERO,_grace=0.45) -> bool:
	damage[id] = damage.get(id,0)+d
	return true

func award(n):
	xp += n

func sound(_cue): pass
func toast(_message): pass
func win(): wins += 1

func _check(ok:bool,message:String):
	if not ok:
		printerr("FAILED ",message)
		failed = true

func _reset():
	if combat: combat.free()
	combat = Director.new()
	root.add_child(combat)
	combat.setup(self)
	combat.rng.seed = 1801
	elapsed = 0
	players.clear()
	damage.clear()
	scalds.clear()
	for id in [1,2]:
		players[id] = {"hp":100.0,"max_hp":100.0,"position":Vector3.ZERO,"velocity":Vector3.ZERO,
			"power":1.0,"haste":1.0,"build":Director.Build.new(),"aim":Vector3.FORWARD,"ail":0}

func _run():
	_reset()
	if "--lineup" in OS.get_cmdline_user_args():
		_lineup()
		return
	_test_roster()
	_test_signature_shots()
	_reset()
	_test_spell_fx()
	_test_hearth()
	_test_hearts()
	_test_long_leap()
	_test_aim()
	_test_ambush()
	_test_momentum()
	_test_impact_layers()
	_test_spell_looks()
	_test_cleave_swing()
	_test_status_looks()
	_test_gore()
	_test_blood()
	_test_trails()
	_test_damage_numbers()
	_test_chain()
	_test_onion_rings()
	_test_aimed()
	_test_discharge()
	_reset()
	var a = combat._spawn(R.BRUTE,Vector3.ZERO)
	var b = combat._spawn(R.BRUTE,Vector3.RIGHT*6)
	combat._impact(R.WATER,a.pos,1,1)
	var old = a.hp
	combat._chain(players[2],Vector3.UP,a,1,{})
	_check(old-a.hp==18 and is_equal_approx(b.full-b.hp,14.4) and a.wet>0,"direct strike and dry chain keep a body wet")
	_settle([a,b],0.5)
	_check(is_equal_approx(old-a.hp,18+27) and is_equal_approx(b.full-b.hp,14.4+9*0.8),"current runs three times as hard through a soaked body")
	_test_water_trail()
	_test_water()
	_test_fire()
	_test_cold()
	_test_kraut()
	_test_cheese()
	_test_refused_casts()
	_test_depth()
	_test_fusion()
	_test_bosses()
	_test_contact()
	_reset()
	a = combat._spawn(R.BRUTE,Vector3.ZERO)
	combat._impact(R.GREASE,a.pos,1,2)
	combat._impact(R.FIRE,a.pos,1,1)
	_check(a.burn>0 and a.hp==a.full-31 and combat.fields.values().all(func(f): return f.type==R.INFERNO),"grease ignition")
	_check(players[1].velocity.y==18 and players[2].velocity.y==18,"team blast jump")
	_settle([],0.5)
	_check(scalds.is_empty() and players[1].ail==0 and players[2].ail==0,"team blast jump leaves neither wizard burning")
	_reset()
	a = combat._spawn(R.BRUTE,Vector3.ZERO)
	combat._impact(R.SNOW,a.pos,1,1)
	combat._enemy_step(a,0.1)
	_check(a.ice>0 and a.cube==0,"snow chills")
	old = a.hp
	combat._impact(R.FIRE,a.pos,1,2)
	_check(a.ice==0 and a.burn>0 and old-a.hp==24,"fire thaws without shattering")
	_reset()
	combat._impact(R.GAS,Vector3.ZERO,1,2)
	a = combat._spawn(R.BRUTE,Vector3.ZERO)
	combat._field_step(combat.fields.values()[0],0.1)
	combat._enemy_step(a,0.1)
	_check(a.toxic>0 and a.hp<a.full,"lingering poison cloud")
	_reset()
	elapsed = 110
	combat._spawn_boss(R.BILL,Vector3.ZERO)
	var bill = combat.enemies[combat.boss_id]
	_check(bill.type==R.BILL,"Bill boss fixture")
	bill.pos = Vector3.ZERO
	bill.face = 0
	bill.action = R.WAVE
	combat._attack(bill)
	var sheet = combat.fields.values()[0]
	_check(sheet.pos.z>7 and sheet.radius<R.WALL_STEP,"the sheet rises behind Bill")
	sheet.radius = 3.0
	combat.parade.draw_frame(0.016)
	var flames = combat.parade.spell_fx.brush.batch.multimesh
	var lit := 0
	for i in range(-25,26):
		if not R.gap(i*R.WALL/25,sheet.radius): lit += 1
	_check(flames.visible_instance_count==2*lit,"Bill's spell flames skip safe lanes")
	players[1].position = Vector3(3,0,-3)
	players[2].position = Vector3(10,0,-3)
	for i in 90: combat._field_step(sheet,1.0/60)
	_check(not damage.has(1) and damage.get(2)==20,"the sheet hits once and spares its gaps")
	combat._index_enemies([])
	players[1].position = Vector3.FORWARD*3
	bill.action = R.RUSH
	combat._attack(bill)
	combat._enemy_step(bill,0.1)
	_check(bill.pos.z < -2 and damage.has(1),"Bill's lunge")
	combat._die(bill)
	elapsed = duration
	combat.summon()
	var cook = combat.enemies[combat.boss_id]
	_check(cook.type==R.COOK and cook.final,"final Cook")
	cook.action = R.FAN
	combat._attack(cook)
	combat.parade.draw_frame(0.016)
	_check(combat.shots.size()==5 and combat.parade.spell_fx.props.drawn("cleaver")==5,"five spinning cleavers")
	players[1].position = cook.pos+Vector3.UP*4
	players[2].position = cook.pos
	damage.clear()
	var brute = combat._spawn(R.BRUTE,cook.pos)
	brute.action = R.SLAM
	combat._attack(brute)
	_check(not damage.has(1) and damage.has(2),"jump over ground slam")
	for action in range(1,8):
		var enemy = combat._spawn(mini(action-1,R.COOK),Vector3(action,0,2))
		enemy.action = action
		enemy.wind = 0.25
		enemy.ice = 0.4
	for spell in [R.FIRE,R.GREASE,R.WATER,R.SNOW,R.GAS,R.GLOB]:
		combat._shoot(spell,Vector3.UP,Vector3.RIGHT,1,1)
		if spell in [R.GREASE,R.GAS]: combat._field(spell,Vector3.ZERO,1)
	combat.effect(combat.events)
	combat.parade.draw_frame(0.016)
	combat.hold()
	var mover = combat.enemies.values()[0]
	var stop:Vector3 = mover.pos+Vector3(0.4,0,0)
	mover.pos = stop
	combat.draw_between(0.25,0.016)
	_check(mover.pos==stop and absf(stop.x-mover.stride_pos.x-0.3)<0.001,"frames between ticks blend and leave the simulation alone")
	mover.pos = stop+Vector3(50,0,0)
	combat.draw_between(0.25,0.016)
	_check(mover.stride_pos==mover.pos,"teleports do not blend")
	mover.pos = stop
	var packet = combat.snapshot()
	var replica = Director.new()
	root.add_child(replica)
	replica.setup(self)
	host = false
	replica.apply_snapshot(bytes_to_var(var_to_bytes(packet)))
	replica._process(0.016)
	_check(replica.enemy_count==combat.enemies.size() and replica.shots.size()==combat.shots.size() and replica.fields.size()==combat.fields.size() and replica.drops.size()==combat.drops.size(),"network round trip")
	replica.free()
	host = true
	combat._die(cook)
	_check(wins==1,"victory")
	endless = true
	elapsed += 180
	combat.summon()
	_check(combat.boss_id>=0,"endless round")
	endless = false
	_reset()
	players.erase(2)
	players[1].position = Vector3(-3,0,6)
	for i in 1080:
		elapsed += 1.0/60
		players[1].build.held = [Vector2i(R.FIRE,1),Vector2i(int(elapsed*1.6)%6,1)]
		combat.tick(1.0/60,{1:{}})
		if i%8==0: combat.parade.draw_frame(8.0/60)
	_check(xp>=8 and combat.kills>=8,"auto attack and XP pickup in opening 18s")
	print("COMBAT_TEST kills=",combat.kills," xp=",xp," damage=",damage," snapshot_bytes=",var_to_bytes(combat.snapshot()).size())
	_wall_climb()
	_outer_combat()
	_swept_hit()
	_packed_snapshot()
	_stride()
	_test_density()
	_stages()
	_crowd()
	combat.free()
	print("COMBAT_TEST ", "FAILED" if failed else "PASS")
	quit(1 if failed else 0)

func _stride():
	var crowd = combat.parade.crowd
	for kind in R.SIZE.size():
		for frames_per_tick in [1,4]:
			var dt:float = 1.0/(60*frames_per_tick)
			var e = {"id":kind,"type":kind,"pos":Vector3.ZERO,"ice":0,"cube":0,"wind":0,"action":R.WALK}
			var low := 1.0
			var high := 1.0
			crowd.stretch(e,dt)
			for frame in 120*frames_per_tick:
				if frame%frames_per_tick==0: e.pos.z += R.SPEED[kind]/60.0
				var height = crowd.stretch(e,dt)
				low = minf(low,height)
				high = maxf(high,height)
			_check(low<0.85 and high>1.15,"approaching enemy %d squashes and stretches at %d fps" % [kind,60*frames_per_tick])
			for frame in 30*frames_per_tick: crowd.stretch(e,dt)
			_check(crowd.stretch(e,dt)==1.0,"stationary enemy settles")
			e.pos.z += 0.1
			e.cube = 1
			_check(crowd.stretch(e,dt)==1.0,"frozen enemy stops stretching")
			e.cube = 0
			e.action = R.RUSH
			e.pos.z += 0.4
			_check(crowd.stretch(e,dt)==1.0,"rush keeps authored proportions")

func _test_density():
	_reset()
	combat.wave = 1
	players[1].hp = 1
	players[1].build.stats.Leech = 100
	for tick in 1800:
		elapsed = tick/60.0
		combat.wave_ticks = 1800-tick
		combat._direct()
		# Kill the reinforcements first. They must pay out immediately.
		var pack = combat.enemies.values()
		pack.reverse()
		for e in pack:
			combat._die(e)
			if combat.kills==1: _check(combat.drops.size()==1,"first outer grunt awards XP")
	var hearts = combat.drops.values().filter(func(d): return d.type==R.HEART)
	var total := 0
	for d in combat.drops.values():
		if d.type==R.XP: total += d.amount
	_check(combat.kills==108 and total==36,"opening crowd shares 36 XP across 108 enemies")
	_check(hearts.size()==1 and players[1].hp==37,"hearts and Leech use the original kill budget")
	_reset()
	combat.wave = 20
	elapsed = 1
	combat._direct()
	var expected := 18
	for e in combat.enemies.values():
		if e.type==R.BRUTE: expected += 2
		combat._die(e)
	total = 0
	for d in combat.drops.values():
		if d.type==R.XP: total += d.amount
	_check(combat.kills==54 and total==expected,"late packs retain special enemy rewards")
	combat.summon(R.BILL)
	combat._die(combat.enemies[combat.boss_id])
	_check(combat.drops.values()[-2].amount==10 and combat.drops.values().back().type==R.HEART,"boss payout independent of grunts")

# Stage clocks, scaling, risk and the bosses at the end of each stage.
func _stages():
	var held := wins
	_reset()
	combat.wave = 1
	combat._direct()
	var base:float = combat._spawn(R.GRUNT,Vector3.ZERO).full
	# Each extra wizard brings more enemies and a tougher boss. A lone wizard sees no change.
	var rates := [Director.SQUAD_SPAWNS,Director.BOSS_CROWD]
	var squad := players
	Director.SQUAD_SPAWNS = 0.5
	Director.BOSS_CROWD = 0.8
	var seen := []
	for size in [1,2,4]:
		players = {}
		for i in size: players[i+1] = squad.values()[0]
		seen.append([combat.crowding(),combat.arrivals(),combat._spawn(R.GRUNT,Vector3.ZERO).full,combat._spawn(R.BILL,Vector3.ZERO).full])
	var solo:Array = seen[0]
	_check(solo[0]==1.0 and is_equal_approx(seen[1][0],1.5) and is_equal_approx(seen[2][0],2.5),"extra wizards bring extra packs")
	_check(absf(seen[1][1]/solo[1]-1.5)<0.1 and absf(seen[2][1]/solo[1]-2.5)<0.2,"packs come faster for a squad")
	_check(is_equal_approx(seen[2][2],solo[2]) and is_equal_approx(seen[2][3],solo[3]*3.4),"only bosses have more health for a squad")
	players = squad
	Director.SQUAD_SPAWNS = rates[0]
	Director.BOSS_CROWD = rates[1]
	combat.enemies.clear()
	# Damage grows with the run, an early Cook hits like a late one, and a slow fight gets angrier.
	rates = [Director.DAMAGE_GROWTH,Director.COOK_STAGE,Director.FURY,elapsed]
	Director.DAMAGE_GROWTH = 0.05
	Director.COOK_STAGE = 400.0
	Director.FURY = 0.015
	elapsed = 120.0
	var cook = combat._spawn(R.COOK,Vector3.ZERO)
	var grunt = combat._spawn(R.GRUNT,Vector3.ZERO)
	_check(is_equal_approx(combat.threat(),1.1) and combat.might(grunt)==1.0,"enemies hit harder as the run goes on")
	_check(is_equal_approx(combat.threat()*combat.might(cook),1.55),"The Cook hits as hard at minute two as at minute eleven")
	combat.stage = 2
	_check(combat._spawn(R.COOK,Vector3.ZERO).full>cook.full*2,"later Cooks start from a later clock")
	combat.stage = 1
	elapsed += Director.FURY_AFTER
	_check(combat.fury(cook)==1.0 and combat.fury(grunt)==1.0,"a quick fight never angers a boss")
	elapsed += 100.0
	_check(is_equal_approx(combat.fury(cook),2.5) and combat.fury(grunt)==1.0,"a slow one does")
	cook.title = "The Cook"
	combat.boss_id = cook.id
	combat.tick(1.0/60,{})
	_check(combat.boss_name=="Furious Cook","and the health bar says so")
	Director.DAMAGE_GROWTH = rates[0]
	Director.COOK_STAGE = rates[1]
	Director.FURY = rates[2]
	elapsed = rates[3]
	combat.enemies.clear()
	combat.boss_id = -1
	combat.boss_name = ""
	combat.spice = 2
	_check(is_equal_approx(combat._spawn(R.GRUNT,Vector3.ZERO).full,base*1.16) and is_equal_approx(combat.threat(),1.08),"peppers toughen the crowd")
	combat.spice = 0
	combat._shoot(R.FIRE,Vector3.UP,Vector3.RIGHT,1,1)
	combat._drop(Vector3.ZERO,R.XP,1)
	combat.enter_stage(2,elapsed)
	_check(combat.enemies.is_empty() and combat.shots.is_empty() and combat.drops.is_empty() and combat.fields.is_empty(),"a new stage starts clean")
	_check(is_equal_approx(combat._spawn(R.GRUNT,Vector3.ZERO).full,base*1.5) and combat.stage_value()==2,"stage two hits harder and pays double")
	combat.enter_stage(2,1000)
	elapsed = 1000+Director.SWARMS[0]+1
	_check(combat.swarming() and not combat.last_call,"swarms follow the stage clock")
	elapsed = 1000+Director.STAGE_DURATION+60
	combat._direct()
	_check(combat.last_call and is_equal_approx(combat.effective_time(),elapsed+120),"last call speeds up enemy growth")
	for row in [[1,0,1],[1,2,3],[2,0,2],[3,1,3]]:
		combat.enter_stage(row[0],elapsed)
		combat._spawn_boss(R.BILL,Vector3.ZERO)
		var bill:Dictionary = combat.enemies[combat.boss_id]
		combat.summon_finals(Vector3.ZERO,row[1])
		var finals:Array = combat.enemies.values().filter(func(e): return e.final)
		_check(finals.size()==row[2] and combat.enemies[combat.boss_id].final,"stage %d with %d orders brings %d bosses"%row)
		wins = 0
		for boss in finals:
			_check(wins==0,"every final boss must fall")
			combat._die(boss)
		_check(wins==1 and combat.boss_id==bill.id,"stage won once and Bill keeps the health bar")
	wins = held
	_reset()
	combat.wave = 1
	combat.trigger_rush_horde(Vector3.ZERO,7)
	var horde:int = combat.trial_left(7)
	players[1].position = Vector3(200,0,0)
	players.erase(2)
	combat._direct()
	_check(horde==11 and combat.trial_left(7)==horde,"a rung horde never gets culled")
	_elites()

func _elites():
	const DT = 1.0/60
	_reset()
	combat._spawn(R.GRUNT,Vector3(4,0,4))
	combat.parade.draw_frame(DT)
	var props = combat.parade.spell_fx.props
	_check(props.drawn("skull")==0 and combat.snapshot()[8].is_empty(),"no skulls or traffic without elites")
	combat.trigger_rush_horde(Vector3.ZERO,7)
	# Mix plain enemies between the elites so the bits must line up.
	combat._spawn(R.BRUTE,Vector3(6,0,6))
	combat._spawn(R.CHARGER,Vector3(8,0,6)).elite = true
	combat.parade.draw_frame(DT)
	_check(props.drawn("skull")==12,"a skull over each elite and nobody else")
	var replica = Director.new()
	root.add_child(replica)
	replica.setup(self)
	host = false
	replica.apply_snapshot(bytes_to_var(var_to_bytes(combat.snapshot())))
	var same := func(): return combat.enemies.values().all(func(e): return replica.enemies[e.id].elite==e.elite)
	_check(replica.enemies.size()==14 and same.call(),"clients know every elite")
	replica.parade.draw_frame(DT)
	_check(replica.parade.spell_fx.props.drawn("skull")==12,"clients draw the same skulls")
	host = true
	for e in combat.enemies.values().filter(func(e): return e.elite).slice(0,5): combat.enemies.erase(e.id)
	host = false
	replica.apply_snapshot(combat.snapshot())
	replica.parade.draw_frame(DT)
	_check(same.call() and replica.parade.spell_fx.props.drawn("skull")==7,"a skull leaves with its elite")
	host = true
	replica.free()
	_reset()

func _crowd():
	_reset()
	players.erase(2)
	players[1].build.held.clear()
	elapsed = 1000
	combat.wave = 20
	for i in 24:
		combat._direct()
		elapsed += 3.0
	_check(combat.enemies.size()==Director.MAX_MOBS-1,"late waves fill the park and reserve a boss slot")
	combat.summon()
	combat._direct()
	_check(combat.enemies.size()==Director.MAX_MOBS and combat.enemies.has(combat.boss_id),"boss fits at capacity")

	_reset()
	players.erase(2)
	players[1].build.held.clear()
	elapsed = 1020
	combat.next_spawn = INF
	for i in Director.MAX_MOBS:
		combat._spawn(R.GRUNT,combat._spawn_point(i,combat.rng.randf_range(9,23)))
	var start = Time.get_ticks_usec()
	for i in 300:
		elapsed += 1.0/60
		combat.tick(1.0/60,{})
		combat.parade.draw_frame(1.0/60)
	print("COMBAT_STRESS mobs=",combat.enemy_count," avg_ms=",(Time.get_ticks_usec()-start)/300000.0," snapshot_bytes=",var_to_bytes(combat.snapshot()).size())
	var nearby := 0
	for e in combat.enemies.values():
		if e.pos.length()<4: nearby += 1
	_check(damage.has(1) and nearby<Director.MAX_MOBS/2,"front row attacks without collapsing the horde")
	var parade = combat.parade
	var crowd = parade.crowd
	var kids:int = crowd.batches[crowd.Models.KID].visible_instance_count
	var sticky:int = crowd.batches[crowd.Models.STICKY].visible_instance_count
	_check(kids>0 and sticky>0 and kids+sticky==Director.MAX_MOBS,"all grunts drawn in two batches")
	for type in [R.GRUNT,R.CHARGER,R.SPITTER,R.BRUTE]:
		var looks := [0,1].map(func(id): return crowd.pose_for({"id":id,"type":type,"action":R.WALK,"wind":0.0}))
		_check(looks==[crowd.POSES[type],crowd.REGULARS[type]],"both looks for each enemy type")
	for type in [R.BILL,R.COOK]:
		_check(crowd.pose_for({"id":1,"type":type,"action":R.RUSH,"wind":0.0})==crowd.POSES[type],"bosses keep one look")
	_check(crowd.POSES[R.BILL]==crowd.Models.BILL and crowd.POSES[R.COOK]==crowd.Models.COOK,"bosses have their own models")
	_check(crowd.pose_for({"id":1,"type":R.CHARGER,"action":R.RUSH,"wind":0.0})==crowd.Models.KAREN_LUNGE,"Karen lunge pose")
	for batch in crowd.batches:
		var triangles = batch.mesh.surface_get_array_index_len(0)/3
		_check(triangles>0 and triangles<=1000,"low-poly crowd mesh")
	for e in combat.enemies.values():
		e.action = R.BITE
		e.wind = 0.25
		e.cube = 1
	parade.draw_frame(1.0/60)
	_check(parade.counts[parade.RING]>=2*Director.MAX_MOBS and parade.counts[parade.SPIKE]>=4*Director.MAX_MOBS,"full crowd warnings and freeze effects")
	_reset()
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	var walker = combat._spawn(R.GRUNT,Vector3.BACK*8)
	var charger = combat._spawn(R.CHARGER,Vector3.BACK*8)
	charger.action = R.RUSH
	charger.wind = 0.2
	charger.face = 0.0
	parade = combat.parade
	parade.draw_frame(1.0/60)
	_check(not walker.has("stride_phase") and parade.counts[parade.LIGHT]>0,"offscreen walkers skip poses but incoming charges stay marked")
	cam.rotation.y = PI
	parade.draw_frame(1.0/60)
	_check(walker.has("stride_phase") and walker.stride_pos==walker.pos,"a newly visible walker resumes its stride in place")
	cam.free()

func _packed_snapshot():
	_reset()
	combat.serial = 65534
	combat.terrain = func(pos): return pos.x*0.05+2.0
	var first = combat._spawn(R.CHARGER,Vector3(-197.42,0,121.15))
	first.pos.y = combat._height(first.pos)
	first.face = -2.25
	first.wind = 0.61
	first.action = R.RUSH
	first.oil = 1
	first.flash = 1
	var second = combat._spawn(R.GRUNT,Vector3.RIGHT*249)
	second.wind = -0.012
	for i in Director.MAX_MOBS-2:
		combat._spawn(i%4,combat._spawn_point(i,30.0))
	combat._shoot(R.SHOCK,Vector3(253,2.75,-1),Vector3(-5,3,1),1,1)
	var ferment = combat._shoot(R.GAS,Vector3(-245,2,247),Vector3.RIGHT,1,1)
	ferment.spell = Book.FERMENT
	for type in [R.GLOB,R.PAN]:
		combat._shoot(type,Vector3(231,2,-238),Vector3.LEFT,1,-1)
	combat._field(R.FIRE_WAVE,Vector3(-5,0,7),1,-0.84).radius = 5.5
	var summon = combat._make_field(Director.Arsenal.OBJECT+Book.ROT_RANGED,Vector3(-220,0,-90),1,0,4,7)
	combat._drop(Vector3(-9,1,4),R.HEART,1)
	var packet = var_to_bytes(combat.snapshot()).compress(FileAccess.COMPRESSION_DEFLATE)
	var replica = Director.new()
	root.add_child(replica)
	replica.setup(self)
	replica.terrain = combat.terrain
	host = false
	replica.apply_snapshot(bytes_to_var(packet.decompress_dynamic(65536,FileAccess.COMPRESSION_DEFLATE)))
	_check(replica.enemies.keys()==combat.enemies.keys(),"all crowded snapshot IDs in order")
	var precise := true
	for e in combat.enemies.values():
		var other = replica.enemies[e.id]
		precise = precise and other.type==e.type and absf(e.pos.x-other.goal.x)<=1.0/32 and absf(e.pos.z-other.goal.z)<=1.0/32
	_check(precise,"all 384 replicated enemies retain their types and coordinate precision")
	var remote = replica.enemies[first.id]
	_check(remote.type==first.type and remote.action==first.action and absf(remote.wind-first.wind)<0.009 and absf(angle_difference(first.face,remote.face))<0.013,"replicated attack warning")
	_check(remote.oil>0 and remote.flash>0 and remote.ice==0 and remote.goal.distance_to(first.pos)<0.05,"replicated status and terrain")
	_check(second.id==0 and replica.enemies[0].wind==0 and replica.enemies[0].goal.x==249,"wrapped IDs and completed wind-up")
	var crowd = replica.parade.crowd
	_check(crowd.pose_for(remote)==crowd.Models.PUNK,"charger holds ready pose through warning")
	first.wind = 0
	combat._attack(first)
	replica.apply_snapshot(combat.snapshot())
	_check(crowd.pose_for(replica.enemies[first.id])==crowd.Models.LUNGE,"replicated lunge pose")
	combat._enemy_step(first,0.5)
	replica.apply_snapshot(combat.snapshot())
	_check(crowd.pose_for(replica.enemies[first.id])==crowd.Models.PUNK,"charger returns to ready pose")
	var shot = replica.shots.values()[0]
	var shot_group = replica.shots.values()
	_check(shot_group[1].visual==Book.FERMENT and shot_group[1].type==R.GAS and shot_group[1].goal.distance_to(ferment.pos)<0.03,"spell tag preserves coordinate bits")
	_check(shot_group[2].type==R.GLOB and shot_group[3].type==R.PAN,"enemy projectile tags remain reserved")
	_check(shot.goal.distance_to(Vector3(253,2.75,-1))<0.03 and shot.vel.dot(Vector3(-5,3,1).normalized())>0.999,"projectile position and direction")
	var field = replica.fields.values()[0]
	_check(field.radius==5.5 and absf(angle_difference(field.face,-0.84))<0.013 and field.goal.y==1.75,"wave gap, heading and terrain")
	var ally = replica.fields[summon.id]
	_check(ally.type==summon.type and ally.goal==summon.pos,"summon ID preserves signed outer park coordinates")
	_check(replica.drops.values()[0].goal.distance_to(Vector3(-9,1.48,4))<0.03,"pickup height")
	replica.free()
	host = true

func _wall_climb():
	for type in [R.GRUNT,R.BRUTE,R.CHARGER,R.SPITTER,R.BILL,R.COOK]:
		_reset()
		combat.next_spawn = INF
		combat.terrain = func(pos): return 8.0 if pos.x>=0 and pos.z>=0 else 0.0
		players.erase(2)
		players[1].position = Vector3(0.25,8,0.25)
		players[1].build.held.clear()
		var e = combat._spawn(type,Vector3(-0.5,0,-0.5))
		e.wait = 0
		var climbed := false
		for i in 150:
			combat.tick(1.0/60,{})
			if e.pos.y>=8: break
			_check(damage.is_empty() and e.wind==0,"no attacks through the corner")
			if e.pos.y<2 or climbed: continue
			climbed = true
			if type!=R.GRUNT: continue
			var replica = Director.new()
			root.add_child(replica)
			replica.setup(self)
			replica.terrain = combat.terrain
			e.elite = true
			host = false
			replica.apply_snapshot(bytes_to_var(var_to_bytes(combat.snapshot())))
			host = true
			_check(absf(replica.enemies[e.id].goal.y-e.pos.y)<0.02,"peer sees the climb")
			_check(replica.enemies[e.id].elite,"a climbing elite keeps its skull")
			replica.free()
			e.stuck = 0.1
			var held:Vector3 = e.pos
			combat.tick(1.0/60,{})
			_check(e.pos==held,"stuck climber holds its position")
		_check(climbed and e.pos.y==8 and e.pos.x>=0 and e.pos.z>=0,"enemy %d scales a corner"%type)
		if type==R.GRUNT:
			for i in 20: combat.tick(1.0/60,{})
			_check(damage.has(1),"grunt bites after cresting")

func _outer_combat():
	_reset()
	var rim := Director.Grounds.rim
	players[1].position = Vector3.RIGHT*rim
	players[2].position = Vector3.LEFT*rim
	for i in 32:
		var pos = combat._spawn_point(i,30.0)
		_check(pos.length()<=Director.Grounds.spawn_limit+0.001 and absf(pos.distance_to(players[1+i%2].position)-30)<0.01,"edge spawns stay local")
	# Peers must see enemies out at the fence of the widest park.
	var edge = combat._spawn(R.GRUNT,Vector3(353,0,-353))
	var sent:PackedByteArray = combat.snapshot()[4]
	var count := sent.size()/Director.STRIDE[0]
	var slot:int = combat.enemies.keys().find(edge.id)
	_check(sent[2*count+slot]+(sent[4*count+slot]<<8)-8192==353*16 and sent[3*count+slot]+(sent[5*count+slot]<<8)-8192==-353*16,"positions reach the fence of a wide park")
	combat.enemies.erase(edge.id)
	var lost = combat._spawn(R.GRUNT,Vector3.ZERO)
	var guard = combat._spawn(R.BRUTE,Vector3.LEFT*220)
	var boss = combat._spawn(R.BILL,Vector3.FORWARD*80)
	combat.next_spawn = 1
	elapsed = 2
	combat._direct()
	_check(not combat.enemies.has(lost.id) and combat.kills==0 and combat.drops.is_empty(),"distant crowds free slots without rewards")
	_check(combat.enemies.has(guard.id) and combat.enemies.has(boss.id),"boss and teammate's crowd stay active")
	combat._shoot(R.WATER,Vector3(180,2,0),Vector3.RIGHT*36,1,1)
	combat._fly(combat.shots.values()[0],1.0/60)
	_check(not combat.shots.is_empty(),"spell travel beyond the central court")
	var wizard = players[2]
	wizard.position = Vector3.LEFT*220
	for spell in [Book.SENTRY,Book.TORNADO]:
		combat.arsenal.cast(combat,2,wizard,spell,wizard.position,Vector3.LEFT,null,1)
		var field = combat.fields.values().back()
		combat._field_step(field,0.1)
		_check(field.pos.x < -222 and field.pos.x > -227,"outer park constructs stay near caster")
	combat.terrain = func(pos): return (pos.x-180)*0.6
	players[1].position = Vector3(184,2.4,0)
	players[2].position = Vector3(176,0,0)
	guard.pos = Vector3(180,0,0)
	guard.action = R.SLAM
	combat._attack(guard)
	_check(damage.has(1) and not damage.has(2),"ground slam follows uphill feet and misses downhill jump")

func _swept_hit():
	_reset()
	combat.next_spawn = INF
	for p in players.values(): p.build.held.clear()
	var target = combat._spawn(R.BRUTE,Vector3(2.6,0,0))
	target.ice = 1
	combat._shoot(R.WATER,Vector3(-3,1.5,0),Vector3.RIGHT*36,1,1)
	combat.tick(0.25,{})
	_check(target.wet>0 and combat.shots.is_empty(),"swept hit across multiple grid cells")

const Book = preload("spellbook.gd")

func _has_spell_masks(peer) -> bool:
	return peer.parade.spell_fx.brush.batch.multimesh.visible_instance_count>0

func _test_roster():
	const STEP = 1.0/60
	var seen := {}
	var replica = Director.new()
	root.add_child(replica)
	replica.setup(self)
	for page in Book.PAGES:
		for slot in page.count:
			var index:int = page.start+slot
			var entry = Book.SPELLS[index]
			_check(not seen.has(entry.id) and index==seen.size() and entry.style<=R.GAS,"unique playable "+entry.id)
			seen[entry.id] = true
			_check(Book.next_slot(index,page.count)==index,"wrap "+entry.id)
			combat.enemies.clear()
			combat.events.clear()
			combat.automatic.clear()
			# No lingering burst from the previous cast can satisfy the next check.
			for peer in [combat,replica]:
				peer.fields.clear()
				peer.ground.dirty = true
				peer.shots.clear()
				peer.parade.draw_frame(1.0)
				peer.parade.draw_frame(1.0)
			elapsed += 10
			var p = players[1]
			p.build.held = [Vector2i(index,1)]
			p.hp = 80
			p.velocity = Vector3.RIGHT*6
			var near = combat._spawn(R.BRUTE,Vector3.FORWARD*2)
			var far = combat._spawn(R.BRUTE,Vector3.FORWARD*5)
			combat._index_enemies(combat.enemies.values())
			if index==Book.NECROMANCY: combat.ground.pour(R.BLOOD,near.pos,1.2,1,12)
			combat._cast_step(1,p,STEP,{})
			if index==Book.BACKSPLASH:
				_check(combat.shots.is_empty(),"backsplash waits for damage")
				combat.arsenal.on_hurt(combat,1,p)
				_check(combat.shots.size()==8,"backsplash returns grease")
			else:
				_check(combat.automatic[1][0]>0,"accepted "+entry.id)
			if index==Book.BLOOD_PRICE: _check(p.hp==76,"blood price charged once")
			if index==Book.DOUBLE_SHOT: _check(combat.shots.size()==2,"paired espresso shots")
			if index==Book.FLAME_VOLLEY: _check(combat.shots.size()==5,"fan of five")
			if index==Book.ACID_SPRAY: _check(combat.shots.size()==2,"acid volley")
			if index==Book.NECROMANCY: _check(combat.fields.values().all(func(f): return f.type!=R.BLOOD),"spend the blood")
			host = false
			replica.apply_snapshot(bytes_to_var(var_to_bytes(combat.snapshot())))
			replica.parade.draw_frame(STEP)
			host = true
			for shot in combat.shots.values():
				var copy = replica.shots[shot.id]
				_check(copy.visual==index and copy.type==shot.type,"replicate shot appearance "+entry.id)
			combat.parade.draw_frame(STEP)
			var local_fx := _has_spell_masks(combat)
			var remote_fx := _has_spell_masks(replica)
			_check(replica.fields.size()==combat.fields.size() and replica.shots.size()==combat.shots.size(),"replicate "+entry.id)
			for field in combat.fields.values():
				var remote = replica.fields[field.id]
				_check(remote.type==field.type and remote.goal.distance_to(field.pos)<0.05,"field type and location "+entry.id)
			for frame in 60:
				for shot in combat.shots.values(): combat._fly(shot,STEP)
				for field in combat.fields.values(): combat._field_step(field,STEP)
				if frame%6==0:
					host = false
					replica.apply_snapshot(bytes_to_var(var_to_bytes(combat.snapshot())))
					replica.effect(bytes_to_var(var_to_bytes(combat.events)))
					replica.parade.draw_frame(0.1)
					host = true
					combat.effect(combat.events)
					combat.events.clear()
					combat.parade.draw_frame(0.1)
					local_fx = local_fx or _has_spell_masks(combat)
					remote_fx = remote_fx or _has_spell_masks(replica)
			_check(local_fx and remote_fx,"host and replica render "+entry.id)
			match index:
				Book.GUTTER_BALL: _check(far.full-far.hp>near.full-near.hp and near.hp<near.full,"bowling through a target gains power")
				Book.STONE_SHOT: _check(near.hp<near.full and far.hp==far.full,"single victim")
				Book.KINETIC_PIERCE,Book.RICOCHET,Book.STORM_BEAM:
					_check(near.hp<near.full and far.hp<far.full,"multi-target "+entry.id)
				Book.BLOOD_PRICE: _check(p.hp==79,"blood price heals once")
				Book.FROST_AURA,Book.FROST_RANGED,Book.FROST_STRIKE: _check(near.ice>0,"freeze "+entry.id)
				Book.KINETIC_TRAP: _check(near.stuck>0 and combat.fields.is_empty(),"snap trap fires once")
				Book.STICKY_THRUST: _check(near.push.z>0,"pull toward wizard")
				Book.GRISTLE_AURA: _check(p.hp>80,"leech")
				Book.BUSTED_KEG: _check(near.wet>0,"water emitter")
				Book.GRISTLE_TANK: _check(far.push.z>0,"tank draws nearby enemies")
	_reset()
	var wizard = players[1]
	wizard.build.held = [Vector2i(Book.FLAME_RANGED,1),Vector2i(Book.CLEAVE,1)]
	combat._spawn(R.BRUTE,Vector3.FORWARD*2)
	combat._cast_step(1,wizard,STEP,{})
	_check(combat.automatic[1][0]>5 and combat.automatic[1][1]>0,"summon and melee fire independently")
	_reset()
	var pets = combat.parade.familiars
	for spell in pets.SCENES:
		combat._make_field(Director.Arsenal.OBJECT+spell,Vector3.ZERO,1,0,4,7)
	combat._make_field(Director.Arsenal.OBJECT+Book.NECROMANCY,Vector3.ZERO,1,0,4,7)
	var foe = combat._spawn(R.BRUTE,Vector3(6,0,0))
	for i in 60: combat.parade.draw_frame(STEP)
	_check(pets.batches.size()==4 and pets.batches.values().all(func(b): return b.visible_instance_count==1),"each element draws its own familiar")
	var poses = combat.fields.values().filter(func(f): return pets.has(f.type-Director.Arsenal.OBJECT))
	_check(poses.size()==4 and poses.all(func(f): return absf(angle_difference(f.look,PI/2))<0.02),"familiars face the nearest foe")
	foe.pos = Vector3(-6,0,0)
	for i in 60: combat.parade.draw_frame(STEP)
	_check(poses.all(func(f): return absf(angle_difference(f.look,-PI/2))<0.02),"familiars turn to follow")
	combat.fields.clear()
	combat.parade.draw_frame(STEP)
	_check(pets.batches.values().all(func(b): return b.visible_instance_count==0),"expired familiars disappear")
	_reset()
	var slick = combat._field(R.GREASE,Vector3.ZERO,1)
	combat.arsenal._area(combat,1,Book.FLAME_TRAP,Vector3.ZERO,3,1,1)
	_check(slick.type==R.INFERNO,"flame trap ignites grease")
	combat._impact(R.SNOW,Vector3.ZERO,1,1)
	_check(not combat.fields.has(slick.id),"snow cone extinguishes burning ground")
	_check(seen.size()==63 and seen.has("ferment") and not seen.has("tide_beam") and not seen.has("storm_thrust"),"61 mobile spells and two original weapons")
	replica.free()
	print("ROSTER_TEST ",seen.size()," spells across ",Book.PAGES.size()," pages")

func _test_signature_shots():
	const STEP := 1.0/60
	_reset()
	var p = players[1]
	p.build.held = [Vector2i(Book.DOUBLE_SHOT,5)]
	var target = combat._spawn(R.BRUTE,Vector3.FORWARD*5)
	combat._index_enemies([target])
	combat._cast_step(1,p,STEP,{})
	_check(combat.shots.size()==3,"top Double Shot adds a middle bean")
	for shot in combat.shots.values():
		_check(shot.vel.normalized().dot(shot.pos.direction_to(combat._center(target)))>0.999,"beans converge")
	_reset()
	p = players[1]
	p.build.held = [Vector2i(Book.GUTTER_BALL,5)]
	for i in 16: combat._spawn(R.BRUTE,Vector3.FORWARD*(2+i))
	combat._index_enemies(combat.enemies.values())
	combat._cast_step(1,p,STEP,{})
	for frame in 60:
		for shot in combat.shots.values(): combat._fly(shot,STEP)
	var targets = combat.enemies.values()
	_check(targets.back().hp<targets.back().full,"top Gutter Ball rolls past the normal hit limit")
	_check(is_equal_approx(targets[4].hp,targets[5].hp),"Gutter Ball damage caps after four hits")

func _test_onion_rings():
	const DT = 1.0/60
	for rank in range(1,6):
		_reset()
		var p = players[1]
		p.build.held = [Vector2i(Book.ONION_RING,rank)]
		var targets := []
		for i in rank+1:
			targets.append(combat._spawn(R.BRUTE,Vector3.RIGHT.rotated(Vector3.UP,TAU*i/(rank+1))*3))
		var inside = combat._spawn(R.BRUTE,Vector3.ZERO)
		combat._cast_step(1,p,DT,{})
		for ring in combat.fields.values(): combat._field_step(ring,DT)
		combat.parade.draw_frame(DT)
		_check(combat.parade.spell_fx.props.drawn("onion")==rank+1,"onion count at rank %d" % rank)
		_check(targets.all(func(e): return e.hp<e.full) and inside.hp==inside.full,"each ring hits only along its orbit at rank %d" % rank)
		p.position = Vector3.RIGHT*5
		for ring in combat.fields.values():
			combat._field_step(ring,DT)
			_check(is_equal_approx(ring.pos.distance_to(p.position),3.0),"rings follow their wizard")

		if rank<5:
			var remaining:float = combat.fields.values()[0].life
			p.build.held[0] = Vector2i(Book.ONION_RING,rank+1)
			for ring in combat.fields.values(): combat._field_step(ring,DT)
			_check(combat.fields.size()==rank+2,"rank-up adds one ring mid-orbit")
			for ring in combat.fields.values():
				_check(is_equal_approx(ring.life,remaining-DT),"rank-up preserves ring expiry")

func _test_aimed():
	const DT = 1.0/60
	_reset()
	var p = players[1]
	var kit = p.build
	kit.held = [Vector2i(R.FIRE,1),Vector2i(R.SHOCK,1),Vector2i(R.SNOW,1)]
	kit.toggle_aim(0)
	kit.toggle_aim(1)
	kit.toggle_aim(2)
	_check(kit.aimed==[0,1],"two aimed spells at most")
	var near = combat._spawn(R.BRUTE,Vector3.BACK*5)
	var picked = combat._spawn(R.BRUTE,Vector3(combat.Player.CAMERA_REST.x,0,-14))
	var eye := Vector3(combat.Player.CAMERA_REST.x,combat.Player.CAMERA_PIVOT+combat.Player.CAMERA_REST.y,0)
	p.aim = eye.direction_to(combat._center(picked))
	combat._cast_step(1,p,DT,{"cast":0})
	_check(combat.shots.size()==1 and combat.shots.values()[0].type==R.SNOW,"aimed spells wait while the automatic one fires")
	_check(combat.shots.values()[0].vel.z>0,"automatic spell still picks the nearest enemy")
	combat.shots.clear()
	combat._cast_step(1,p,DT,{"cast":1})
	var shot = combat.shots.values()[0]
	_check(combat.shots.size()==1 and shot.type==R.FIRE and shot.vel.z<0,"first button fires at the crosshair")
	_check(is_equal_approx(shot.power,1.0) and is_equal_approx(combat.automatic[1][0],Book.cooldown(R.FIRE,1.0)),"aimed power and cooldown match automatic")
	combat._cast_step(1,p,DT,{"cast":1})
	_check(combat.shots.size()==1,"holding respects the cooldown")
	combat._cast_step(1,p,DT,{"cast":2})
	_check(picked.hp<picked.full and near.hp==near.full,"second button shocks the enemy under the crosshair")
	# Empty ground: shots land where the crosshair does, shock has nothing to hit.
	combat.shots.clear()
	combat.enemies.clear()
	combat.automatic.clear()
	p.aim = Vector3(0,-0.3,-1).normalized()
	combat._cast_step(1,p,DT,{"cast":3})
	var spot:Vector3 = combat._sight(p).point
	_check(absf(spot.y)<0.01 and combat.shots.size()==1,"crosshair finds the ground")
	shot = combat.shots.values()[0]
	_check(shot.vel.normalized().is_equal_approx((Vector3.UP*1.17).direction_to(spot)),"ground shot flies to the crosshair")
	_check(combat.automatic[1][1]<=0,"shock without an enemy keeps its cooldown")
	combat.automatic.clear()
	kit.held = [Vector2i(Book.STICKY_CONTROL,1)]
	kit.aimed = [0,-1]
	var mark = combat._spawn(R.GRUNT,spot+Vector3.RIGHT*3)
	combat._cast_step(1,p,DT,{"cast":1})
	_check(mark.goo>0 and combat.automatic[1][0]>0,"area spells land on aimed ground")
	# Aim follows the spell while slots around it move.
	kit = Director.Build.new()
	kit.held = [Vector2i(0,1),Vector2i(1,1),Vector2i(3,1),Vector2i(4,2)]
	kit.aimed = [2,1]
	kit.grant(Vector2i(0,1))
	_check(kit.held[kit.aimed[0]]==Vector2i(3,1) and kit.held[kit.aimed[1]]==Vector2i(1,1),"aim survives another spell merging")
	kit.grant(Vector2i(1,1))
	_check(kit.held[kit.aimed[1]]==Vector2i(1,2) and kit.held[kit.aimed[0]]==Vector2i(3,1),"a merged spell stays aimed")
	kit._drop(kit.aimed[0])
	_check(kit.aimed[0]==-1 and kit.held[kit.aimed[1]]==Vector2i(1,2),"removing an aimed spell frees its button")
	kit.aimed = [-1,-1]
	for spell in [Book.CLEAVE,Book.SKEWER,Book.FRYER,Book.ONION_RING,Book.STORM_RANGED,Book.FLAME_TRAP,Book.SENTRY,Book.SQUEEZE_BOTTLE,Book.FROST_CONTROL,Book.BACKSPLASH,-6]:
		kit.held = [Vector2i(spell,1)]
		kit.toggle_aim(0)
		_check(kit.aimed==[-1,-1],"always automatic "+str(spell))
	kit.toggle_aim(7)
	_check(kit.aimed==[-1,-1],"missing slots cannot be aimed")
	for spell in [Book.OIL_FLASK,Book.FLAME_BEAM,Book.DISCUS,Book.FLAME_BOMB,Book.KINETIC_STRIKE,Book.STICKY_CONTROL,Book.TORNADO,Book.BUSTED_KEG,Book.ROLLER,Book.FERMENT,-4]:
		_check(Director.Build.aimable(Vector2i(spell,1)),"aimable "+str(spell))

# Run statuses and ground without letting anybody walk or attack.
func _settle(bodies:Array,time:float):
	for i in ceili(time*60):
		combat.step += 1
		elapsed += 1.0/60
		for f in combat.fields.values(): combat._field_step(f,1.0/60)
		for e in bodies:
			var spot = e.pos
			e.wait = 9.0
			e.push = Vector3.ZERO
			combat._enemy_step(e,1.0/60)
			e.pos = spot
		if combat.step%6==0:
			for id in players: combat.ground.expose(id,players[id])

func _test_water_trail():
	_reset()
	var p = players[1]
	p.hero = 0
	p.velocity = Vector3.RIGHT*6
	combat.step = 12
	combat._cast_step(1,p,1.0/60,{})
	_check(not p.build.item_eligible(18,p,{"Storm":true}),"storm alone lacks a water source")
	p.hero = 4
	_check(p.build.item_eligible(18,p,{"Storm":true}),"passive water enables storm items")
	p.position.y = 2.0
	combat._cast_step(1,p,1.0/60,{})
	p.position.y = 0.0
	p.velocity = Vector3.ZERO
	combat._cast_step(1,p,1.0/60,{})
	p.velocity = Vector3.RIGHT*6
	combat.step = 13
	combat._cast_step(1,p,1.0/60,{})
	_check(combat.fields.is_empty(),"only grounded movement on Raw Dog's passive pulse leaves water")
	combat.step = 24
	combat._cast_step(1,p,1.0/60,{})
	_check(combat.fields.size()==1,"one small drop per pulse")
	if combat.fields.is_empty(): return
	var drop = combat.fields.values()[0]
	_check(drop.type==R.WATER and drop.pos.x<0 and drop.radius<=0.5 and drop.by==1,"trail follows its owner")
	var foe = combat._spawn(R.BRUTE,drop.pos)
	_settle([foe],0.2)
	_check(foe.wet>0 and foe.hp==foe.full,"slime soaks without damage")
	combat._chain(p,Vector3.UP,foe,1,{})
	_check(drop.charge>0,"Shock Mustard charges the trail")
	_settle([],1.1)
	_check(combat.fields.is_empty(),"trail dries quickly")

func _test_water():
	_reset()
	combat.ground.pour(R.WATER,Vector3.ZERO,4.25,1,30)
	var pool = combat.fields.values()
	_check(pool.size()==6 and pool.all(func(f): return combat.ground.touching(f).size()>=3),"a splash is several linked puddles")
	combat.ground.pour(R.WATER,Vector3.ZERO,4.25,1,30)
	_check(combat.fields.size()==6,"pouring again tops up the same puddles")
	combat.ground.pour(R.WATER,Vector3.RIGHT*7,4.25,1,30)
	combat.ground.pour(R.WATER,Vector3.LEFT*20,4.25,1,30)
	var hit = combat._spawn(R.BRUTE,Vector3.ZERO)
	var linked = combat._spawn(R.BRUTE,Vector3.RIGHT*10)
	var apart = combat._spawn(R.BRUTE,Vector3.LEFT*20)
	players[1].position = Vector3.RIGHT*8
	players[2].position = Vector3(8,2,0)
	_settle([hit,linked,apart],0.4)
	_check(hit.wet>0 and linked.wet>0 and scalds.is_empty(),"puddles soak without hurting")
	combat._chain(players[1],Vector3.UP,hit,1,{hit.id:true,linked.id:true,apart.id:true})
	_check(linked.hp==linked.full,"the bolt itself stays on its target")
	_settle([hit,linked,apart],0.1)
	_check(linked.hp==linked.full,"charge takes time to travel")
	_settle([hit,linked,apart],0.25)
	_check(linked.hp<linked.full and linked.shock>0 and apart.hp==apart.full,"charge crosses linked puddles and stops at the gap")
	_settle([hit,linked,apart],0.8)
	_check(linked.shock==0 and combat.fields.values().all(func(f): return f.charge<=0),"charge fades")
	_check(scalds.is_empty() and players[1].ail==2 and players[2].ail==0,"live water still soaks without shocking the caster")
	var spent = linked.hp
	_settle([linked],0.5)
	_check(linked.hp==spent and linked.wet>0,"a drained puddle is safe but still wet")
	# Aim at open water, or let a shocked body fall into it.
	_reset()
	combat.ground.pour(R.WATER,Vector3.FORWARD*12,4.25,1,30)
	var wader = combat._spawn(R.BRUTE,Vector3(3,0,-12))
	_settle([wader],0.35)
	var soaked_hp = wader.hp
	_check(combat._shock_ground(players[1],Vector3.UP,Vector3.FORWARD*12,1),"aimed bolt grounds in water")
	_settle([wader],0.4)
	_check(wader.hp<soaked_hp,"and shocks whoever stands in it")
	_check(not combat._shock_ground(players[1],Vector3.UP,Vector3.BACK*12,1) and not combat._shock_ground(players[1],Vector3.UP,Vector3.FORWARD*60,1),"dry or distant ground wastes nothing")
	_settle([wader],1.0)
	var fallen = combat._spawn(R.GRUNT,Vector3.FORWARD*12)
	soaked_hp = wader.hp
	combat.jolt(fallen,1,3,0.3)
	combat._die(fallen)
	_settle([wader],0.4)
	_check(wader.hp<soaked_hp,"a shocked body discharges as it falls")
	# Mobile rules: water puts out fire and thins other liquids.
	_reset()
	var burning = combat._spawn(R.BRUTE,Vector3.ZERO)
	combat.ground.pour(R.INFERNO,Vector3.ZERO,3.8,1,4)
	_settle([burning],0.1)
	_check(burning.burn>0,"burning ground")
	combat.ground.pour(R.WATER,Vector3.ZERO,4.25,1,4)
	_settle([burning],0.1)
	_check(burning.burn==0 and burning.wet>0 and combat.fields.values().any(func(f): return f.type==R.WATER),"water puts out fire")
	_reset()
	combat.ground.pour(R.GREASE,Vector3.ZERO,1.5,1,5)
	combat.ground.pour(R.WATER,Vector3.ZERO,1.5,1,3)
	_check(combat.fields.size()==1 and combat.fields.values()[0].type==R.GREASE and is_equal_approx(combat.fields.values()[0].life,2.0),"a shallow splash only thins grease")
	combat.ground.pour(R.WATER,Vector3.ZERO,1.5,1,3)
	_check(combat.fields.values()[0].type==R.WATER,"a deeper one displaces it")
	# Bosses take at most 2% of their health a second from statuses.
	_reset()
	var bill = combat._spawn(R.BILL,Vector3.ZERO)
	bill.heat = 5000.0
	bill.burn = 1.0
	_settle([bill],1.0)
	_check(bill.hp>bill.full*0.95 and bill.hp<bill.full,"bosses resist status damage")
	# A crowded arena keeps the newest puddles and never evicts constructs.
	_reset()
	var trap = combat._make_field(Director.Arsenal.OBJECT+Book.KINETIC_TRAP,Vector3.ZERO,1,0,4,60)
	for i in 60: combat.ground.pour(R.WATER,Vector3((i%8)*12-40,0,floori(i/8.0)*12-40),4.25,1,9)
	_check(combat.fields.size()==Director.MAX_FIELDS and combat.fields.has(trap.id),"puddle budget holds")
	# The replica sees which puddles are live.
	_reset()
	combat.ground.pour(R.WATER,Vector3.ZERO,1.5,1,9)
	combat.ground.electrify(Vector3.ZERO,0.5,1,3)
	var peer = Director.new()
	root.add_child(peer)
	peer.setup(self)
	host = false
	peer.apply_snapshot(bytes_to_var(var_to_bytes(combat.snapshot())))
	_check(peer.fields.values()[0].live,"replicated charge")
	peer.free()
	host = true

func _burning() -> Array:
	return combat.fields.values().filter(func(f): return f.type==R.INFERNO)

func _test_kraut():
	_reset()
	players[2].position = Vector3.RIGHT*40
	combat._impact(R.GAS,Vector3.ZERO,1,1)
	var acid = combat.fields.values()[0]
	_check(acid.type==R.ACID and combat.fields.values().all(func(f): return f.type==R.ACID),"kraut leaves acid")
	var eaten = combat.ground.pour(R.GREASE,Vector3.RIGHT*3.6,1.5,1,5)
	var body = combat._spawn(R.BRUTE,Vector3.ZERO)
	body.hp = 900.0
	_settle([body],2.0)
	_check(body.toxic>0 and body.wet>0 and body.hp<900,"acid corrodes and soaks")
	_check(eaten.life<2.8,"acid eats the grease beside it")
	_settle([body],1.5)
	_check(combat.fields.values().any(func(f): return f.type==R.GAS),"acid gives off poison")
	_check(combat.ground.electrify(Vector3.ZERO,0.5,1,3)>1,"acid conducts")
	_settle([],0.1)
	_check(players[1].ail==0 and scalds.is_empty(),"friendly acid, fumes and charge spare the caster")
	var drops:int = combat.fields.size()
	combat.ground._drop(R.INFERNO,acid.pos,1.2,1,3)
	_check(combat.fields.size()==drops,"acid douses fire")
	# Deaths bleed and pass corrosion on.
	_reset()
	var sick = combat._spawn(R.GRUNT,Vector3.ZERO)
	var near = combat._spawn(R.GRUNT,Vector3.RIGHT*2)
	var far = combat._spawn(R.GRUNT,Vector3.RIGHT*6)
	sick.toxic = 2.0
	sick.venom = 9.0
	combat._die(sick)
	_check(near.toxic==1.0 and near.venom==9 and far.toxic==0,"corrosion passes to neighbours")
	var stain = combat.fields.values().filter(func(f): return f.type==R.BLOOD)
	_check(stain.size()==1,"bodies leave blood")
	_check(combat.ground.electrify(Vector3.ZERO,0.2,1,3)==0,"blood carries no charge")
	_check(not combat.ground.burn_area(Vector3.ZERO,0.5,1) and stain[0].type==R.INFERNO,"blood burns without a blast jump")
	_reset()
	combat.ground.pour(R.WATER,Vector3.ZERO,2,1,9)
	combat._bleed(combat._spawn(R.GRUNT,Vector3.ZERO))
	_check(combat.fields.values().all(func(f): return f.type==R.WATER),"blood dissolves in water")
	# Stains give way before spells do.
	_reset()
	for i in Director.MAX_FIELDS+20: combat.ground._drop(R.GREASE if i<20 else R.BLOOD,Vector3((i%20)*5-50,0,(i/20)*5),1.2,1,12)
	var newest = combat.ground._drop(R.WATER,Vector3(0,0,-60),1.2,1,12)
	_check(newest!=null and combat.fields.size()==Director.MAX_FIELDS and combat.fields.values().filter(func(f): return f.type==R.GREASE).size()==20,"blood makes room for spells")

func _ground(type:int) -> Array:
	return combat.fields.values().filter(func(f): return f.type==type)

# Cast one spell at one tier into a small crowd and let it play out.
func _demo(spell:int,tier:int,seconds:float,before:=Callable()) -> Array:
	_reset()
	elapsed = 50
	combat.next_spawn = INF
	players[2].hp = 0.0
	var p = players[1]
	p.build.held = [Vector2i(spell,tier)]
	p.velocity = Vector3.RIGHT*6
	var crowd := []
	for at in [Vector3(0,0,-4),Vector3(1.5,0,-5),Vector3(-1.5,0,-7),Vector3(0,0,-13),Vector3(0,0,4)]:
		var e = combat._spawn(R.BRUTE,at)
		e.hp = 5000.0
		e.full = 5000.0
		e.wait = 99.0
		crowd.append(e)
	if spell==Book.NECROMANCY: combat.ground.pour(R.BLOOD,Vector3.FORWARD*2,1.5,1,12)
	if before.is_valid(): before.call()
	combat._index_enemies(crowd)
	combat._cast_step(1,p,1.0/60,{})
	p.build.held = []
	if spell==Book.BACKSPLASH:
		p.build.held = [Vector2i(spell,tier)]
		combat.arsenal.on_hurt(combat,1,p)
	for i in ceili(seconds*60):
		elapsed += 1.0/60
		combat.tick(1.0/60,{})
	return crowd

func _loss(crowd:Array) -> float:
	return crowd.reduce(func(sum,e): return sum+e.full-e.hp,0.0)

# A spell that finds nothing to do tries again on the next tick. It must not
# draw anything until it goes off, or a moving wizard leaves a trail of it.
func _test_refused_casts():
	for spell in Book.SPELLS.size():
		_reset()
		combat.next_spawn = INF
		players[2].hp = 0.0
		var p = players[1]
		p.build.held = [Vector2i(spell,1)]
		var e = combat._spawn(R.BRUTE,Vector3.FORWARD*20)
		combat._index_enemies([e])
		for i in 5:
			combat.events.clear()
			combat._cast_step(1,p,1.0/60,{})
			if combat.automatic[1][0]>0: break
			_check(combat.events.is_empty(),"refused cast stays invisible "+Book.SPELLS[spell].id)
	# Flash Freeze waits for company, then goes off once.
	_reset()
	combat.next_spawn = INF
	players[2].hp = 0.0
	players[1].build.held = [Vector2i(Book.FROST_CONTROL,1)]
	var foe = combat._spawn(R.BRUTE,Vector3.FORWARD*20)
	combat.ground.pour(R.WATER,Vector3.ZERO,1.5,1,20)
	for i in 30: combat._cast_step(1,players[1],1.0/60,{})
	_check(combat.automatic[1][0]<=0,"flash freeze stays ready without a victim")
	_check(_ground(R.ICE).is_empty(),"flash freeze leaves puddles alone until it goes off")
	foe.pos = Vector3.FORWARD*5
	combat.events.clear()
	for i in 30: combat._cast_step(1,players[1],1.0/60,{})
	_check(combat.events.filter(func(row): return row[0]=="blast").size()==1,"flash freeze bursts once")
	_check(foe.cold>0 or foe.ice>0,"flash freeze chills its victim")

func _test_depth():
	for index in Book.SPELLS.size():
		var low := _loss(_demo(index,1,2.5))
		var high := _loss(_demo(index,5,2.5))
		if index not in [Book.GRISTLE_TANK,Book.FROST_CONTROL,Book.SQUEEZE_BOTTLE,Book.BUSTED_KEG]:
			_check(high>low,"tier 5 outdoes tier 1: %s %d %d" % [Book.SPELLS[index].id,low,high])
		_check(combat.arsenal.tier==1,"tier does not leak "+Book.SPELLS[index].id)
	# Spells that leave ground behind.
	for row in [[Book.FLAME_BOMB,R.INFERNO],[Book.ROT_BOMB,R.GAS],[Book.TIDE_BOUNCE,R.WATER],[Book.GRISTLE_ON_HIT,R.BLOOD],
			[Book.ROT_RANGED,R.ACID],[Book.FERMENT,R.ACID],[Book.BUSTED_KEG,R.WATER],[Book.NACHO_PUMP,R.LAVA],[Book.SQUEEZE_BOTTLE,R.SYRUP]]:
		_demo(row[0],1,1.6)
		_check(not _ground(row[1]).is_empty(),"leaves ground "+Book.SPELLS[row[0]].id)
	for row in [[Book.SNOWBALL,R.ICE],[Book.FROST_STRIKE,R.ICE],[Book.FROST_CONTROL,R.ICE],[Book.FLAME_SWEEP,R.INFERNO],[Book.FIREBOLT,R.INFERNO]]:
		_demo(row[0],5,0.8)
		_check(not _ground(row[1]).is_empty(),"top tier leaves ground "+Book.SPELLS[row[0]].id)
	# Spells that carry ground with them.
	_demo(Book.SENTRY,1,1.5,func():
		combat.ground.pour(R.WATER,Vector3.FORWARD*3,1.5,1,20)
		for e in combat.enemies.values(): e.pos = Vector3.FORWARD*(10+e.id))
	_check(_ground(R.WATER).any(func(f): return f.pos.z<-6),"cart squirts its puddle")
	_demo(Book.DISCUS,1,1.4,func(): combat.ground.pour(R.GREASE,Vector3.FORWARD*2,1.9,1,20))
	_check(_ground(R.GREASE).size()>1,"croissant trails grease")
	_demo(Book.TORNADO,1,2.0,func(): combat.ground.pour(R.ACID,Vector3.FORWARD*4,2.5,1,20))
	_check(_ground(R.ACID).any(func(f): return absf(f.pos.x)>3.0),"grinder flings acid")
	var caught := _demo(Book.TORNADO,1,1.0,func(): combat.ground.pour(R.INFERNO,Vector3.FORWARD*4,1.9,1,20))
	_check(caught[2].burn>0,"grinder carries fire")
	# A keg keeps running and stops between waves.
	_demo(Book.BUSTED_KEG,1,7.0)
	_check(_ground(R.WATER).size()>3,"keg keeps flowing")
	combat.ground.reset()
	_check(combat.ground.seeps.is_empty(),"springs stop between waves")
	# Kraut plague.
	_reset()
	players[1].build.held = [Vector2i(Book.ACID_SPRAY,5)]
	var sick = combat._spawn(R.GRUNT,Vector3.ZERO)
	var near = combat._spawn(R.GRUNT,Vector3.RIGHT*2)
	sick.toxic = 0.5
	combat._die(sick)
	_check(near.toxic==0.5,"top kraut passes everything on")
	_demo(Book.FLAME_DEPLOYABLE,1,0.1)
	for i in 4:
		combat.automatic.clear()
		players[1].build.held = [Vector2i(Book.FLAME_DEPLOYABLE,1)]
		combat._cast_step(1,players[1],0.1,{})
	_check(_ground(Director.Arsenal.OBJECT+Book.FLAME_DEPLOYABLE).size()==3,"three pots at most")

func _step(seconds:float):
	for i in ceili(seconds*60):
		elapsed += 1.0/60
		combat.tick(1.0/60,{})

# A tight pack in front of the wizard and a second one within a leap of it.
func _packs(recipe:int,hp:float) -> Array:
	_reset()
	elapsed = 50
	combat.next_spawn = INF
	players[2].hp = 0.0
	var mobs := []
	for at in [Vector3(0,0,-9),Vector3(2,0,-9),Vector3(-2,0,-9),Vector3(1,0,-22),Vector3(-1,0,-22)]:
		var e = combat._spawn(R.GRUNT,at)
		e.hp = hp
		e.full = hp
		e.wait = 99.0
		mobs.append(e)
	combat._index_enemies(mobs)
	players[1].build.held = [Vector2i(-1-recipe,5)]
	combat._cast_step(1,players[1],1.0/60,{})
	players[1].build.held = []
	return mobs

func _parts(spell:int) -> Array:
	return _ground(Director.Arsenal.OBJECT+spell).filter(func(f): return f.has("fused"))

func _test_fusion():
	const Fusion = Director.Fusion
	# Primed first, set off a moment later, and only a kill carries it on.
	for row in [[Fusion.TRIPLE,"oil"],[Fusion.MONSOON,"wet"],[Fusion.PLATTER,"cube"]]:
		var crowd := _packs(row[0],5000.0)
		_step(0.1)
		_check(crowd[0][row[1]]>0 and crowd[0].hp==5000,"fusion primes first "+row[1])
		_step(0.4)
		_check(crowd[0].hp<5000,"fusion goes off "+row[1])
		_step(0.6)
		_check((crowd[3].hp<5000)==(row[0]==Fusion.MONSOON),"survivors stop the chain "+row[1])
		crowd = _packs(row[0],60.0)
		_step(1.2)
		_check(crowd.all(func(e): return e.hp<=0),"a kill carries the chain "+row[1])
		_check(combat.fusion.longest==2,"second burst counted "+row[1])
		_step(3)
		_check(combat.fusion.reactions.is_empty() and combat.arsenal.tier==1,"chain settles "+row[1])
	# A chain never runs past three bursts.
	_packs(Fusion.TRIPLE,20.0)
	for i in 6:
		var e = combat._spawn(R.GRUNT,Vector3(0,0,-35-i*12))
		e.hp = 20.0
		e.wait = 99.0
	_step(4)
	_check(combat.fusion.longest==3,"three bursts at most %d" % combat.fusion.longest)
	# Frankensausage: one grinder, fed by blood, launching biters.
	var meat := _packs(Fusion.SAUSAGE,5000.0)
	combat.fusion.cast(1,players[1],Fusion.SAUSAGE,Vector3.ZERO,1.0)
	_check(_parts(Book.TORNADO).size()==1,"one grinder at a time")
	_step(1.05)
	_check(_parts(Book.NECROMANCY).size()==2 and _parts(Book.TORNADO)[0].fuel==0,"two sausages from stock %d" % _parts(Book.NECROMANCY).size())
	combat.ground.pour(R.BLOOD,meat[0].pos,1.5,1,12)
	_step(0.6)
	_check(_parts(Book.NECROMANCY).any(func(f): return f.age<0.6),"blood makes another")
	_check(meat[0].hp<5000,"grinder hurts")
	_step(8)
	_check(_parts(Book.TORNADO).is_empty() and _parts(Book.NECROMANCY).is_empty(),"grinder and sausages end")
	# Rotten Candy: coats, then the fallen split.
	var sweets := _packs(Fusion.CANDY,5000.0)
	_step(0.6)
	_check(sweets.any(func(e): return e.candy==0 and e.toxic>0 and e.goo>0),"candy coats")
	for e in sweets: if e.candy==0: e.hp = 0
	_step(0.5)
	_check(_parts(Book.STICKY_BOUNCE).any(func(f): return f.gen==1),"fallen pop into candies")
	for i in 40: combat.fusion._toss(1,Vector3.ZERO,Vector3.RIGHT,1.0,0)
	_check(_parts(Book.STICKY_BOUNCE).size()==Fusion.MAX_CANDIES,"candy cap")
	_step(5)
	# Dijon Dynamo: three rings orbit, land, link up and send smaller ones on.
	var linked := _packs(Fusion.DYNAMO,5000.0)
	_check(_parts(Book.ONION_RING).size()==3,"three rings")
	_check(not combat.fusion.cast(1,players[1],Fusion.DYNAMO,Vector3.ZERO,1.0),"one set of rings at a time")
	_step(1.6)
	_check(linked[0].shock>0 and linked[0].hp<5000,"rings trade lightning")
	_step(1.5)
	_check(_parts(Book.ONION_RING).any(func(f): return f.gen==1),"rings leap on")
	# Clients see every part through the ordinary construct records.
	_packs(Fusion.DYNAMO,5000.0)
	combat.fusion.cast(1,players[1],Fusion.SAUSAGE,Vector3.RIGHT*5,1.0)
	combat.fusion.cast(1,players[1],Fusion.CANDY,Vector3.RIGHT*5,1.0)
	var data = combat.snapshot()
	var peer = Director.new()
	root.add_child(peer)
	peer.setup(self)
	host = false
	peer.apply_snapshot(data)
	host = true
	for f in combat.fields.values():
		if f.has("fused"): _check(peer.fields.has(f.id) and peer.fields[f.id].type==f.type and absf(peer.fields[f.id].radius-f.radius)<0.01,"peer sees fused part")
	peer.free()
	# The owner leaving ends it.
	players[1].hp = 0.0
	_step(0.1)
	_check(_parts(Book.TORNADO).is_empty() and _parts(Book.ONION_RING).is_empty(),"parts end with their owner")

func _boss(type:int,far:float):
	_reset()
	elapsed = 50
	players[2].hp = 0.0
	players[1].position = Vector3.FORWARD*far
	combat._spawn_boss(type,Vector3.ZERO)
	var boss = combat.enemies[combat.boss_id]
	boss.wait = 0.0
	return boss

func _test_bosses():
	# Bill lunges to close a gap and rolls fire up close.
	for row in [[24.0,R.RUSH],[9.0,R.WAVE]]:
		var bill = _boss(R.BILL,row[0])
		_step(0.05)
		_check(bill.action==row[1],"Bill picks by range %d" % row[1])
		_step(R.WIND[row[1]])
		combat.parade.draw_frame(0.016)
		_check(combat.parade.spell_fx.brush.batch.multimesh.visible_instance_count>0,"Bill's attack uses spell flames")
	_reset()
	var blade = combat._shoot(R.PAN,Vector3.UP,Vector3.FORWARD*16,1,-1)
	combat._fly(blade,1.0/60)
	combat.effect(combat.events)
	_check(combat.parade.spell_fx.bursts.any(func(b): return b.spell==Book.DISCUS),"cleaver hits use the Discus slash")
	# The Cook keeps his distance, throws up close and leaps from afar.
	var cook = _boss(R.COOK,5.0)
	_step(0.05)
	_check(cook.action==R.FAN,"The Cook throws up close")
	cook.wind = 0.0
	cook.action = R.WALK
	cook.wait = 9.0
	_step(0.5)
	_check(cook.pos.z>1,"The Cook backs off")
	cook = _boss(R.COOK,28.0)
	_step(0.05)
	_check(cook.action==R.LEAP and _ground(R.MARK).size()==1,"The Cook marks his landing")
	var mark = _ground(R.MARK)[0]
	_check(mark.pos.distance_to(Vector3.FORWARD*28)<0.6,"he aims for where you stood")
	players[1].position = Vector3(12,0,-28)
	_step(R.WIND[R.LEAP]+0.2)
	_check(cook.air>0 and cook.hop>0.2 and cook.pos.z<-5 and mark.radius>2.5,"The Cook flies")
	var flight:float = cook.hop
	cook.from_hop = flight-0.1
	combat.draw_between(0.5,0.016)
	_check(cook.hop==flight,"drawing a leap between ticks leaves it alone")
	combat.encase(cook)
	_check(cook.cube==0,"no freezing in mid air")
	# Clients draw the same flight and landing spot from a snapshot.
	var peer = Director.new()
	root.add_child(peer)
	peer.setup(self)
	var data = combat.snapshot()
	host = false
	peer.apply_snapshot(data)
	var remote = peer.enemies[cook.id]
	_check(remote.action==R.LEAP and absf(remote.hop-cook.hop)<0.01 and remote.wind==0,"peer sees the leap")
	_check(peer.fields[mark.id].type==R.MARK and absf(peer.fields[mark.id].radius-mark.radius)<0.01,"peer sees the landing spot")
	var height:float = remote.hop
	peer._process(0.016)
	var swipes = peer.parade.spell_fx.brush.batch.multimesh
	_check(swipes.visible_instance_count>=2,"peer draws landing swipes")
	_check(remote.hop>height,"peer carries the leap between snapshots")
	host = true
	peer.free()
	players[2].hp = 100.0
	players[2].position = Vector3(2,0,-27)
	combat.parade.draw_frame(0.016)
	_step(0.4)
	_check(damage.get(2)==30 and not damage.has(1) and _ground(R.MARK).is_empty() and cook.hop==0 and cook.action!=R.LEAP,"landing hits whoever stayed")
	_check(combat.parade.spell_fx.bursts.any(func(b): return b.spell==Book.STONE_SHOT and b.radius==R.LEAP_BLAST),"landing uses kinetic spell impact")
	# He falls in mid leap and leaves no marker behind.
	cook = _boss(R.COOK,28.0)
	_step(0.9)
	cook.hp = 0.0
	_step(0.1)
	_check(_ground(R.MARK).is_empty() and combat.boss_id<0,"marker goes with him")
	wins = 0
	# Ice holds a boss for at most 0.4 of every second.
	var bill = _boss(R.BILL,12.0)
	var held := 0
	for i in 300:
		combat.encase(bill)
		_step(1.0/60)
		if bill.cube>0: held += 1
	_check(held>60 and held<=130,"boss held %d of 300 ticks" % held)
	# Fire and spit leave their mark on a wizard.
	_reset()
	combat.next_spawn = INF
	players[2].hero = 4
	players[2].position = Vector3(7,0,0)
	players[1].position = Vector3(7,0,0)
	combat._field(R.FIRE_WAVE,Vector3.BACK*3,1)
	_step(0.5)
	_check(damage.get(1)==20 and players[1].ail&1,"fire wall burns")
	_check(damage.get(2)==damage.get(1)*1.25,"fire vulnerability increases wave damage by a quarter")
	_reset()
	combat.next_spawn = INF
	players[2].hp = 0.0
	combat._shoot(R.GLOB,Vector3(0,1,-3),Vector3.BACK*16,1,-1)
	_step(0.4)
	_check(damage.get(1)==8 and players[1].ail&32,"spit corrodes")
	_check(not _ground(R.ACID).is_empty() and combat.fields.values()[0].full<=1.3,"spit leaves a little acid")
	combat._shoot(R.GLOB,Vector3(30,9,-3),Vector3.UP*4,1,-1)
	_step(2.5)
	_check(_ground(R.ACID).all(func(f): return f.pos.x<20),"spit that fades in the air leaves nothing")
	# A spit pool inside a larger friendly pool keeps its own reach and lifetime.
	_reset()
	players[1].position = Vector3.UP*4
	players[2].position = Vector3.RIGHT*1.8
	combat.ground.pour(R.ACID,Vector3.ZERO,1.95,1,12)
	var spit = combat._shoot(R.GLOB,Vector3.UP*0.2,Vector3.DOWN*12,1,-1)
	combat._fly(spit,1.0/60)
	players[1].position = Vector3.ZERO
	_settle([],0.2)
	_check(damage.is_empty() and players[1].ail&32 and scalds.has(1) and not scalds.has(2),"only the spit footprint corrodes wizards")
	combat.ground.pour(R.ACID,Vector3.ZERO,1.95,1,12)
	players[2].position = Vector3.RIGHT*1.4
	_settle([],2.5)
	_check(players[2].ail==32 and scalds.has(2),"spit fumes reach beyond the enemy pool")
	_settle([],3.5)
	_check(players[1].ail==0 and not _ground(R.ACID).is_empty(),"friendly acid cannot prolong enemy corrosion")

func _test_contact():
	const DT = 1.0/60
	_reset()
	var body = combat._spawn(R.GRUNT,Vector3.ZERO)
	var edge := Vector3.BACK
	var fast := Vector3.FORWARD*Director.Player.SLIDE_SPEED_LIMIT
	var threshold := Vector3.FORWARD*Director.Player.BREAKTHROUGH_SPEED
	var glance := Vector3(8,0,-20)
	_check(combat.clip_motion(edge,glance,DT).is_equal_approx(Vector3.RIGHT*8),"glancing contact keeps lateral speed")
	_check(combat.clip_motion(edge,threshold*0.999,DT)==Vector3.ZERO,"just below breakthrough speed the crowd still blocks")
	_check(combat.clip_motion(Vector3(1.01,0,1),fast,DT)==fast,"a narrow miss at slide speed stays clear")
	_check(combat.clip_motion(edge*0.8,-fast,DT)==-fast,"overlap never blocks an escape")
	_check(body.push==Vector3.ZERO,"slow contacts, misses and exits do not shove enemies")
	_check(combat.clip_motion(edge,threshold,DT)==threshold and absf(body.push.x)>0,"a head-on hit at the threshold shoves the grunt sideways")
	var shove:Vector3 = body.push
	combat.clip_motion(edge,fast,DT)
	_check(body.push==shove and body.hp==body.full,"repeat contact stacks neither knockback nor damage")
	var replica = Director.new()
	root.add_child(replica)
	replica.setup(self)
	var packet = combat.snapshot()
	host = false
	replica.apply_snapshot(packet)
	_check(replica.clip_motion(edge,glance,DT).is_equal_approx(Vector3.RIGHT*8),"client predicts the same contact from a snapshot")
	_check(replica.clip_motion(edge,threshold,DT)==threshold and not replica.enemies[body.id].has("push"),"client predicts passage without moving the enemy")
	replica.free()
	host = true
	body.hp = 0
	_check(combat.clip_motion(edge,glance,DT)==glance,"defeated enemies leave the path clear")
	var cook = combat._spawn(R.COOK,Vector3.ZERO)
	_check(combat.clip_motion(Vector3(0,2,2),fast,DT).length()<2,"a boss blocks a low jump")
	cook.hop = 0.5
	_check(combat.clip_motion(edge,fast,DT)==fast,"a wizard can run under the airborne Cook")
	_reset()
	var brute = combat._spawn(R.BRUTE,Vector3.RIGHT*1.36)
	brute.wait = 5.0
	for i in 10: combat._enemy_step(brute,DT)
	_check(combat.clip_motion(Vector3.ZERO,Vector3.ZERO,DT).length()<0.001,"walking into reach does not shove an idle wizard")

func _test_cheese():
	_reset()
	players[2].position = Vector3.RIGHT*2.2
	var cheese = combat.ground.pour(R.LAVA,Vector3.ZERO,1.5,1,9)
	var fuel = combat.ground.pour(R.GREASE,Vector3.RIGHT*2.2,1.5,1,9)
	var body = combat._spawn(R.BRUTE,Vector3.ZERO)
	body.wet = 3.0
	body.hp = 900.0
	_settle([body],0.4)
	_check(fuel.type==R.INFERNO,"molten cheese lights fuel")
	_check(scalds.is_empty() and players[1].ail==0 and players[2].ail==0,"molten cheese and its fire spare both wizards")
	_check(body.burn>4 and body.wet==0 and body.hp<900,"molten cheese burns through a soaking")
	combat._impact(R.WATER,Vector3.ZERO,1,1)
	_check(cheese.type==R.CRUST,"water sets cheese")
	_settle([],3.2)
	_check(not combat.fields.has(cheese.id),"crust crumbles")
	_reset()
	cheese = combat.ground.pour(R.LAVA,Vector3.ZERO,1.5,1,1.5)
	var pool = combat.ground.pour(R.WATER,Vector3.RIGHT*2.2,1.5,1,3)
	_settle([],0.8)
	_check(cheese.type==R.CRUST and pool.life<1.5,"cheese and water spend each other")
	cheese = combat.ground.pour(R.LAVA,Vector3.BACK*20,1.5,1,5)
	combat._impact(R.SNOW,Vector3.BACK*20,1,1)
	_check(cheese.type==R.CRUST,"snow sets cheese")

func _test_cold():
	_reset()
	players[1].position = Vector3.BACK*30
	players[2].position = Vector3.BACK*30
	var walker = combat._spawn(R.GRUNT,Vector3.ZERO)
	var free = combat._spawn(R.GRUNT,Vector3.RIGHT*12)
	for e in [walker,free]:
		e.hp = 900.0
		e.wait = 99.0
	combat.chill(walker,3.0)
	for i in 60:
		for e in [walker,free]: combat._enemy_step(e,1.0/60)
	_check(walker.pos.z>0.3 and walker.pos.z<free.pos.z*0.4,"chilled enemies crawl")
	for i in 100: combat._enemy_step(walker,1.0/60)
	_check(walker.cube>0 and walker.cold==0,"a long chill encases")
	var stuck:Vector3 = walker.pos
	combat._damage(walker,1,Vector3.ZERO,R.SHOCK)
	combat._enemy_step(walker,0.2)
	_check(walker.pos==stuck and walker.cube>0,"encased enemies hold still")
	var hp:float = walker.hp
	combat.arsenal._hit(combat,1,Book.STORM_PIERCE,walker,Vector3.ZERO,1.0,10)
	_check(is_equal_approx(hp-walker.hp,10) and walker.cube>0,"light hits leave the ice alone")
	hp = walker.hp
	var beside = combat._spawn(R.GRUNT,walker.pos+Vector3.RIGHT*2)
	combat.arsenal._hit(combat,1,Book.STONE_SHOT,walker,Vector3.ZERO,1.0,10)
	_check(is_equal_approx(hp-walker.hp,30) and walker.cube==0 and walker.ice==0 and beside.hp<beside.full,"a heavy hit triples and throws shards")
	combat.chill(walker,1.0)
	hp = walker.hp
	combat.arsenal._hit(combat,1,Book.CLEAVE,walker,Vector3.ZERO,1.0,10)
	_check(is_equal_approx(hp-walker.hp,20),"a chilled body takes double")
	var boss = combat._spawn(R.BILL,Vector3.LEFT*30)
	combat.encase(boss)
	_check(boss.cube<R.ENCASE_HOLD*0.3,"bosses break out sooner")
	# Water freezes, stops conducting, then thaws.
	_reset()
	var pool = combat.ground.pour(R.WATER,Vector3.ZERO,1.5,1,9)
	var fuel = combat.ground.pour(R.GREASE,Vector3.RIGHT*4,1.5,1,9)
	combat._impact(R.SNOW,Vector3.RIGHT*2,1,1)
	_check(pool.type==R.ICE and combat.ground.slick(Vector3.ZERO) and not combat.ground.slick(Vector3.RIGHT*4),"snow freezes water into a slick sheet")
	_check(combat.ground.electrify(Vector3.ZERO,0.5,1,3)==0,"ice does not conduct")
	_check(not combat.ground.burn_area(fuel.pos,1,1) and fuel.type==R.GREASE,"frosted fuel will not light")
	elapsed += 5
	_check(combat.ground.burn_area(fuel.pos,1,1),"and lights again once it warms")
	var skater = combat._spawn(R.GRUNT,Vector3.ZERO)
	_settle([skater],0.4)
	_check(skater.slip>0,"enemies slide on ice")
	host = false
	var replica = Director.new()
	root.add_child(replica)
	replica.setup(self)
	combat.encase(skater)
	replica.apply_snapshot(bytes_to_var(var_to_bytes(combat.snapshot())))
	_check(replica.ground.slick(Vector3.ZERO) and replica.enemies[skater.id].cube>0,"peers see the same ice")
	replica.free()
	host = true
	combat.ground.burn_area(Vector3.ZERO,1,1)
	_check(pool.type==R.WATER,"fire melts ice back to water")
	combat.chill(skater,3)
	combat.ground._touch(pool,skater)
	_check(pool.type==R.ICE,"a chilled enemy freezes the water it wades in")
	pool.life = 0.01
	combat._field_step(pool,0.1)
	_check(pool.type==R.WATER and combat.fields.has(pool.id),"old ice thaws into water")

func _test_fire():
	_reset()
	combat.ground.pour(R.GREASE,Vector3.ZERO,3.8,1,20)
	combat.ground.pour(R.GREASE,Vector3.RIGHT*6,3.8,1,20)
	combat.ground.pour(R.GREASE,Vector3.LEFT*14,3.8,1,20)
	var bather = combat._spawn(R.BRUTE,Vector3.RIGHT*8)
	bather.hp = 900.0
	_settle([bather],0.4)
	combat._impact(R.FIRE,Vector3.LEFT*3.5,1,1)
	var first := _burning().size()
	_check(first>0 and first<8 and bather.burn==0,"fire starts where it lands")
	_settle([bather],1.4)
	_check(_burning().size()>first and bather.burn>0,"fire creeps through linked grease")
	_check(scalds.is_empty() and players[1].ail==0 and players[2].ail==0,"friendly grease and spreading flames spare both wizards")
	_check(combat.fields.values().any(func(f): return f.type==R.GREASE and f.pos.x < -9),"separate grease stays cold")
	var oiled:float = bather.heat
	var dry = combat._spawn(R.BRUTE,Vector3.BACK*20)
	combat.scorch(dry,1.3)
	_check(is_equal_approx(oiled,dry.heat*2) and bather.burn>dry.burn-0.4,"oil burns twice as hot")
	# Syrup is slower to catch than grease.
	_reset()
	var sticky = combat.ground.pour(R.SYRUP,Vector3.RIGHT*2,1.5,1,20)
	var slick = combat.ground.pour(R.GREASE,Vector3.LEFT*2,1.5,1,20)
	combat.ground.pour(R.INFERNO,Vector3.ZERO,1.5,1,9)
	_settle([],0.3)
	_check(slick.type==R.INFERNO and sticky.type==R.SYRUP,"grease catches first")
	_settle([],0.3)
	_check(sticky.type==R.INFERNO and sticky.hot<1,"syrup catches later and burns cooler")
	# Water protects bodies and is boiled away by a neighbouring fire.
	_reset()
	var pool = combat.ground.pour(R.WATER,Vector3.RIGHT*1.2,1.5,1,3.0)
	combat.ground.pour(R.INFERNO,Vector3.LEFT*0.8,1.5,1,9)
	_settle([],1.8)
	_check(not combat.fields.has(pool.id) and combat.deeds.has("boiled"),"fire boils neighbouring water")
	var wet = combat._spawn(R.BRUTE,Vector3.BACK*20)
	wet.wet = 1.0
	combat.scorch(wet,1)
	_check(wet.burn==0 and wet.wet<1,"soaked bodies steam before they burn")
	# Burning bodies carry fire.
	_reset()
	combat.ground.pour(R.GREASE,Vector3.ZERO,1.5,1,20)
	var torch = combat._spawn(R.BRUTE,Vector3.RIGHT*6)
	combat.scorch(torch,1)
	_settle([torch],0.3)
	_check(_burning().is_empty(),"torch is still outside")
	torch.pos = Vector3.ZERO
	_settle([torch],0.4)
	_check(_burning().size()==1,"a burning enemy lights the grease it walks into")
	var neighbour = combat._spawn(R.GRUNT,torch.pos+Vector3.RIGHT)
	torch.burn = 1.0
	combat._die(torch)
	_check(neighbour.burn>0,"and passes fire on as it falls")
	# Friendly grease cannot amplify an enemy burn.
	_reset()
	players[2].position = Vector3.RIGHT*40
	combat.ground.pour(R.GREASE,players[2].position,1.5,1,30)
	_settle([],0.2)
	_check(players[2].ail==0,"friendly grease leaves no oil on wizards")
	for id in players: combat.ground.afflict(id,"burn",3.0)
	_settle([],1.0)
	_check(players[1].ail&1 and scalds[1]>5 and scalds[2]==scalds[1],"enemy burn still hurts equally on friendly grease")
	players[1].position = Vector3.LEFT*30
	combat.ground.pour(R.WATER,players[1].position,1.5,1,9)
	_settle([],0.2)
	_check(players[1].ail==2,"water puts a burning wizard out")
	# Bill's sheet of flame lights fuel everywhere except its gaps.
	_reset()
	players[1].position = Vector3.UP*50
	players[2].position = Vector3.UP*50
	var struck = combat.ground.pour(R.GREASE,Vector3(7,0,-8),1.5,1,20)
	var gap = combat.ground.pour(R.GREASE,Vector3(0,0,-8),1.5,1,20)
	combat._field(R.FIRE_WAVE,Vector3.ZERO,1)
	_settle([],1.0)
	_check(struck.type==R.INFERNO and gap.type==R.GREASE,"flames light fuel outside the gaps")
	var linked = combat.ground.pour(R.GREASE,struck.pos+Vector3.RIGHT*2,1.5,1,20)
	_check(combat.ground.touching(struck).has(linked),"fresh grease touches Bill's fire")
	players[1].position = struck.pos
	players[2].position = linked.pos
	_settle([],0.4)
	_check(players[1].ail&1 and scalds.has(1) and players[2].ail&1 and scalds.has(2),"Bill's fire stays dangerous as it spreads after the wall passes")

func _test_damage_numbers():
	const DT = 1.0/60
	_reset()
	var grunt = combat._spawn(R.GRUNT,Vector3.FORWARD*8)
	var brute = combat._spawn(R.BRUTE,Vector3.RIGHT*9)
	brute.burn = 1.0
	brute.heat = 8.0
	combat._damage(grunt,5,grunt.pos)
	combat._damage(grunt,40,grunt.pos)
	combat._damage(grunt,3,grunt.pos)
	combat.tick(DT,{})
	var numbers = combat.parade.numbers
	_check(numbers.size()==1 and numbers[0].label=="19" and numbers[0].lethal,"same-tick hits show only HP lost, without overkill")
	var replica = Director.new()
	root.add_child(replica)
	replica.setup(self)
	host = false
	replica.effect(bytes_to_var(var_to_bytes(last_fx)))
	var remote = replica.parade.numbers
	_check(remote.size()==1 and remote[0].pos.is_equal_approx(grunt.pos+Vector3.UP*2.1) and remote[0].label=="19" and remote[0].lethal,"lethal number survives the wire without a target snapshot")
	replica.parade.draw_frame(replica.parade.NUMBER_LIFE)
	_check(remote.is_empty(),"damage numbers expire")
	replica.free()
	host = true
	for i in 13: combat.tick(DT,{})
	_check(numbers.size()==1,"no per-frame burn spam")
	combat.tick(DT,{})
	_check(numbers.size()==2 and numbers.back().label=="2" and not numbers.back().lethal and combat.damage_dealt==19,"burn totals a quarter second without granting direct-hit healing")
	brute.hp = 0.1
	combat.tick(DT,{})
	_check(numbers.size()==2 and not combat.enemies.has(brute.id),"a lethal burn that rounds to zero shows no number")
	brute = combat._spawn(R.BRUTE,Vector3.RIGHT*9)
	brute.burn = 1.0
	brute.heat = 60.0
	brute.hp = 0.6
	combat.tick(DT,{})
	_check(numbers.size()==3 and numbers.back().label=="1" and numbers.back().lethal,"a lethal burn that rounds to one shows at once")
	# Solo, host and client all draw through effect().
	for row in [[0.01,""],[0.49,""],[0.5,"1"],[0.51,"1"],[1.49,"1"],[1.5,"2"]]:
		for lethal in [false,true]:
			numbers.clear()
			combat.effect([["damage",Vector3.ZERO,row[0],lethal]])
			_check(numbers.is_empty() if row[1]=="" else numbers.size()==1 and numbers[0].label==row[1],"%s damage shows '%s'"%[row[0],row[1]])
	_reset()
	numbers = combat.parade.numbers
	brute = combat._spawn(R.BRUTE,Vector3.RIGHT*9)
	var full:float = brute.hp
	combat._damage(brute,0.3,brute.pos)
	last_fx = []
	combat.tick(DT,{})
	_check(numbers.is_empty() and not last_fx.any(func(event): return event[0]=="damage") and is_equal_approx(brute.hp,full-0.3),"a 0.3 hit still hurts but sends no number")
	combat._damage(brute,0.3,brute.pos)
	combat.tick(DT,{})
	_check(numbers.size()==1 and numbers[0].label=="1" and is_equal_approx(brute.hp,full-0.6),"two 0.3 hits add up to 1")
	combat._damage(brute,0.3,brute.pos)
	combat.tick(DT,{})
	_check(numbers.size()==1,"a shown total starts over")
	# A leftover fraction joins the next quarter second of burn.
	for i in 20: combat.tick(DT,{})
	brute.burn = 1.0
	brute.heat = 5.0
	for i in 14: combat.tick(DT,{})
	_check(numbers.size()==1,"a leftover fraction does not cut the burn total short")
	combat.tick(DT,{})
	_check(numbers.size()==2 and numbers.back().label=="2","0.3 left over plus 1.25 of burn shows 2")
	# Burn too weak for one window still shows once it adds up.
	_reset()
	numbers = combat.parade.numbers
	brute = combat._spawn(R.BRUTE,Vector3.RIGHT*9)
	full = brute.hp
	brute.burn = 1.0
	brute.heat = 1.2
	for i in 15: combat.tick(DT,{})
	_check(numbers.is_empty(),"0.3 of burn shows nothing")
	for i in 15: combat.tick(DT,{})
	_check(numbers.size()==1 and numbers[0].label=="1" and is_equal_approx(brute.hp,full-0.6),"weak burn adds up across windows")

func _test_chain():
	const DT = 1.0/60
	_reset()
	var p = players[1]
	p.build.held = [Vector2i(R.SHOCK,1)]
	combat._spawn(R.BRUTE,Vector3.FORWARD*33)
	combat._cast_step(1,p,DT,{})
	_check(combat.events.is_empty() and combat.automatic[1][0]==0,"no target wastes no cooldown")
	combat.enemies.clear()
	# Reverse insertion order. Face away from the nearest target.
	var bodies := []
	for i in range(6,-1,-1):
		bodies.push_front(combat._spawn(R.BRUTE,Vector3(1.05+i*3,0,-10)))
	p.aim = Vector3.BACK
	var near = combat._spawn(R.BRUTE,Vector3.BACK*20)
	combat._cast_step(1,p,DT,{})
	var bolts = combat.events.filter(func(event): return event[0]=="arc")
	_check(bolts.size()==6 and combat.shots.is_empty(),"dry automatic lightning has six links and no projectile")
	var shares := [1.0,0.8,0.64,0.512,0.4096,0.35]
	var start := Vector3.UP*1.17
	for i in bolts.size():
		var body = bodies[i]
		var end = combat._center(body)
		_check(bolts[i][1].is_equal_approx(start) and bolts[i][4]==end,"continuous arc endpoints")
		_check(is_equal_approx(body.full-body.hp,18.0*shares[i]),"falloff and floor on link "+str(i))
		start = end
	_check(bodies.back().hp==bodies.back().full and near.hp==near.full,"nearest priority and chain cap")
	combat.events.clear()
	combat._cast_step(1,p,DT,{})
	_check(combat.events.is_empty(),"cooldown still applies")
	_reset()
	p = players[1]
	p.build.held = [Vector2i(R.SHOCK,1)]
	var first = combat._spawn(R.GRUNT,Vector3.LEFT*2)
	first.hp = 1
	var dead = combat._spawn(R.GRUNT,Vector3.LEFT*3)
	dead.hp = 0
	var next = combat._spawn(R.BRUTE,Vector3.LEFT*8)
	next.wet = 1
	next.ice = 1
	next.hp = 300
	var far = combat._spawn(R.BRUTE,Vector3.LEFT*17)
	combat._cast_step(1,p,0.1,{})
	_check(first.hp<=0 and dead.hp==0 and far.hp==far.full,"lethal strike continues, skips dead, stops at gap")
	_check(is_equal_approx(next.hp,300-18*0.8) and next.wet>0 and next.ice>0 and next.jolt>0,"later links soak up current and stay frozen")
	_check(combat.shots.is_empty() and combat.automatic[1][0]>0,"automatic shock is instant")
	_reset()
	p = players[1]
	p.build.held = [Vector2i(R.SHOCK,1)]
	combat.twin = true
	var left = combat._spawn(R.BRUTE,Vector3.LEFT*5)
	var right = combat._spawn(R.BRUTE,Vector3.RIGHT*6)
	combat._cast_step(1,p,DT,{})
	_check(is_equal_approx(left.full-left.hp,18.0) and is_equal_approx(right.full-right.hp,18*0.65),"twin targets distinct packs automatically")
	var replica = Director.new()
	root.add_child(replica)
	replica.setup(self)
	host = false
	replica.effect(bytes_to_var(var_to_bytes(combat.events)))
	replica._process(DT)
	var rendered = replica.parade.spell_fx
	_check(rendered.bursts.size()==2 and rendered.accents.peak>0 and rendered.bolts.peak==2 and rendered.coronas.peak==2,"replica draws both bolts and jolts without target snapshots")
	replica.free()
	host = true

func _test_discharge():
	_reset()
	var v = combat.parade.spell_fx
	var mesh = v.bolts.multimesh.mesh
	var branch = false
	for point in mesh.centres:
		if absf(point.y)>0.01 and absf(point.z)>0.01: branch = true
	_check(branch and Vector3.ZERO in mesh.centres and Vector3.RIGHT in mesh.centres,"3D channel has depth and exact ends")
	for delta in [Vector3.UP*8,Vector3.FORWARD*27,Vector3(0.1,-0.1,0.1)]:
		var frame:Basis = v.Discharge.basis_for(delta,0.82)
		_check(frame.is_finite() and frame.determinant()>0 and frame*Vector3.RIGHT==delta,"vertical, long and short bolt transforms")
	var rng_before = combat.rng.state
	for i in v.MAX_BURSTS:
		var end:Vector3 = Vector3.UP*(i%7)
		v.burst("arc",Vector3.ZERO,R.SHOCK,1,end)
	combat.parade.draw_frame(0.016)
	_check(v.bolts.peak==v.MAX_BURSTS-ceili(v.MAX_BURSTS/7.0) and v.coronas.peak==v.MAX_BURSTS,"coincident hits skip the tube and still spark")
	_check(v.accents.dropped==0 and v.bolts.dropped==0,"bounded contact effects and batched accents")
	combat.parade.draw_frame(0.32)
	combat.parade.draw_frame(0.016)
	_check(v.bursts.is_empty() and v.free_bursts.size()==v.MAX_BURSTS,"lightning recycles on expiry")
	_check(combat.rng.state==rng_before,"lightning uses no gameplay RNG")
	# The near end is on screen, the impact and death sparks are behind us.
	v.view_extent = Vector2.ONE
	v.burst("arc",Vector3.FORWARD*4,R.SHOCK,1,Vector3.BACK*12)
	v._arc(v.bursts[0])
	_check(v.bolts.count==1 and v.accents.count==2,"keep the crossing bolt and glows, skip offscreen sparks")
	var parade = combat.parade
	parade.burst(["pop",Vector3.BACK*12,R.HEART,1.0])
	parade._particles(0.1)
	_check(parade.counts[parade.LIGHT]==0 and parade.sparks[0][1]>0,"offscreen death particles age without drawing")
	v.view = Basis(Vector3.UP,PI)
	parade._particles(0.1)
	_check(parade.counts[parade.LIGHT]==9,"turning back reveals a live burst")

func _test_spell_fx():
	const DT = 1.0/60
	var fx_view = combat.parade.spell_fx
	combat.effect([["blast",Vector3.ZERO,0,4.0],["blast",Vector3.ZERO,R.PAN,4.0,Vector3.ZERO]])
	_check(fx_view.bursts.is_empty() and combat.parade.sparks.size()==2,"chest and brute keep original renderer")
	combat._impact(R.GREASE,Vector3.ZERO,1,1)
	var slick = combat.snapshot()
	var id = combat.fields.keys()[0]
	combat.parade.draw_frame(DT)
	var surface = fx_view.grounds.active[id]
	combat._impact(R.FIRE,Vector3.ZERO,1,2)
	var burning = combat.snapshot()
	combat.parade.draw_frame(DT)
	_check(surface==fx_view.grounds.active[id] and fx_view.bursts.size()==1 and fx_view.bursts[0].kind=="ignite","one flare on the same footprint")
	var replica = Director.new()
	root.add_child(replica)
	replica.setup(self)
	host = false
	var remote = replica.parade.spell_fx
	replica.apply_snapshot(slick)
	replica._process(DT)
	for i in 2:
		replica.apply_snapshot(burning)
		replica._process(DT)
	_check(remote.bursts.size()==1 and remote.bursts[0].kind=="ignite","snapshot ignition without events, no replay")
	replica.fields.clear()
	replica._process(remote.bursts[0].life)
	_check(remote.bursts.is_empty(),"ignition expires after the smoke clears")
	_check(remote.grounds.active.is_empty() and remote.grounds.multimesh.visible_instance_count==0,"release expired fields")
	replica.apply_snapshot(burning)
	replica._process(DT)
	_check(remote.bursts.is_empty() and remote.grounds.active[id].type==R.INFERNO,"late join directly into fire")
	replica.free()
	host = true
	_reset()
	var patches = combat.parade.spell_fx.grounds
	var first = combat.ground.pour(R.WATER,Vector3.ZERO,1,1,10)
	var second = combat.ground.pour(R.WATER,Vector3.RIGHT*6,1,1,10)
	for i in 2: combat.parade.draw_frame(0.25)
	var pair = patches.active[second.id]
	_check(pair.slot==2 and not pair.live and patches.multimesh.visible_instance_count==4,"settled puddles retain both instances")
	combat.ground.electrify(second.pos,0.1,1,1)
	combat.parade.draw_frame(DT)
	_check(pair.live,"a charge updates a settled puddle")
	combat.ground.remove(first)
	combat.parade.draw_frame(DT)
	_check(pair.slot==0 and patches.multimesh.visible_instance_count==2,"puddle instances move up when an earlier pool dries")
	_reset()
	fx_view = combat.parade.spell_fx
	_check(fx_view.bursts.is_empty() and fx_view.grounds.active.is_empty(),"session cleanup")
	var a = combat._spawn(R.BRUTE,Vector3.ZERO)
	a.hp = 300
	combat._spawn(R.BRUTE,Vector3.RIGHT*6)
	for spell in [R.WATER,R.SNOW]: combat._impact(spell,a.pos,1,1)
	combat.crack(a,1,1,Book.STONE_SHOT,players[1])
	combat._chain(players[1],Vector3.UP,a,1,{})
	combat.effect(combat.events)
	var kinds = fx_view.bursts.map(func(b): return b.kind)
	_check(kinds.count("blast")==2 and kinds.count("shard")==1 and kinds.count("arc")==2,"wet frozen shock composes independent cues")
	var before = var_to_bytes(combat.snapshot())
	var rng_state = combat.rng.state
	combat.parade.draw_frame(DT)
	_check(fx_view.bolts.peak==1 and fx_view.accents.peak>0,"first bolt and contact before the second link")
	for i in 3: combat.parade.draw_frame(DT)
	_check(fx_view.bolts.peak==2 and fx_view.coronas.peak==2 and fx_view.strips.peak==0,"delayed links use their own mesh batch")
	_check(before==var_to_bytes(combat.snapshot()) and rng_state==combat.rng.state,"drawing preserves simulation")
	for i in fx_view.MAX_BURSTS+1: fx_view.burst("blast",Vector3.ZERO,R.FIRE,2)
	_check(fx_view.bursts.size()==fx_view.MAX_BURSTS and fx_view.dropped_bursts>0,"bounded bursts")
	for i in Director.MAX_SHOTS: combat._shoot([R.FIRE,R.GREASE,R.WATER,R.SNOW,R.GAS][i%5],Vector3.UP,Vector3.RIGHT*36,1,1)
	combat.parade.draw_frame(DT)
	for shot in combat.shots.values(): shot.pos.x += 0.6
	combat.parade.draw_frame(DT)
	var solid := 0
	for style in [R.FIRE,R.GREASE,R.WATER,R.SNOW,R.GAS]:
		solid += fx_view.props.drawn(fx_view.plates.SHOTS[style][0])
	_check(solid==Director.MAX_SHOTS and fx_view.props.dropped==0 and fx_view.strips.peak>=Director.MAX_SHOTS,"shot heads and trails survive saturation")
	combat.shots.clear()
	combat.parade.draw_frame(DT)
	_check(fx_view.trails.size()==Director.MAX_SHOTS,"trails drain after shots leave")
	combat.parade.draw_frame(1.6)
	_check(fx_view.trails.is_empty() and fx_view.bursts.is_empty(),"expired transients cleaned up")

# Fire on the ground is one bed of flames, however many puddles feed it.
func _test_hearts():
	var fly:float = Director.HEART_FLY
	for seeks in [8.0,0.0]:
		Director.HEART_FLY = seeks
		_reset()
		combat.next_spawn = INF
		players[2].hp = 0.0
		players[1].hp = 40.0
		combat._drop(Vector3(60,0,0),R.HEART,1)
		_step(12)
		if seeks:
			_check(players[1].hp==60.0 and combat.drops.is_empty(),"a heart flies to a hurt wizard")
			continue
		_check(players[1].hp==40.0 and combat.drops.size()==1,"a heart stays where it fell")
		players[1].position = Vector3(54,0,0)
		_step(1)
		_check(players[1].hp==60.0 and combat.drops.is_empty(),"walking close picks a heart up")
		players[1].position = Vector3.ZERO
		combat._drop(Vector3(60,0,0),R.HEART,1)
		_step(Director.HEART_LIFE+0.5)
		_check(combat.drops.is_empty(),"a heart nobody fetches fades")
	Director.HEART_FLY = fly
	var more:float = Director.HEART_STAGE
	Director.HEART_STAGE = 1.0
	_reset()
	_check([1,2,3].map(func(n):
		combat.stage = n
		return combat.heart_every())==[19,38,57],"hearts take more kills in later stages")
	Director.HEART_STAGE = more

func _test_long_leap():
	var usual:float = Director.COOK_LEAP
	for far in [45.0,400.0]:
		Director.COOK_LEAP = far
		_reset()
		combat.next_spawn = INF
		players[2].hp = 0.0
		var cook = _boss(R.COOK,28.0)
		players[1].position = cook.pos+Vector3(0,0,80)
		cook.wait = 0.0
		_step(0.05)
		_check((cook.action==R.LEAP)==(far>80),"The Cook leaps after a wizard who runs" if far>80 else "leap range is respected")
		if far>80:
			var gap:float = cook.pos.distance_to(players[1].position)
			_step(R.WIND[R.LEAP]+R.LEAP_TIME+0.1)
			_check(gap-cook.pos.distance_to(players[1].position)>30,"a long leap closes the gap")
	Director.COOK_LEAP = usual

# Enemies aim by how a wizard has been moving, then commit to it.
func _test_aim():
	var lead:float = Director.AIM_LEAD
	for case in ["none","steady","turn"]:
		Director.AIM_LEAD = 0.0 if case=="none" else 1.0
		var landed := 0
		for trial in 12:
			_reset()
			combat.rng.seed = 900+trial
			combat.next_spawn = INF
			players[2].hp = 0.0
			players[1].position = Vector3(-24,0,-14)
			players[1].velocity = Vector3(12,0,0)
			var spitter
			for i in 180:
				if i==90:
					spitter = combat._spawn(R.SPITTER,Vector3.ZERO)
					spitter.wait = 0.0
				if case=="turn" and i==95: players[1].velocity *= -1
				players[1].position += players[1].velocity/60
				_step(1.0/60)
				if spitter: spitter.wait = 9.0 if spitter.action==R.WALK and i>90 else spitter.wait
			landed += int(damage.has(1))
		if case=="steady": _check(landed>0 and landed<12,"some spit meets a wizard who runs straight on")
		else: _check(landed==0,"spit misses: "+case)
	Director.AIM_LEAD = lead

# A crowd must not mirror a wizard's every step.
func _test_momentum():
	var turn:float = Director.TURN
	Director.TURN = 3.0
	_reset()
	combat.next_spawn = INF
	players[2].hp = 0.0
	players[1].position = Vector3(0,0,-20)
	var mobs := range(6).map(func(i): return combat._spawn(R.GRUNT,Vector3(i*3-8,0,0)))
	_step(0.5)
	var before:Array = mobs.map(func(e): return e.way)
	players[1].velocity = Vector3(26,0,0)
	_step(0.05)
	_check(range(6).all(func(i): return before[i].angle_to(mobs[i].way)<0.3),"a burst of speed does not turn the crowd at once")
	var ways := mobs.map(func(e): return snappedf(e.way.signed_angle_to(combat._flat(players[1].position-e.pos),Vector3.UP),0.02))
	_check(ways.any(func(w): return w!=ways[0]),"each enemy takes its own line")
	players[1].velocity = Vector3.ZERO
	players[1].position = mobs[0].pos+Vector3(0,0,8)
	_step(4)
	_check(damage.has(1),"momentum still lets them arrive")
	Director.TURN = turn

func _test_ambush():
	var share:float = Director.SPAWN_AHEAD
	Director.SPAWN_AHEAD = 1.0
	_reset()
	players[2].hp = 0.0
	combat.habits[1] = Vector3(12,0,0)
	var points := range(40).map(func(i): return combat._ambush_point(i,14.0))
	_check(points.all(func(at): return at.x>10 and at.length()>=14),"packs arrive in front of a running wizard")
	combat.habits[1] = Vector3.ZERO
	points = range(40).map(func(i): return combat._ambush_point(i,14.0))
	_check(points.any(func(at): return at.x>5) and points.any(func(at): return at.x<-5),"a wizard standing still is surrounded")
	Director.SPAWN_AHEAD = share

func _test_hearth():
	const DT = 1.0/60
	_reset()
	var hearth = combat.parade.spell_fx.hearth
	combat.ground._drop(R.INFERNO,Vector3.ZERO,1.95,1,30)
	combat.parade.draw_frame(1.0)
	var alone:int = hearth.tongues.size()
	combat.ground._drop(R.INFERNO,Vector3.RIGHT*2,1.95,1,30)
	combat.parade.draw_frame(1.0)
	var pool = hearth.tongues.values()
	_check(alone>=8 and pool.size()>alone and pool.size()<alone*2,"linked puddles share their flames")
	var gap := 0.0
	for x in range(-3,14):
		var spot := Vector3(x*0.2,0,0)
		gap = maxf(gap,pool.map(func(t): return t.pos.distance_to(spot)).min())
	_check(gap<hearth.SPACING,"no bare ground where puddles meet")
	combat.ground.pour(R.WATER,Vector3.RIGHT*30,2.0,1,30)
	combat.parade.draw_frame(DT)
	_check(hearth.tongues.size()==pool.size(),"only fire feeds the flames")
	combat.fields.clear()
	combat.ground.dirty = true
	combat.parade.draw_frame(DT)
	_check(hearth.tongues.size()==pool.size() and hearth.tongues.values().all(func(t): return t.dies<hearth.NEVER),"flames die down instead of vanishing")
	combat.parade.draw_frame(1.0)
	_check(hearth.tongues.is_empty() and hearth.smoking.is_empty() and hearth.multimesh.visible_instance_count==0,"spent fire leaves no flames")
	# Chili Blast lights the floor through the same bed, for a moment.
	combat._impact(R.FIRE,Vector3.UP,1,1)
	combat.effect(combat.events)
	combat.events.clear()
	for i in 2: combat.parade.draw_frame(DT)
	_check(hearth.tongues.size()>8,"a blast lights the floor")
	for i in 80: combat.parade.draw_frame(DT)
	_check(hearth.tongues.is_empty() and hearth.beds.is_empty() and hearth.flares.is_empty(),"a blast burns out on bare ground")
	# Fires that catch and die in turn hand their places on.
	for i in 300:
		var f = combat.ground._drop(R.INFERNO,Vector3((i%7)*3,0,0),1.95,1,30)
		combat.parade.draw_frame(DT)
		if i%7>2: combat.ground.remove(f)
	var held:Array = hearth.tongues.values().map(func(t): return t.slot)
	held.sort()
	_check(range(1,held.size()).all(func(i): return held[i]!=held[i-1]) and hearth.multimesh.visible_instance_count<200,"flames reuse their places")
	combat.fields.clear()
	combat.ground.dirty = true
	for i in 2: combat.parade.draw_frame(1.0)
	# The whole field budget on fire at once.
	for i in Director.MAX_FIELDS: combat.ground._drop(R.INFERNO,Vector3((i%12)*2.5-14,0,(i/12)*2.5-10),1.95,1,30)
	var before = var_to_bytes(combat.snapshot())
	combat.parade.draw_frame(1.0)
	var brush = combat.parade.spell_fx.brush
	_check(hearth.tongues.size()<hearth.CAPACITY and brush.batch.dropped==0 and brush.batch.multimesh.visible_instance_count<400,"a park on fire leaves stamps for spells")
	_check(before==var_to_bytes(combat.snapshot()),"flames never touch the simulation")
	_reset()

func _test_impact_layers():
	_reset()
	# Sprites pick a mip by world size. Without mips they lose their shared texel size.
	_check(combat.parade.spell_fx.Kit.ATLAS.get_image().has_mipmaps(),"spell atlas keeps its mip levels")
	var fx_view = combat.parade.spell_fx
	var brush = fx_view.brush
	for style in [R.FIRE,R.GREASE,R.WATER,R.SNOW,R.GAS]:
		fx_view.burst("blast",Vector3.UP*0.65,style,R.RADIUS[style])
		combat.parade.draw_frame(0.26)
		combat.parade.draw_frame(0.42)
		_check(brush.fragments.multimesh.visible_instance_count==1,"one debris mesh for impact "+str(style))
		_check(brush.batch.multimesh.visible_instance_count>=3,"layered peak "+str(style))
		combat.parade.draw_frame(0.08)
		_check(brush.batch.multimesh.visible_instance_count>0,"residue survives the flash "+str(style))
		combat.parade.draw_frame(1.0)
		combat.parade.draw_frame(0.016)
		_check(brush.batch.multimesh.visible_instance_count==0 and brush.fragments.multimesh.visible_instance_count==0,"clean expiry "+str(style))
	for i in fx_view.MAX_BURSTS: fx_view.burst("blast",Vector3.ZERO,R.FIRE,2.5)
	combat.parade.draw_frame(0.65)
	fx_view.burst("arc",Vector3.ZERO,R.SHOCK,1,Vector3.RIGHT)
	_check(fx_view.bursts.size()==fx_view.MAX_BURSTS and fx_view.bursts.back().kind=="arc","fresh hit replaces old residue")
	_reset()

# Records what a swing draws, because a headless renderer keeps no transforms.
class Swing:
	var blades := []
	var wakes := []
	func put(at, a, b):
		if a is Basis: wakes.append([at,a,b])
		elif String(at).begins_with("cleaver"): blades.append([a,b])

# The blade cuts edge first across the damage cone and its wake stays behind it.
func _test_cleave_swing():
	const Plates = preload("fx/plates.gd")
	_check(absf(cos(Plates.SWING_ARC)-0.45)<0.01,"the swing covers the cone that takes damage")
	for angle in [-1.0,-0.3,0.4,1.0]:
		_check(is_equal_approx(Plates.swing_angle(Plates.swing_time(angle)),angle),"pieces drop as the blade passes")
	var plates := Plates.new()
	plates.brush = preload("fx/brush.gd").new()
	plates.brush.batch = Swing.new()
	plates.brush.eye = Vector3.UP*50
	for spell in Plates.SWORDS:
		for forward in [Vector3.FORWARD,Vector3.RIGHT]:
			var seen := Swing.new()
			plates.props = seen
			plates.slashes = seen
			var cast := {"kind":"sweep","spell":spell,"hue":0,"pos":Vector3.UP,"target":Vector3.UP+forward*5.5,"radius":5.5,"age":0.0,"life":0.55}
			for frame in 13:
				cast.age = frame/60.0
				plates.line(cast,cast.age/cast.life)
			_check(seen.blades.size()==13 and seen.wakes.size()==12,"blade and wake for spell %d" % spell)
			var clean := true
			for i in range(1,12):
				var step:Vector3 = seen.blades[i+1][0]-seen.blades[i][0]
				# The cutting edge is the underside of the prop.
				if i<11: clean = clean and step.normalized().dot(-seen.blades[i][1].y.normalized())>0.9
				var wake = seen.wakes[i-1]
				var lead:Vector3 = wake[1]*Vector3(-sin(wake[2].b),1,-cos(wake[2].b))
				clean = clean and wake[2].g<wake[2].b and lead.normalized().dot(seen.blades[i][1].x.normalized())>0.999
			_check(clean,"spell %d leads with its edge and trails its wake" % spell)
	# Every direction that takes damage gets a swing.
	for row in [[Book.CLEAVE,1,["sweep"]],[Book.CLEAVE,2,["sweep","sweep"]],[Book.CLEAVE,5,["spin"]],[Book.FROST_SWEEP,5,["sweep","sweep"]]]:
		_reset()
		combat.arsenal.tier = row[1]
		combat.arsenal._line(combat,1,row[0],Vector3.UP,Vector3.FORWARD,1.0)
		var swings = combat.events.filter(func(event): return event[0] in ["sweep","spin"])
		_check(swings.map(func(event): return event[0])==row[2],"swings for spell %d tier %d" % [row[0],row[1]])
		if swings.size()==2: _check((swings[0][4]-swings[0][1]).is_equal_approx(swings[1][1]-swings[1][4]),"the second swing covers the back")
		combat.effect(combat.events)
		combat.events.clear()
		combat.parade.draw_frame(0.06)
		combat.parade.draw_frame(0.06)
		_check(combat.parade.spell_fx.slashes.multimesh.visible_instance_count==swings.size(),"a wake for each swing")
		combat.parade.draw_frame(1.0)
		combat.parade.draw_frame(0.016)
		_check(combat.parade.spell_fx.slashes.multimesh.visible_instance_count==0,"swings end")
	_reset()

# Two spells must never share a missile, and every prop they name must exist.
func _test_spell_looks():
	const Plates = preload("fx/plates.gd")
	_reset()
	var fx_view = combat.parade.spell_fx
	var props = fx_view.props
	var missing := []
	var seen := {}
	for spell in Plates.SHOTS:
		var kind:String = Plates.SHOTS[spell][0]
		if not props.batches.has(kind): missing.append(kind)
		_check(not seen.has(kind),"own missile for spell %d (%s)" % [spell,kind])
		seen[kind] = spell
	for table in [Plates.HITS,Plates.DEBRIS,Plates.STANDS]:
		for row in table.values():
			if row[0]!="" and not props.batches.has(row[0]): missing.append(row[0])
	for kind in Plates.SWORDS.values():
		if not props.batches.has(kind): missing.append(kind)
	_check(missing.is_empty(),"spell props exist "+str(missing))
	var mustard:Dictionary = fx_view.Kit.STYLES[R.SHOCK]
	_check((mustard.base+mustard.highlight).all(func(hex): return Color(hex).r>=Color(hex).g and Color(hex).g>Color(hex).b),"shock is mustard, never purple")
	for spell in Plates.SHOTS:
		_reset()
		fx_view = combat.parade.spell_fx
		combat._shoot(R.FIRE,Vector3.UP,Vector3.RIGHT*36,1,1)["spell"] = spell
		combat.parade.draw_frame(1.0/60)
		_check(fx_view.props.drawn(Plates.SHOTS[spell][0])>0,"missile drawn for spell %d" % spell)
		combat.shots.clear()
		combat.parade.draw_frame(2.0)
		combat.parade.draw_frame(1.0/60)
		_check(fx_view.props.total()==0,"props clear after spell %d" % spell)
	_reset()

func _test_status_looks():
	_reset()
	var view = combat.parade.spell_fx
	var crowd = combat.parade.crowd
	var film = view.mask
	var a = combat._spawn(R.BRUTE,Vector3.ZERO)
	var layers := {"burn":1,"wet":2,"oil":4,"toxic":8,"shock":16,"goo":32,"stuck":32}
	_check(film.call(a)==0,"clean body has no film")
	for key in layers:
		a[key] = 1.0
		_check(film.call(a)==layers[key],"own film for "+key)
		a[key] = 0.0
	# Gum shares a byte with the wind-up and the leap. All three must survive the trip.
	var gummed = combat._spawn(R.CHARGER,Vector3.RIGHT*4)
	gummed.goo = 1.0
	gummed.wind = 1.05
	var leaper = combat._spawn(R.BRUTE,Vector3.RIGHT*8)
	leaper.action = R.LEAP
	leaper.goo = 1.0
	leaper.wind = 0.5
	var replica = Director.new()
	root.add_child(replica)
	replica.setup(self)
	host = false
	replica.apply_snapshot(combat.snapshot())
	var seen = replica.enemies
	_check(seen[a.id].goo==0 and seen[gummed.id].goo>0 and absf(seen[gummed.id].wind-1.05)<0.009,"gum replicates beside the longest wind-up")
	_check(seen[leaper.id].hop==0 and absf(seen[leaper.id].wind-0.5)<0.009,"gummed leaper still shows its wind-up")
	gummed.goo = 0.0
	leaper.air = 0.4
	leaper.hop = 0.5
	replica.apply_snapshot(combat.snapshot())
	_check(seen[gummed.id].goo==0 and absf(seen[leaper.id].hop-0.5)<0.009 and seen[leaper.id].goo==0,"gum clears and a leap is not mistaken for it")
	replica.free()
	host = true
	_reset()
	view = combat.parade.spell_fx
	crowd = combat.parade.crowd
	a = combat._spawn(R.BRUTE,Vector3.ZERO)
	combat.parade.draw_frame(0.016)
	_check(crowd.ice_count==0,"no block on a thawed body")
	a.ice = 2.0
	a.cube = 2.0
	combat.parade.draw_frame(0.016)
	_check(crowd.ice_count==1 and crowd.ice.visible_instance_count==1,"one block per frozen body")
	a.cube = 0.0
	combat.effect([["shard",Vector3.UP,R.SNOW,1.8]])
	_check(crowd.chunks.is_empty(),"cracking chilled ice leaves no block debris")
	combat.effect([["shard",Vector3.UP,R.SNOW,3.0]])
	combat.parade.draw_frame(0.016)
	_check(crowd.ice_count==8,"a broken block tumbles in pieces")
	for i in 40: crowd.shatter(Vector3.UP)
	_check(crowd.chunks.size()==crowd.MAX_CHUNKS,"bounded debris")
	for i in 70: combat.parade.draw_frame(0.016)
	_check(crowd.chunks.is_empty() and crowd.ice.visible_instance_count==0,"debris melts away")
	# Wizards wear the same film over every mesh, and lose it once clean.
	var wizard := Node3D.new()
	var robe := MeshInstance3D.new()
	wizard.add_child(robe)
	var ink := MeshInstance3D.new()
	ink.name = "Robe_Ink"
	wizard.add_child(ink)
	root.add_child(wizard)
	view.dress(wizard,{"pos":Vector3.ZERO,"id":1,"burn":1,"wet":0,"oil":4,"shock":0,"ice":16,"toxic":0})
	_check(robe.material_overlay!=null and robe.material_overlay.get_shader_parameter("mask")==69.0 and ink.material_overlay==null,"wizard film leaves the outline alone")
	robe.free()
	robe = MeshInstance3D.new()
	wizard.add_child(robe)
	view.dress(wizard,{"pos":Vector3.ZERO,"id":1,"burn":1,"wet":0,"oil":0,"shock":0,"ice":0,"toxic":0})
	_check(robe.material_overlay!=null,"a changed costume is painted again")
	view.dress(wizard,{})
	_check(robe.material_overlay==null and not wizard.has_meta("coat"),"clean wizard drops the film")
	wizard.free()
	_reset()

func _test_gore():
	_reset()
	var gore = combat.parade.spell_fx.gore
	var wet = func(of): return of.spots.filter(func(s): return of.wet(s))
	combat.parade.draw_frame(0.016)
	_check(wet.call(gore).is_empty(),"a fresh arena is clean")
	var pack := []
	for i in 30: pack.append(combat._spawn(R.GRUNT,Vector3(i%6*1.3,0,i/6*1.3)))
	var replica = Director.new()
	root.add_child(replica)
	replica.setup(self)
	var share = func():
		host = false
		replica.apply_snapshot(bytes_to_var(var_to_bytes(combat.snapshot())))
		host = true
	share.call()
	# One leaves the map without dying.
	combat.enemies.erase(pack.pop_back().id)
	share.call()
	var copy = replica.parade.spell_fx.gore
	_check(wet.call(copy).is_empty(),"a body that wanders off leaves no blood")
	for e in pack: combat._die(e)
	share.call()
	for of in [gore,copy]:
		var pools:Array = wet.call(of).filter(func(s): return of.spots.find(s)<of.POOLS)
		var area := 0.0
		for s in pools: area += PI*s.radius*s.radius
		_check(pools.size()<20 and area>120,"kills merge into wide pools "+str([pools.size(),area]))
	var before = combat.fields.size()
	for i in 1600: gore.spill(Vector3(i%40*6-120,0,i/40*6-120),1.0,combat._height,combat.ground.standing)
	_check(combat.fields.size()==before and gore.multimesh.instance_count==(gore.POOLS+gore.DROPS+gore.STREAKS)*2,"the coat is bounded and leaves the ground budget alone")
	combat.parade.draw_frame(gore.LIFE+1.0)
	_check(wet.call(gore).is_empty(),"blood dries up in the end")
	# Never hang over a ledge.
	var ledge := func(p:Vector3): return 4.0 if p.x<0 else 0.0
	gore.spill(Vector3(-1.2,0,0),2.0,ledge,combat.ground.standing)
	var edge = wet.call(gore)[0]
	_check(edge.pos.y==4 and edge.radius<=1.2,"pools stop at an edge")
	replica.free()
	_reset()

# Blood Sausage drinks the pools players see, and water swallows blood.
func _test_blood():
	_reset()
	var gore = combat.parade.spell_fx.gore
	var replica = Director.new()
	root.add_child(replica)
	replica.setup(self)
	var copy = replica.parade.spell_fx.gore
	var share = func():
		var sent = combat.events
		combat.events = []
		host = false
		replica.effect(bytes_to_var(var_to_bytes(sent)))
		replica.apply_snapshot(bytes_to_var(var_to_bytes(combat.snapshot())))
		host = true
	var kill = func(at:Vector3,source:=""):
		var e = combat._spawn(R.GRUNT,at)
		if source: e.source = source
		share.call()
		combat._die(e)
		share.call()
	var raise = func() -> bool: return combat.arsenal.cast(combat,1,players[1],Book.NECROMANCY,Vector3.UP,Vector3.FORWARD,null,1.0,Vector3.ZERO)
	kill.call(Vector3(4,0,0))
	_check(gore.pooled(Vector3(4,0,0))==1 and not raise.call(),"one body is not enough for a sausage")
	kill.call(Vector3(5,0,0))
	kill.call(Vector3(-9,0,0))
	combat.fields.clear() # Only the lasting coat is left.
	combat.ground.dirty = true
	_check(raise.call(),"a sausage rises from old blood")
	_check(gore.pooled(Vector3(4,0,0))==0 and copy.pooled(Vector3(4,0,0))==2,"the host drinks the pool dry")
	_check(gore.pooled(Vector3(-9,0,0))==1,"blood out of reach stays")
	share.call()
	_check(copy.pooled(Vector3(4,0,0))==0 and copy.pooled(Vector3(-9,0,0))==1,"peers see the same pool drained")
	_check(not replica.parade.spell_fx.pulls.is_empty(),"blood runs into the sausage")
	replica.parade.draw_frame(0.3)
	_check(not raise.call(),"the pool cannot be spent twice")
	# Both walking summons arrive whole on every screen, and their legs swing as they go.
	combat._make_field(Director.Arsenal.OBJECT+Book.GRISTLE_TANK,Vector3(0,0,8),1,0,4.0,9)
	share.call()
	for screen in [combat,replica]:
		var props = screen.parade.spell_fx.props
		screen.parade.draw_frame(1.0/60)
		var parts = ["beefcake","beef_fist","beef_coil","beef_leg","sausage","sausage_arm","sausage_leg"].map(func(kind): return props.drawn(kind))
		_check(parts==[1,1,1,2,1,2,2],"summons have all their limbs %s" % [parts])
	var tank = combat.fields.values().filter(func(f): return f.type==Director.Arsenal.OBJECT+Book.GRISTLE_TANK)[0]
	var before:float = tank.gait
	for i in 5:
		tank.pos.x += 0.1
		combat.parade.draw_frame(1.0/60)
	_check(is_equal_approx(tank.gait,fposmod(before+0.5*PI/1.5,TAU)) and tank.pace>0.4 and tank.way.x>0.5,"Beefcake walks where he is going")
	combat.fields.erase(tank.id)
	# What a sausage kills leaves nothing on any screen.
	kill.call(Vector3(0,0,20),Book.SPELLS[Book.NECROMANCY].id)
	_check(gore.pooled(Vector3(0,0,20))==0 and copy.pooled(Vector3(0,0,20))==0,"sausages eat what they kill")
	# Blood clouds water without marking it, taking its place or feeding anybody.
	combat.ground.pour(R.WATER,Vector3(0,0,-20),3,1,9)
	var pools:Array = _ground(R.WATER)
	share.call()
	var spilled:int = combat.deeds.get("blood",0)
	kill.call(Vector3(0,0,-20))
	kill.call(Vector3(0.5,0,-20))
	_check(_ground(R.WATER)==pools and _ground(R.BLOOD).is_empty(),"the water stays")
	_check(gore.pooled(Vector3(0,0,-20))==0 and combat.deeds.get("blood",0)==spilled,"blood lost in water feeds nothing")
	for of in [gore,copy]: _check(of.blots.size()==2,"each peer sees it cloud")
	_check(combat.ground.electrify(Vector3(0,0,-20),0.5,1,3)>0,"bloodied water still conducts")
	for i in 100: gore._blot(Vector3.ZERO,1)
	_check(gore.blots.size()==gore.BLOTS,"blots are bounded")
	combat.parade.draw_frame(gore.BLOT_LIFE+1)
	for i in gore.BLOTS: combat.parade.draw_frame(0.016)
	_check(gore.blots.is_empty(),"the water clears")
	replica.free()
	_reset()

# Sliding through blood drags a trail, and a new stage starts clean.
func _test_trails():
	_reset()
	var gore = combat.parade.spell_fx.gore
	var first:int = gore.POOLS+gore.DROPS
	var trail = func(): return gore.spots.slice(first).filter(func(s): return gore.wet(s))
	var glide = func(from:Vector3,to:Vector3,sliding:bool,speed:=20.0):
		var ticks := ceili(from.distance_to(to)/speed*60)
		for i in ticks+1:
			players[1].position = from.lerp(to,float(i)/ticks)
			players[1].sliding = sliding
			combat.parade.draw_frame(1.0/60)
	glide.call(Vector3(-5,0,0),Vector3(30,0,0),true)
	_check(trail.call().is_empty(),"a slide over clean ground leaves nothing")
	combat._die(combat._spawn(R.GRUNT,Vector3.ZERO))
	combat.fields.clear() # Only the lasting coat is left.
	combat.ground.dirty = true
	glide.call(Vector3(-5,0,0),Vector3(30,0,0),false)
	_check(trail.call().is_empty(),"walking through blood leaves no trail")
	var body:float = gore.pooled(Vector3.ZERO)
	for speed in [6.0,20.0,60.0]:
		glide.call(Vector3(-5,0,0),Vector3(30,0,0),true,speed)
		var row:Array = trail.call()
		row.sort_custom(func(a,b): return a.pos.x<b.pos.x)
		_check(row.size()>5 and row[0].pos.x-row[0].half>0 and row[0].pos.x-row[0].half<1.9,"the trail starts at the pool, at %d m/s"%speed)
		var linked := true
		for i in range(1,row.size()):
			var a = row[i-1]
			var b = row[i]
			linked = linked and absf(a.pos.x+a.half-b.pos.x+b.half)<0.06 and is_equal_approx(a.tip,b.radius) and b.tip<b.radius
		_check(linked,"the trail is unbroken and thins out, at %d m/s"%speed)
		var tail:float = row[-1].pos.x+row[-1].half
		_check(tail>gore.TRAIL-1 and tail<gore.TRAIL+4,"the blood runs out, at %d m/s"%speed)
		for i in range(first,gore.spots.size()):
			gore.spots[i] = gore.Spot.new()
			gore._write(i)
		players[1].sliding = false
		combat.parade.draw_frame(2.0)
	_check(gore.pooled(Vector3.ZERO)==body and gore.pooled(Vector3(8,0,0))==0,"a trail is paint and feeds nobody")
	# Water rinses it off.
	combat.ground.pour(R.WATER,Vector3(6,0,0),1.5,1,9)
	glide.call(Vector3(-5,0,0),Vector3(30,0,0),true)
	_check(not trail.call().is_empty() and trail.call().all(func(s): return s.pos.x<6),"water rinses a wizard")
	# A teleport draws no line across the park.
	combat.fields.clear()
	combat.ground.dirty = true
	glide.call(Vector3(-5,0,0),Vector3(3,0,0),true)
	players[1].position = Vector3(60,0,0)
	combat.parade.draw_frame(1.0/60)
	_check(trail.call().all(func(s): return s.half<2),"a teleport breaks the trail")
	# Enough sliding to wrap the ring.
	for i in 40: glide.call(Vector3(-3,0,0),Vector3(20,0,0),true,40.0)
	_check(trail.call().size()<=gore.STREAKS and gore.spots.size()==first+gore.STREAKS,"trails are bounded")
	gore._blot(Vector3.ZERO,1)
	combat.parade.spell_fx.drink(Vector3(40,0,0))
	combat.enter_stage(2,elapsed)
	_check(gore.spots.all(func(s): return not gore.wet(s)) and gore.blots.is_empty() and gore.pooled(Vector3.ZERO)==0,"no blood follows you to a new stage")
	glide.call(Vector3(-5,0,0),Vector3(5,0,0),true)
	_check(trail.call().is_empty(),"nor does it stay on the wizard")
	combat._die(combat._spawn(R.GRUNT,Vector3.ZERO))
	_check(gore.pooled(Vector3.ZERO)==1,"the new stage can be bloodied")
	_reset()

# Optional rendered smoke test, run with -- --lineup and a graphical display.
func _lineup():
	root.add_child(load("res://arena/park.gd").new())
	var cam = Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(0,3.1,8)
	cam.look_at(Vector3(0,1.95,0))
	for t in 6:
		var x = [-3.5,-1.35,0.85,3.5,-5.0,4.3][t]
		var e = combat._spawn(t,Vector3(x,0,-5 if t>=4 else 0))
		e.face = PI
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/ww_combat_lineup.png")
	quit()
