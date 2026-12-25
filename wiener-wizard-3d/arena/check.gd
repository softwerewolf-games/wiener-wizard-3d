extends SceneTree
# Run with --script res://arena/check.gd, optionally with -- --photos.
# Drives production wizards down every route and launcher at once.
const Park = preload("res://arena/park.gd")
const Player = preload("res://actors/player.gd")
const Grounds = Park.Grounds
const TICKS := 900
var scene := Park.new()
var errors := 0

# The parts of a session that player.gd reads.
var colors := [Color.WHITE]
var kind := "solo"
var mode := "playing"
func controls_enabled() -> bool: return false
func sound(_cue:String): pass

func _initialize():
	call_deferred("_run")

func _test(ok:bool, label:String):
	print("PASS " if ok else "FAIL ",label)
	if not ok:
		printerr("FAIL ",label)
		errors += 1

func _run():
	var start := Time.get_ticks_msec()
	root.add_child(scene)
	print("Arena load time (ms) ",Time.get_ticks_msec()-start)
	if "--photos" in OS.get_cmdline_user_args():
		await _photos()
		return
	for i in 3: await physics_frame
	_surface()
	_placement()
	await _drive()
	await _procedural_seeds()
	print("Arena errors ",errors)
	quit(1 if errors else 0)

func _surface():
	var steepest := 0.0
	for piece in scene.grounds.pieces: steepest = maxf(steepest,(piece.high-piece.low)/(piece.half.y*2))
	_test(rad_to_deg(atan(steepest))<45,"every ramp walkable, steepest %.1f degrees" % rad_to_deg(atan(steepest)))
	# Slabs and ramps must match what enemies and spells sample. Tents and
	# stalls share the body, so skip hits on anything after the land.
	var space := scene.get_world_3d().direct_space_state
	var land := scene.grounds.pieces.size()+1
	var error := 0.0
	var hits := 0
	var raised := 0
	for z in range(-248,249,3):
		for x in range(-248,249,3):
			var p := Vector3(x+0.3,0,z+0.7)
			if p.length()>249: continue
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*70,p-Vector3.UP*4,1))
			if hit.is_empty():
				error = INF
				continue
			var node := scene.solid.shape_owner_get_owner(scene.solid.shape_find_owner(hit.shape))
			if node.get_index()>=land: continue
			hits += 1
			raised += int(hit.position.y>1)
			# Either height is right for a ray that lands exactly on an edge.
			var miss := INF
			for nudge in [Vector3.ZERO,Vector3(0.02,0,0.01),Vector3(-0.02,0,-0.01),Vector3(0.01,0,-0.02),Vector3(-0.01,0,0.02)]:
				miss = minf(miss,absf(hit.position.y-scene.ground_height(p+nudge)))
			if miss>0.05: print("Height mismatch ",miss," at ",hit.position)
			error = maxf(error,miss)
	_test(error<0.05 and raised>2000,"sampled heights match collision, worst %.3f m of %d, %d raised" % [error,hits,raised])
	# The jump ramps, run-outs and stands must not run into one another.
	for frame in scene.jump_frames:
		var clear := true
		for side in [-5,0,5]:
			for along in range(-14,60,4):
				if along>=0 and along<=Grounds.KICK_LENGTH: continue
				clear = clear and scene.ground_height(frame*Vector3(side,0,-along))<0.01
		_test(clear,"jump ramp at %s has a clear run" % frame.origin.round())
	for ride in scene.grounds.rides:
		var foot:Vector3 = ride[-1]
		if foot.y>1: continue
		var away := (foot-ride[-2])*Vector3(1,0,1)
		var clear := true
		for along in range(2,24,3): clear = clear and scene.ground_height(foot+away.normalized()*along)<0.01
		_test(clear,"run-out at %s" % foot.round())

func _blocked(p:Vector3) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.44
	shape.height = 1.9
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1
	query.transform.origin = Vector3(p.x,scene.ground_height(p)+1.5,p.z)
	return not scene.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()

