extends SceneTree

# Stage ground reactions and save frames for review. Needs a display:
# --script tests/reactions.gd -- <output directory> [scene]
const R = preload("res://combat/rules.gd")
const Book = preload("res://combat/spellbook.gd")
const DT := 1.0/60.0

class Session extends "res://main.gd":
	func _refresh_mouse(): pass
	func sound(_cue): pass

var game
var d
var folder := ""

func _initialize():
	_run.call_deferred()

func _run():
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name()=="headless":
		push_error("Pass a capture folder and run with a display")
		quit(1)
		return
	folder = args[0]
	DirAccess.make_dir_recursive_absolute(folder)
	game = Session.new()
	root.add_child(game)
	game.set_physics_process(false)
	game.start_run("solo")
	d = game.combat
	d.set_process(false)
	game.ui.hide()
	game.players[1].hide()
	var cam := Camera3D.new()
	game.add_child(cam)
	cam.position = Vector3(5,9,13)
	cam.look_at(Vector3(5,0,0))
	cam.fov = 48
	cam.make_current()
	for i in 5: await process_frame
	for scene in ["water_shock","grease_fire","cold","kraut","cheese","depth","fusion","bosses","status","massacre","trail","sausage","pond","elites","summons"]:
		if args.size()>1 and args[1]!=scene: continue
		d.fields.clear()
		d.enemies.clear()
		d.events.clear()
		d.ground.dirty = true
		await call("_"+scene)
	print("PASS captured reactions")
	quit()

func _shot(name:String):
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(name+".png"))

# Elites of every type beside plain ones, then a rung horde from a wizard's height.
func _elites():
	for i in 8:
		var e = d._spawn(i%4,Vector3(-1+i*1.7,0,1.5 if i%2 else -1.5))
		e.wait = 99.0
		e.elite = i<4
		if i==1: e.cube = 1.0
	for i in 3: d.parade.draw_frame(DT)
	await _shot("elites_mixed")
	d.enemies.clear()
	d.trigger_rush_horde(Vector3(5,0,-12),0)
	var cam = root.get_camera_3d()
	var home:Transform3D = cam.transform
	cam.position = Vector3(5,3.2,10)
	cam.look_at(Vector3(5,1,-12))
	for i in 3:
		await process_frame
		d.parade.draw_frame(DT)
	await _shot("elites_horde")
	cam.transform = home

func _crowd(spots:Array):
	for at in spots:
		var e = d._spawn(R.BRUTE,Vector3(5,0,0)+at)
		e.wait = 99.0
		e.face = 0.0
		e.hp = 400.0
		e.full = 400.0

# Advance the ground and statuses while the crowd holds its marks.
func _play(name:String,seconds:float,shots:Array):
	for i in ceili(seconds*60):
		game.elapsed += DT
		d.step += 1
		d.fusion.flow(DT)
		d.ground.flow(DT)
		for shot in d.shots.values(): d._fly(shot,DT)
		for f in d.fields.values(): d._field_step(f,DT)
		for e in d.enemies.values():
			var spot = e.pos
			d._enemy_step(e,DT)
			e.pos = spot
		d.effect(d.events)
		d.events.clear()
		d.parade.draw_frame(DT)
		if i not in shots: continue
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join("%s-%02d.png" % [name,i]))

func _grease_fire():
	d.ground.pour(R.GREASE,Vector3(3,0,0),3.8,1,20)
	d.ground.pour(R.GREASE,Vector3(9,0,-1),3.8,1,20)
	d.ground.pour(R.SYRUP,Vector3(13,0,1),1.9,1,20)
	d.ground.pour(R.WATER,Vector3(-2,0,2),2.6,1,20)
	_crowd([Vector3(-1,0,-1),Vector3(3,0,-1),Vector3(6,0,-1),Vector3(-6,0,2)])
	await _play("grease",0.8,[45])
	d._impact(R.FIRE,Vector3(1,0.6,0),1,-3)
	await _play("grease-fire",2.4,[6,30,70,140])

func _cold():
	d.ground.pour(R.WATER,Vector3(5,0,0),4.25,1,20)
	d.ground.pour(R.WATER,Vector3(11,0,-1),4.25,1,20)
	d.ground.pour(R.GREASE,Vector3(-1,0,1),2.6,1,20)
	_crowd([Vector3.ZERO,Vector3(3,0,-1),Vector3(7,0,-1),Vector3(-6,0,0)])
	await _play("cold",0.5,[])
	d._impact(R.SNOW,Vector3(6,0.6,0),1,1)
	await _play("cold-chill",0.8,[4,40])
	await _play("cold-solid",1.6,[90])
	d.arsenal._hit(d,1,Book.STONE_SHOT,d.enemies.values()[0],Vector3(5,1,5),1.0,28)
	await _play("cold-shatter",0.5,[6,20])

