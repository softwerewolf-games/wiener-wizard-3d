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
var wins := 0
var combat
var failed := false

func _initialize():
	call_deferred("_run")

func fx(data):
	combat.effect(data)

func boost(id,v):
	players[id].velocity += v

func hurt(id,d,_knockback=Vector3.ZERO):
	damage[id] = damage.get(id,0)+d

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
	for id in [1,2]:
		players[id] = {"hp":100.0,"max_hp":100.0,"position":Vector3.ZERO,"velocity":Vector3.ZERO,
			"power":1.0,"haste":1.0,"auto_spell":0,"auto_extra":-1,"aim":Vector3.FORWARD,"selected":1}

func _run():
	_reset()
	if "--lineup" in OS.get_cmdline_user_args():
		_lineup()
		return
	var a = combat._spawn(R.BRUTE,Vector3.ZERO)
	var b = combat._spawn(R.BRUTE,Vector3.RIGHT*6)
	combat._impact(R.WATER,a.pos,1,1)
	var old = a.hp
	combat._impact(R.SHOCK,a.pos,1,2)
	_check(old-a.hp==54 and b.full-b.hp==18 and a.wet==0,"wet shock triple damage & dry chain")
	_reset()
	a = combat._spawn(R.BRUTE,Vector3.ZERO)
	combat._impact(R.GREASE,a.pos,1,2)
	combat._impact(R.FIRE,a.pos,1,1)
	_check(a.burn>0 and a.hp==a.full-55 and combat.fields.values()[0].type==R.INFERNO,"grease ignition")
	_check(players[1].velocity.y==18 and players[2].velocity.y==18,"team blast jump")
	_reset()
	a = combat._spawn(R.BRUTE,Vector3.ZERO)
	combat._impact(R.SNOW,a.pos,1,1)
	combat._enemy_step(a,0.1)
	_check(a.ice>0 and a.pos==Vector3.ZERO,"freeze")
	old = a.hp
	combat._impact(R.FIRE,a.pos,1,2)
	_check(a.ice==0 and old-a.hp==51,"shatter")
	_reset()
	combat._impact(R.GAS,Vector3.ZERO,1,2)
	a = combat._spawn(R.BRUTE,Vector3.ZERO)
	combat._field_step(combat.fields.values()[0],0.1)
	combat._enemy_step(a,0.1)
	_check(a.toxic>0 and a.hp<a.full,"lingering poison cloud")
	_reset()
	elapsed = 110
	combat._direct()
	var bill = combat.enemies[combat.boss_id]
	_check(bill.type==R.BILL,"Bill is first boss")
	bill.pos = Vector3.ZERO
	bill.face = 0
	bill.action = R.WAVE
	combat._attack(bill)
	players[1].position = Vector3.FORWARD*3
	players[2].position = Vector3.RIGHT*3
	combat._field_step(combat.fields.values()[0],2.0/13.0)
	_check(not damage.has(1) and damage.has(2),"Bill's wave gap")
	bill.action = R.RUSH
	combat._attack(bill)
	combat._enemy_step(bill,0.1)
	_check(bill.pos.z < -2 and damage.has(1),"Bill's lunge")
	combat._die(bill)
	elapsed = duration
	combat._direct()
	var cook = combat.enemies[combat.boss_id]
	_check(cook.type==R.COOK and cook.final,"final Cook")
	cook.action = R.FAN
	combat._attack(cook)
	_check(combat.shots.size()==7,"spatula volley")
	players[1].position = cook.pos+Vector3.UP*4
	players[2].position = cook.pos
	damage.clear()
	cook.action = R.SLAM
	combat._attack(cook)
	_check(not damage.has(1) and damage.has(2),"jump over ground slam")
	for action in range(1,7):
		var enemy = combat._spawn(action-1,Vector3(action,0,2))
		enemy.action = action
		enemy.wind = 0.25
		enemy.ice = 0.4
	for spell in 7:
		combat._shoot(spell,Vector3.UP,Vector3.RIGHT,1,1)
		if spell in [R.GREASE,R.GAS]: combat._field(spell,Vector3.ZERO,1)
	combat.effect(combat.events)
	combat.parade.draw_frame(0.016)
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
	elapsed += 151
	combat._direct()
	_check(combat.boss_id>=0,"endless round")
	endless = false
	_reset()
	players.erase(2)
	players[1].position = Vector3(-3,0,6)
	for i in 1080:
		elapsed += 1.0/60
		players[1].selected = int(elapsed*1.6)%6
		combat.tick(1.0/60,{1:{"cast":true}})
		if i%8==0: combat.parade.draw_frame(8.0/60)
	_check(xp>=8 and combat.kills>=8,"auto attack and XP pickup in opening 18s")
	print("COMBAT_TEST kills=",combat.kills," xp=",xp," damage=",damage," snapshot_bytes=",var_to_bytes(combat.snapshot()).size())
	_outer_combat()
	_swept_hit()
	_packed_snapshot()
	_crowd()
	combat.free()
	print("COMBAT_TEST ", "FAILED" if failed else "PASS")
	quit(1 if failed else 0)

