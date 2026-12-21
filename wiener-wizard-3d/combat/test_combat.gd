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
	_reset()
	elapsed = 1000
	for i in 87: combat._spawn(i%4,Vector3(i%11-5,0,floori(i/11.0)-4))
	var start = Time.get_ticks_usec()
	for i in 120:
		elapsed += 1.0/60
		combat.tick(1.0/60,{})
		combat.parade.draw_frame(1.0/60)
	print("COMBAT_STRESS mobs=",combat.enemy_count," avg_ms=",(Time.get_ticks_usec()-start)/120000.0," snapshot_bytes=",var_to_bytes(combat.snapshot()).size())
	combat.free()
	print("COMBAT_TEST ", "FAILED" if failed else "PASS")
	quit(1 if failed else 0)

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