func _kraut():
	d.ground.pour(R.ACID,Vector3(5,0,0),2.8,1,20)
	d.ground.pour(R.WATER,Vector3(9,0,-1),3.0,1,20)
	d.ground.pour(R.BLOOD,Vector3(0,0,1),1.6,1,20)
	d.ground.pour(R.BLOOD,Vector3(-1,0,-2),1.2,1,20)
	_crowd([Vector3.ZERO,Vector3(4,0,-1),Vector3(-6,0,0)])
	await _play("kraut",2.8,[40,160])
	d.ground.electrify(Vector3(5,0,0),1.0,1.0,3.0,0.5)
	await _play("kraut-live",0.6,[14])

func _cheese():
	d.ground.pour(R.LAVA,Vector3(5,0,0),2.9,1,20)
	d.ground.pour(R.GREASE,Vector3(9.4,0,-1),2.4,1,20)
	d.ground.pour(R.WATER,Vector3(1.2,0,0),2.4,1,20)
	_crowd([Vector3.ZERO,Vector3(4,0,-1),Vector3(-6,0,0)])
	await _play("cheese",3.0,[4,40,160])
	d._impact(R.SNOW,Vector3(5,0.6,0),1,1)
	await _play("cheese-set",1.0,[50])

# Cast real spells: a grinder over kraut, then a top tier Chili Bomb.
func _depth():
	_crowd([Vector3(0,0,-2),Vector3(4,0,-3),Vector3(-5,0,-2)])
	d.ground.pour(R.ACID,Vector3(3,0,1),2.6,1,20)
	var arsenal = d.arsenal
	var wizard = game.players[1]
	wizard.position = Vector3(5,0,8)
	arsenal.cast(d,1,wizard,Book.TORNADO,Vector3(5,1,8),Vector3.FORWARD,null,1.0,Vector3(4,0,1))
	await _play("depth-grinder",1.4,[80])
	arsenal.tier = 5
	arsenal._launch(d,1,Book.FLAME_BOMB,Vector3(5,2,6),Vector3(0,-0.25,-1).normalized(),1.0)
	arsenal.tier = 1
	await _play("depth-bomb",1.6,[20,80])

# Every status on its own body, then on wizards, then a block breaking.
func _status():
	var looks := [["burn"],["wet"],["oil"],["toxic"],["shock"],["goo"],["ice"],["ice","cube"],["burn","oil"],["wet","shock"],["toxic","goo"],[]]
	for i in looks.size():
		var e = d._spawn([R.BRUTE,R.GRUNT,R.CHARGER,R.SPITTER][i%4] if i>7 else R.BRUTE,Vector3(-3.5+(i%6)*3.4,0,-5+i/6*5))
		e.face = PI
		for key in looks[i]: e[key] = 9.0
	for i in 40:
		d.parade.draw_frame(DT)
		if i not in [20,39]: continue
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join("status-%02d.png" % i))
	d.enemies.clear()
	var wizard = game.players[1]
	wizard.show()
	for i in 7:
		wizard.position = Vector3(5,0,6)
		wizard.ail = 1<<i if i<6 else 0
		for k in 12:
			await process_frame
			d.parade.draw_frame(DT)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().get_region(Rect2i(340,160,600,500)).save_png(folder.path_join("wizard-%d.png" % i))
	wizard.hide()
	var block = d._spawn(R.BRUTE,Vector3(5,0,4))
	block.cube = 2.0
	block.ice = 2.0
	block.wait = 99.0
	await _play("status-block",0.2,[5])
	d.arsenal._hit(d,1,Book.STONE_SHOT,block,Vector3(5,1,8),1.0,28)
	await _play("status-break",0.8,[6,18])

# Bill's sheet of flame, The Cook's leap and a spitter's shot, warnings first.
func _bosses():
	var wizard = game.players[1]
	wizard.position = Vector3(8,0,8)
	var bill = d._spawn(R.BILL,Vector3(3,0,-6))
	bill.face = PI+0.3
	bill.action = R.WAVE
	bill.wind = R.WIND[R.WAVE]
	bill.wait = 99.0
	d.ground.pour(R.GREASE,Vector3(7,0,1),2.6,1,20)
	await _play("boss-wave",2.6,[45,70,85,100,140])
	d.enemies.clear()
	d.fields.clear()
	var cook = d._spawn(R.COOK,Vector3(-7,0,-7))
	cook.wait = 0.0
	cook.action = R.FAN
	cook.face = atan2(-15,-15)
	cook.wind = 0.5
	cook.target = Vector3(8,1,8)
	await _play("boss-fan",0.9,[15,48])
	d.shots.clear()
	cook.wait = 0.0
	cook.action = R.WALK
	cook.pos = Vector3(-14,0,-14)
	for i in 80:
		game.elapsed += DT
		d.step += 1
		if cook.action==R.FAN:
			cook.action = R.WALK
			cook.wind = 0.0
			cook.wait = 0.0
		for f in d.fields.values(): d._field_step(f,DT)
		d._enemy_step(cook,DT)
		d.effect(d.events)
		d.events.clear()
		d.parade.draw_frame(DT)
		if i not in [25,52,70]: continue
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join("boss-leap-%02d.png" % i))