func _crowd():
	_reset()
	players.erase(2)
	players[1].auto_spell = -1
	elapsed = 1000
	combat.next_boss = INF
	combat.surge_at = elapsed
	for i in 30:
		combat._direct()
		elapsed += 0.6
	_check(combat.enemies.size()==Director.MAX_MOBS-1,"late waves fill the park and reserve a boss slot")
	combat.next_boss = elapsed
	combat.surge_at = elapsed
	combat._direct()
	_check(combat.enemies.size()==Director.MAX_MOBS and combat.enemies.has(combat.boss_id),"boss fits at capacity")

	_reset()
	players.erase(2)
	players[1].auto_spell = -1
	elapsed = 1020
	combat.next_spawn = INF
	combat.surge_at = INF
	combat.next_boss = INF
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
	var walkers = parade.batches[parade.WALKERS+R.GRUNT]
	_check(walkers.visible_instance_count==Director.MAX_MOBS,"all grunts drawn in one batch")
	for e in combat.enemies.values():
		e.action = R.BITE
		e.wind = 0.25
		e.ice = 1
	parade.draw_frame(1.0/60)
	_check(parade.counts[parade.RING]>=2*Director.MAX_MOBS and parade.counts[parade.SPIKE]>=4*Director.MAX_MOBS,"full crowd warnings and freeze effects")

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
	combat._field(R.FIRE_WAVE,Vector3(-5,0,7),1,-0.84)
	combat._drop(Vector3(-9,1,4),R.HEART,1)
	var packet = var_to_bytes(combat.snapshot()).compress(FileAccess.COMPRESSION_DEFLATE)
	var replica = Director.new()
	root.add_child(replica)
	replica.setup(self)
	replica.terrain = combat.terrain
	host = false
	replica.apply_snapshot(bytes_to_var(packet.decompress_dynamic(65536,FileAccess.COMPRESSION_DEFLATE)))
	_check(replica.enemies.keys()==combat.enemies.keys(),"all crowded snapshot IDs in order")
	var remote = replica.enemies[first.id]
	_check(remote.type==first.type and remote.action==first.action and absf(remote.wind-first.wind)<0.009 and absf(angle_difference(first.face,remote.face))<0.013,"replicated attack warning")
	_check(remote.oil>0 and remote.flash>0 and remote.ice==0 and remote.goal.distance_to(first.pos)<0.05,"replicated status and terrain")
	_check(second.id==0 and replica.enemies[0].wind==0 and replica.enemies[0].goal.x==249,"wrapped IDs and completed wind-up")
	var shot = replica.shots.values()[0]
	_check(shot.goal.distance_to(Vector3(253,2.75,-1))<0.03 and shot.vel.dot(Vector3(-5,3,1).normalized())>0.999,"projectile position and direction")
	var field = replica.fields.values()[0]
	_check(field.radius==1 and absf(angle_difference(field.face,-0.84))<0.013 and field.goal.y==1.75,"wave size, gap and terrain")
	_check(replica.drops.values()[0].goal.distance_to(Vector3(-9,1.48,4))<0.03,"pickup height")
	replica.free()
	host = true

func _outer_combat():
	_reset()
	var rim := Director.Grounds.RIM
	players[1].position = Vector3.RIGHT*rim
	players[2].position = Vector3.LEFT*rim
	for i in 32:
		var pos = combat._spawn_point(i,30.0)
		_check(pos.length()<=Director.Grounds.SPAWN_LIMIT+0.001 and absf(pos.distance_to(players[1+i%2].position)-30)<0.01,"edge spawns stay local")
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
	for p in players.values(): p.auto_spell = -1
	var target = combat._spawn(R.BRUTE,Vector3(2.6,0,0))
	target.ice = 1
	combat._shoot(R.WATER,Vector3(-3,1.5,0),Vector3.RIGHT*36,1,1)
	combat.tick(0.25,{})
	_check(target.wet>0 and combat.shots.is_empty(),"swept hit across multiple grid cells")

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