func _placement():
	var report:Dictionary = scene.grounds.validate()
	_test(report.ok,"grounds built-in flow validator (%s)" % [", ".join(report.issues) if not report.ok else "clean"])
	var clear := true
	var relics := 0
	for st in scene.grounds.stations:
		if _blocked(st.pos): clear = false
		if st.kind == Grounds.STATION_RELIC:
			relics += 1
			clear = clear and scene.ground_height(st.pos)>15
	for p in scene.pads: clear = clear and not _blocked(p)
	for p in scene.strikers: clear = clear and not _blocked(p[0])
	_test(clear and relics==3,"chests/stations on valid surfaces, launchers unobstructed (%d stations)" % scene.grounds.stations.size())
	for p in scene.pads:
		if scene.ground_height(p)==0 and scene.grounds.clearance(p)>2.5: continue
		print("Pad crowded at ",p)
		clear = false
	_test(clear,"star pads on open floor")
	var blocked := 0
	for ride in scene.grounds.rides:
		for k in range(1,ride.size()):
			var side := (ride[k]-ride[k-1]).cross(Vector3.UP).normalized()
			for i in 12:
				for across in [-5,0,5]:
					if _blocked(ride[k-1].lerp(ride[k],i/11.0)+side*across):
						blocked += 1
						print("Blocked ",ride[k-1].lerp(ride[k],i/11.0).round())
	_test(blocked==0,"rides free of props (%d blocked)" % blocked)

func _wizard(at:Vector3, velocity:=Vector3.ZERO) -> Dictionary:
	var p := Player.new()
	root.add_child(p)
	p.add_to_group("wizard")
	p.setup(self,1,0,false)
	p.set_process(false)
	at.y = scene.ground_height(at)+0.1
	p.position = at
	p.velocity = velocity
	return {"p":p,"fast":0.0,"peak":-INF,"stray":0.0,"next":0,"time":0,"done":false}

func _drive():
	var riders := []
	for ride in scene.grounds.rides:
		var line := PackedVector3Array()
		for k in ride.size()-1:
			var steps := ceili(ride[k].distance_to(ride[k+1])/3)
			for i in steps: line.append(ride[k].lerp(ride[k+1],float(i)/steps))
		line.append(ride[-1])
		var rider := _wizard(line[0],(line[1]-line[0]).normalized()*14)
		rider.line = line
		rider.long = ride.size()>3
		riders.append(rider)
	var jumpers := []
	for frame in scene.jump_frames:
		var forward:Vector3 = -frame.basis.z
		var jumper := _wizard(frame.origin-forward*3,forward*30)
		jumper.forward = forward
		jumper.from = frame.origin
		jumpers.append(jumper)
	var lobbed := []
	for striker in scene.strikers:
		var one := _wizard(striker[0])
		one.to = striker[3]
		lobbed.append(one)
	var bounced := []
	for pad in scene.pads: bounced.append(_wizard(pad))
	var spawn := _wizard(Vector3(0,0,6))
	# Between two ring ramps.
	var outside := scene._rad(scene.grounds.kicker_start+TAU*2.35/Grounds.KICKERS)
	var outward := _wizard(outside*200,outside*40)
	var edge := 0.0
	var began := Time.get_ticks_msec()
	for tick in TICKS:
		for r in riders: _ride(r,tick)
		for j in jumpers:
			if not j.done: _move(j,j.forward,true)
			var ahead:float = (j.p.position-j.from).dot(j.forward)
			if ahead>Grounds.KICK_LENGTH and j.p.is_on_floor() and not j.done:
				j.done = true
				j.distance = ahead-Grounds.KICK_LENGTH
		for one in lobbed+bounced:
			if one.done: continue
			_move(one,Vector3.ZERO,false)
			if tick>30 and one.p.is_on_floor(): one.done = true
		if tick<60: _move(spawn,Vector3.ZERO,false)
		if tick<300:
			_move(outward,outside,false)
			edge = maxf(edge,Vector2(outward.p.position.x,outward.p.position.z).length())
		# Keep the physics server's areas in step, without waiting on real time.
		await physics_frame
	_test(absf(spawn.p.position.y)<0.05 and spawn.p.is_on_floor(),"level spawn")
	for r in riders:
		var drop:float = r.line[0].y-r.line[-1].y
		_test(r.done and (r.long or r.stray<5) and r.fast>sqrt(drop)*5,"%s: %.0f m drop, %.1f s, top %.0f m/s, widest %.1f m" % ["wing line" if r.long else "ramp",drop,r.time/60.0,r.fast,r.stray])
	for j in jumpers: _test(j.done and j.peak-j.from.y>10 and j.distance>25,"jump ramp: %.0f m up, %.0f m out" % [j.peak-j.from.y,j.get("distance",0.0)])
	for one in lobbed:
		var miss := Vector2(one.p.position.x-one.to.x,one.p.position.z-one.to.z).length()
		_test(one.done and miss<6 and one.p.position.y>scene.ground_height(one.to)-1,"high striker lands %.1f m from its hilltop mark" % miss)
	var lowest := INF
	for i in bounced.size(): lowest = minf(lowest,bounced[i].peak-scene.pads[i].y)
	_test(lowest>9,"Pad peak at least %.1f m" % lowest)
	_test(edge>246 and edge<=Grounds.RADIUS,"fence holds at %.1f m" % edge)
	print("Drive time (ms) ",Time.get_ticks_msec()-began)
	for entry in riders + jumpers + lobbed + bounced + [spawn, outward]:
		entry.p.queue_free()

