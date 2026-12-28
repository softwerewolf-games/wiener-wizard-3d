extends SceneTree

# Render actual casts, snapshots of the action, and the normal player camera.
# Run with a display, --script tests/spell_gallery.gd -- <output directory>.
# --only=3,14 picks spells by index. --wet puts the targets in water.
const Book = preload("res://combat/spellbook.gd")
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
	var folder := args[0]
	DirAccess.make_dir_recursive_absolute(folder)
	var game := Session.new()
	root.add_child(game)
	game.set_physics_process(false)
	game.start_run("solo")
	var d = game.combat
	d.set_process(false)
	var p = game.players[1]
	p.allowed = -1
	p.position = Vector3(0,0.03,4)
	p.aim = Vector3.FORWARD
	p._pitch = -0.22
	game.elapsed = 85.0
	for i in 5: await process_frame
	if "--lineup" in args:
		await _lineup(game,folder,"--motion" in args)
		return
	var chosen := range(Book.SPELLS.size())
	for arg in args:
		if arg.begins_with("--only="): chosen = Array(arg.trim_prefix("--only=").split(",")).map(func(id): return int(id))
	for spell in chosen:
		var entry = Book.SPELLS[spell]
		p.build.held = [Vector2i(spell,1)]
		p.hp = 95
		p.velocity = Vector3.RIGHT*6 if spell==Book.ROLLER else Vector3.ZERO
		d.enemies.clear()
		d.fields.clear()
		d.ground.dirty = true
		d.shots.clear()
		d.events.clear()
		d.automatic.clear()
		d.parade.draw_frame(1.0)
		d.parade.draw_frame(1.0)
		if spell==Book.NECROMANCY: d.ground.pour(R.BLOOD,p.position+Vector3.FORWARD*2,1.5,1.0,12.0)
		var close:bool = entry.kind in ["Sweep","Aura","Control","Orbit"]
		var reach := 3.7 if close else 7.0
		if entry.kind in ["Trap","Thrust"]: reach = 2.0
		for offset in [Vector3.ZERO,Vector3(3,0,-2),Vector3(-3,0,-3),Vector3(1,0,-5)]:
			var e = d._spawn(R.BRUTE,p.position+Vector3.FORWARD*reach+offset)
			e.face = PI
		if "--wet" in args: d.ground.pour(R.WATER,p.position+Vector3.FORWARD*(reach+1),4.0,1.0,12.0)
		d._index_enemies(d.enemies.values())
		d._cast_step(1,p,DT,{})
		if spell==Book.BACKSPLASH: d.arsenal.on_hurt(d,1,p)
		for frame in 39:
			game.elapsed += DT
			for e in d.enemies.values():
				for status in d.STATUS: e[status] = maxf(0,e[status]-DT)
			for shot in d.shots.values(): d._fly(shot,DT)
			for field in d.fields.values(): d._field_step(field,DT)
			d.effect(d.events)
			d.events.clear()
			d.parade.draw_frame(DT)
			if frame not in [4,12,23,38]: continue
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			var path := folder.path_join("%02d-%s-%02d.webp" % [spell,entry.id,frame])
			if image.save_webp(path,true,0.93)!=OK:
				push_error("Failed to save "+path)
				quit(1)
				return
		game.elapsed += 10
	await game.ui.audio.finish_playback()
	game.queue_free()
	await process_frame
	await process_frame
	print("PASS rendered ",chosen.size()," spells")
	quit()

# Compare the original Spell Stage framing against production materials,
# the real floor and post pass. Only the test camera and targets are staged.
func _lineup(game,folder:String,motion:bool):
	game.ui.hide()
	game.players[1].hide()
	var cam := Camera3D.new()
	game.add_child(cam)
	# Frame the impacts between the spring pads.
	var center := Vector3(5,0,0)
	cam.position = center+Vector3(0,5.9,12.5)
	cam.look_at(center+Vector3(0,1.37,0))
	cam.fov = 32.0
	cam.make_current()
	var d = game.combat
	var hit := center+Vector3(0,0.65,0)
	for spell in 6:
		d.fields.clear()
		d.ground.dirty = true
		d.events.clear()
		d.parade.draw_frame(2.0)
		d.parade.draw_frame(2.0)
		if spell==R.SHOCK:
			var source := hit
			var share := 1.0
			for end in [hit,center+Vector3(-3.35,1.6,-0.43),center+Vector3(0.8,2.98,-1.25),center+Vector3(3.54,0.98,0.35)]:
				d._vfx("arc",source,spell,share,end)
				share *= R.ARC_FALLOFF
				source = end
		else:
			d._impact(spell,hit,1,1)
		d.effect(d.events)
		for frame in 96:
			d.parade.draw_frame(DT)
			if motion and frame%2!=0: continue
			if not motion and frame not in [6,16,30,54,78]: continue
			await RenderingServer.frame_post_draw
			var path := folder.path_join("%02d-%02d.webp" % [spell,frame])
			if root.get_texture().get_image().save_webp(path,true,0.97)!=OK:
				push_error("Failed to save "+path)
				quit(1)
				return
	print("PASS captured game lineup")
	quit()
