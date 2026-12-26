extends SceneTree

# Burning ground from the player's camera and from above. Run with a display:
# --script tests/fire_preview.gd -- <output directory>
const R = preload("res://combat/rules.gd")
const DT := 1.0/60.0

class Session extends "res://main.gd":
	func _refresh_mouse(): pass
	func sound(_cue): pass

func _initialize():
	_capture.call_deferred()

func _capture():
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name()=="headless":
		push_error("Pass a capture folder and run with a display")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(args[0])
	var game := Session.new()
	root.add_child(game)
	game.set_physics_process(false)
	game.start_run("solo")
	game.ui.hide()
	var d = game.combat
	d.set_process(false)
	var p = game.players[1]
	p.position = Vector3(0,0.03,4)
	p.aim = Vector3.FORWARD
	p._pitch = -0.22
	for i in 5: await process_frame
	var high := Camera3D.new()
	game.add_child(high)
	high.position = Vector3(0,11,7)
	high.look_at(Vector3(0,0,-4))
	for scene in ["blast","hit","small","pool","slick","crowd","mixed"]:
		d.enemies.clear()
		d.fields.clear()
		d.ground.dirty = true
		d.events.clear()
		for i in 2: d.parade.draw_frame(2.0)
		var at := Vector3(0,0,-4)
		match scene:
			# Chili Blast as it is cast, on bare ground and on an enemy.
			"blast": d._impact(R.FIRE,at,1.0,1)
			"hit":
				d._spawn(R.BRUTE,at).face = PI
				d._index_enemies(d.enemies.values())
				d._impact(R.FIRE,at+Vector3.UP,1.0,1)
			"small": d.ground.pour(R.INFERNO,at,1.2,1.0,60.0)
			"slick":
				# Fire creeping along a trail of grease.
				for i in 7: d.ground.pour(R.GREASE,at+Vector3(i*1.7-5.1,0,sin(i*1.1)*1.6),1.3,1.0,60.0)
				d.ground.burn_area(at+Vector3(-5.1,0,0),1.0,1.0)
			"mixed":
				d.ground.pour(R.INFERNO,at+Vector3(-3.5,0,0),3.0,1.0,60.0)
				d.ground.pour(R.LAVA,at+Vector3(3.5,0,0),3.0,1.0,60.0)
			_: d.ground.pour(R.INFERNO,at,4.6,1.0,60.0)
		if scene=="crowd":
			for i in 6: d._spawn(R.BRUTE if i%2 else R.GRUNT,at+Vector3(cos(i*1.05)*2.6,0,sin(i*1.05)*2.6)).face = PI
		for frame in 121:
			game.elapsed += DT
			for e in d.enemies.values(): e.flash = maxf(0,e.flash-DT)
			for f in d.fields.values(): d._field_step(f,DT)
			d.effect(d.events)
			d.events.clear()
			d.parade.draw_frame(DT)
			var cast:bool = scene in ["blast","hit"]
			if not frame in ([8,20,35,50,70,95,120] if cast else [40,60,80,120]): continue
			for lens in ["player","high"]:
				if lens=="high" and frame!=120: continue
				(high if lens=="high" else p.camera).make_current()
				d.parade.draw_frame(0.0)
				await RenderingServer.frame_post_draw
				var path:String = args[0].path_join("%s-%s-%03d.png" % [scene,lens,frame])
				if root.get_texture().get_image().save_png(path)!=OK:
					push_error("Failed to save "+path)
					quit(1)
					return
			p.camera.make_current()
	print("PASS rendered burning ground")
	quit()