# All six master spells, one after another, against two packs.
func _fusion():
	var frames := [[22,60],[22,60],[22,40],[70,110],[50,110],[30,100]]
	for i in 6:
		d.fields.clear()
		d.enemies.clear()
		d.fusion.reactions.clear()
		_crowd([Vector3(-4,0,-1),Vector3(-2,0,0),Vector3(-3,0,-3),Vector3(6,0,-4),Vector3(8,0,-3)])
		var wizard = game.players[1]
		wizard.position = Vector3(2,0,7)
		d.fusion.cast(1,wizard,i,d.enemies.values()[1].pos,2.8)
		await _play("fusion-"+str(i),2.0,frames[i])

func _water_shock():
	d.ground.pour(R.WATER,Vector3(5,0,0),4.25,1,20)
	d.ground.pour(R.WATER,Vector3(11,0,-1),4.25,1,20)
	_crowd([Vector3.ZERO,Vector3(3,0,-1),Vector3(6,0,-1),Vector3(-6,0,-2)])
	await _play("water",0.8,[45])
	d._chain(game.players[1],Vector3(5,2,8),d.enemies.values()[0],1,{})
	await _play("water-live",0.6,[1,6,14,30])

# Two packs go down one after the other and leave the plaza coated.
func _massacre():
	for pack in 2:
		for i in 44:
			var out := Vector3.RIGHT.rotated(Vector3.UP,i*2.4)*sqrt(i)*1.35
			_crowd([Vector3(-4+pack*7,0,-3+pack*3)+out])
		await _play("massacre-%d-before" % pack,0.1,[2])
		var bodies = d.enemies.values()
		for i in bodies.size():
			d._die(bodies[i])
			if i%3==0: await _play("massacre",0.03,[])
		await _play("massacre-%d" % pack,1.5,[4,80])

# A wizard slides out of a pool on a curve.
func _trail():
	d.enter_stage(1,game.elapsed)
	for i in 5: _crowd([Vector3(-3+i%2,0,-3+i*0.6)])
	for e in d.enemies.values(): d._die(e)
	await _play("trail",1.0,[])
	var wizard = game.players[1]
	wizard.sliding = true
	for i in 70:
		var u := i/69.0
		wizard.position = Vector3(-2+15*u,0,-3+7*u*u)
		wizard.hold()
		d.parade.draw_frame(DT)
		if i in [35,69]: await _shot("trail-%d"%i)
	wizard.sliding = false

# A pack dies, then Blood Sausage drinks part of what it left.
func _sausage():
	for i in 26:
		_crowd([Vector3.RIGHT.rotated(Vector3.UP,i*2.4)*sqrt(i)*1.5-Vector3(3,0,2)])
	for e in d.enemies.values(): d._die(e)
	await _play("sausage",1.2,[70])
	var wizard = game.players[1]
	wizard.position = Vector3(5,0,2)
	d.arsenal.cast(d,1,wizard,Book.NECROMANCY,wizard.position+Vector3.UP,Vector3.FORWARD,null,1.0,wizard.position)
	await _play("sausage-raise",1.4,[8,20,34,80])

# Beefcake and Blood Sausage from every side, standing and then walking, beside a brute and a grunt.
func _summons():
	var cam = root.get_camera_3d()
	var home:Transform3D = cam.transform
	var fov:float = cam.fov
	for kind in 2:
		d.fields.clear()
		d.enemies.clear()
		var gap:float = [3.0,2.0][kind]
		cam.position = Vector3(5,2.4,13)
		cam.look_at(Vector3(5,1.1,0))
		cam.fov = [36.0,25.0][kind]
		for i in 5:
			var f = d._make_field(d.Arsenal.OBJECT+[Book.GRISTLE_TANK,Book.NECROMANCY][kind],Vector3(5+(i-2)*gap,0,0),1,0,4.0,60)
			f.way = Vector3.BACK.rotated(Vector3.UP,[0.0,0.7,1.57,PI,-0.7][i])
		d._spawn([R.BRUTE,R.GRUNT][kind],Vector3(5+gap*1.5,0,-2.5)).wait = 99.0
		var name:String = "summons-"+["beefcake","sausage"][kind]
		for frame in 36:
			if frame>=20:
				for f in d.fields.values(): f.pos += f.way*6*DT
			d.parade.draw_frame(DT)
			if frame in [2,16,26,30,34]: await _shot("%s-%02d" % [name,frame])
	cam.transform = home
	cam.fov = fov

# Bodies fall in and around standing water.
func _pond():
	d.ground.pour(R.WATER,Vector3(4,0,-1),5.0,1,30)
	for at in [Vector3(-2,0,-1),Vector3(0.5,0,1),Vector3(-6.5,0,0)]: _crowd([at])
	await _play("pond",0.3,[4])
	for e in d.enemies.values(): d._die(e)
	await _play("pond-blood",7.6,[20,90,240,450])