func _procedural_seeds():
	var first_big_top:Vector3 = scene.grounds.stands[Grounds.BIG_TOP].at
	var varied := false
	for seed_val in [101, 202, 303, 404]:
		scene.rebuild(seed_val)
		for i in 3: await physics_frame
		var report:Dictionary = scene.grounds.validate()
		_test(report.ok,"procedural seed %d flow valid (%s)" % [seed_val, ", ".join(report.issues) if not report.ok else "ok"])
		if scene.grounds.stands[Grounds.BIG_TOP].at.distance_to(first_big_top) > 20.0:
			varied = true
		_placement()
		if seed_val == 101:
			await _drive()
	_test(varied,"procedural seeds vary stand layout")

func _move(one:Dictionary, wish:Vector3, slide:bool):
	var p = one.p
	# Aim along the course like a player steering with the camera.
	var aim := wish if wish else Vector3.FORWARD
	p.simulate(1.0/60,{"move":Vector2(0,-1) if wish else Vector2.ZERO,"aim":aim,"jump":false,"dash":false,"slide":slide})
	one.fast = maxf(one.fast,Vector2(p.velocity.x,p.velocity.z).length())
	one.peak = maxf(one.peak,p.position.y)

func _ride(r:Dictionary, tick:int):
	if r.done: return
	var p = r.p
	var line:PackedVector3Array = r.line
	var here := Vector2(p.position.x,p.position.z)
	while r.next<line.size()-1 and here.distance_to(Vector2(line[r.next].x,line[r.next].z))>=here.distance_to(Vector2(line[r.next+1].x,line[r.next+1].z)): r.next += 1
	if r.next>=line.size()-2:
		r.done = true
		r.time = tick
		return
	var k:int = clampi(r.next,1,line.size()-2)
	var tangent := Vector2(line[k+1].x-line[k-1].x,line[k+1].z-line[k-1].z).normalized()
	r.stray = maxf(r.stray,absf((here-Vector2(line[k].x,line[k].z)).cross(tangent)))
	var goal := line[mini(r.next+5,line.size()-1)]
	var wish := Vector3(goal.x-p.position.x,0,goal.z-p.position.z).normalized()
	# Slide wherever the route falls. Run up the climbs.
	_move(r,wish,line[k+1].y<=line[k-1].y+0.05)

func _photos():
	var cam := Camera3D.new()
	root.add_child(cam)
	var env := scene.get_world_3d().environment
	var views := [
		[Vector3(0,330,200),Vector3(0,0,10),62],
		[Vector3(10,6,17),Vector3(1,3,-7),48],
		[Vector3(4,5,12),Vector3(-60,20,-60),74],
		[Vector3(8,5,-4),Vector3(98,26,-31),74],
		[Vector3(-78,42,-78),Vector3(-20,0,-20),78],
		[Vector3(-30,22,-190),Vector3(20,10,-150),74]
	]
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_NEAREST
	root.scaling_3d_scale = 0.5
	for i in views.size():
		cam.position = views[i][0]
		cam.near = 1.0 if i==0 else 0.05
		cam.look_at(views[i][1])
		cam.fov = views[i][2]
		env.fog_enabled = i>0
		for j in 4: await process_frame
		await RenderingServer.frame_post_draw
		var err := root.get_texture().get_image().save_png("/tmp/ww_park%d.png"%i)
		print("View ",i," save ",err," draw calls ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		if err != OK:
			quit(1)
			return
	quit()
