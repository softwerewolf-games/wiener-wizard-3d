extends SceneTree
# Run with --script res://arena/check.gd, optionally with -- --photos.
# Another set of layouts: -- --seeds=1,2,3. The first is also ridden.
# Drives production wizards down every route and launcher at once.
const Park = preload("res://arena/park.gd")
const Player = preload("res://actors/player.gd")
const Grounds = Park.Grounds
const TICKS := 1200 # the longest links take 15 s on foot up the far side
var scene := Park.new()
var errors := 0
var seeds := [101,202,303,404]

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
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seeds="): seeds = Array(arg.trim_prefix("--seeds=").split(",")).map(func(s): return int(s))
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
	await _tricks()
	print("Arena errors ",errors)
	quit(1 if errors else 0)

func _surface():
	var steepest := 0.0
	var face := 90.0
	for piece in scene.grounds.pieces:
		if piece.kind==Grounds.RIDGE:
			for z in piece.stations():
				var gone:float = piece.start+z+piece.half.y
				if gone>Grounds.FADE and piece.whole-gone>Grounds.FADE: face = minf(face,rad_to_deg(piece.normal(piece.half.x-2,z*0.99).angle_to(Vector3.UP)))
			continue
		var across := [0.0,Grounds.CHUTE_FLOOR] if piece.kind==Grounds.CHUTE else [0.0]
		for z in piece.stations():
			for x in across: steepest = maxf(steepest,tan(piece.normal(x,z*0.999).angle_to(Vector3.UP)))
	_test(face>52 and face<66,"surf ridges too steep to walk, slide still grips, %.1f degrees" % face)
	_test(rad_to_deg(atan(steepest))<45,"every ramp walkable, steepest %.1f degrees" % rad_to_deg(atan(steepest)))
	# Slabs and ramps must match what enemies and spells sample. Tents and
	# stalls share the body, so skip hits on anything after the land.
	var space := scene.get_world_3d().direct_space_state
	var land := scene.grounds.pieces.size()+1
	var error := 0.0
	var hits := 0
	var raised := 0
	var wide := int(scene.grounds.radius)-2
	for z in range(-wide,wide+1,3):
		for x in range(-wide,wide+1,3):
			var p := Vector3(x+0.3,0,z+0.7)
			if p.length()>wide+1: continue
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*70,p-Vector3.UP*4,1))
			if hit.is_empty():
				error = INF
				continue
			if hit.collider!=scene.solid: continue # a pile
			var node := scene.solid.shape_owner_get_owner(scene.solid.shape_find_owner(hit.shape))
			if node.get_index()>=land: continue
			hits += 1
			raised += int(hit.position.y>1)
			# Either height is right for a ray that lands exactly on an edge.
			var miss := INF
			# Collision is flat between cuts, so the outside of a bend falls up to
			# 2.5 cm short of the true curve.
			for i in 9:
				var nudge:Vector3 = scene._rad(TAU*i/8)*0.04 if i<8 else Vector3.ZERO
				miss = minf(miss,absf(hit.position.y-scene.ground_height(p+nudge)))
			if miss>0.08: print("Height mismatch ",miss," at ",hit.position)
			error = maxf(error,miss)
	_test(error<0.08 and raised>2000,"sampled heights match collision, worst %.3f m of %d, %d raised" % [error,hits,raised])
	# The jump ramps, run-outs and stands must not run into one another. Those on
	# the ring road stand back to back.
	for i in scene.jump_frames.size():
		var frame:Transform3D = scene.jump_frames[i]
		var ends := Grounds.KICK_LENGTH*(2 if i<scene.grounds.kickers*2 else 1)
		var clear := true
		for side in [-5,0,5]:
			for along in range(-14,60,4):
				if along>=0 and along<=ends: continue
				clear = clear and scene.ground_height(frame*Vector3(side,0,-along))<0.01
		_test(clear,"jump ramp at %s has a clear run" % frame.origin.round())
	var crowded := 0
	for piece in scene.grounds.pieces:
		if piece.kind!=Grounds.CHUTE and piece.kind!=Grounds.RIDGE: continue
		for z in piece.stations():
			for x in [-piece.half.x,piece.half.x]:
				var p:Vector3 = piece.surface(x,z)
				if Vector2(p.x,p.z).length()<=scene.grounds.ring-Grounds.KICK_HALF: continue
				if crowded==0: print("Run on the ring road at ",p.round())
				crowded += 1
	_test(crowded==0,"long runs stay off the ring road")
	for ride in scene.grounds.rides+scene.grounds.crests:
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
	var hits := scene.get_world_3d().direct_space_state.intersect_shape(query,1)
	if not hits.is_empty(): print("Obstruction ",p," ",hits[0].collider," ",hits[0].shape)
	return not hits.is_empty()

func _placement():
	var report:Dictionary = scene.grounds.validate()
	_test(report.ok,"grounds built-in flow validator (%s)" % [", ".join(report.issues) if not report.ok else "clean"])
	var clear := true
	var relics := 0
	for st in scene.grounds.stations:
		if _blocked(st.pos): clear = false
		if st.kind == Grounds.STATION_RELIC:
			relics += 1
			clear = clear and scene.ground_height(st.pos)>14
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
	# One surfer steers along each face. A second lets go of the controls.
	var surfers := []
	for crest in scene.grounds.crests:
		for side in [-1,1]:
			for steers in [true,false]:
				var s := _wizard(crest[0],(crest[1]-crest[0]).normalized()*14)
				s.crest = crest
				s.side = side
				s.steers = steers
				s.near = 0
				s.drift = 0.0
				s.off = false
				surfers.append(s)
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
	# Between two ring ramps, beyond the road, where no layout puts anything.
	var outside := scene._rad(scene.grounds.kicker_start+TAU*2.35/scene.grounds.kickers)
	var outward := _wizard(outside*(scene.grounds.radius-16),outside*40)
	var edge := 0.0
	var began := Time.get_ticks_msec()
	for tick in roundi(TICKS*scene.grounds.wide()):
		for r in riders: _ride(r,tick)
		for s in surfers: _surf(s,tick)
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
		var low := INF
		for p in r.line: low = minf(low,p.y)
		var drop:float = r.line[0].y-low
		_test(r.done and (r.long or r.stray<5) and r.fast>sqrt(drop)*5,"%s: %.0f m drop, %.1f s, top %.0f m/s, widest %.1f m" % ["wing line" if r.long else "ramp",drop,r.time/60.0,r.fast,r.stray])
	for s in surfers:
		if s.steers: _test(s.done and not s.off and s.fast>28,"surf ridge held %.0f%% of the way in %.1f s, top %.0f m/s, widest %.1f m" % [100.0*s.near/(s.crest.size()-1),s.time/60.0,s.fast,s.drift])
		else: _test(s.off,"letting go slips off the ridge after %.0f%%" % (100.0*s.near/(s.crest.size()-1)))
	for j in jumpers: _test(j.done and j.peak-j.from.y>7 and j.distance>25,"jump ramp: %.0f m up, %.0f m out" % [j.peak-j.from.y,j.get("distance",0.0)])
	for one in lobbed:
		var miss := Vector2(one.p.position.x-one.to.x,one.p.position.z-one.to.z).length()
		_test(one.done and miss<6 and one.p.position.y>scene.ground_height(one.to)-1,"high striker lands %.1f m from its hilltop mark" % miss)
	var lowest := INF
	for i in bounced.size(): lowest = minf(lowest,bounced[i].peak-scene.pads[i].y)
	_test(lowest>9,"Pad peak at least %.1f m" % lowest)
	_test(edge>scene.grounds.radius-4 and edge<=scene.grounds.radius,"fence holds at %.1f m" % edge)
	print("Drive time (ms) ",Time.get_ticks_msec()-began)
	for entry in riders + surfers + jumpers + lobbed + bounced + [spawn, outward]:
		entry.p.queue_free()

func _procedural_seeds():
	var shapes := [_shape(scene.grounds)]
	for seed_val in seeds:
		scene.rebuild(seed_val)
		for i in 3: await physics_frame
		var report:Dictionary = scene.grounds.validate()
		_test(report.ok,"procedural seed %d flow valid (%s)" % [seed_val, ", ".join(report.issues) if not report.ok else "ok"])
		shapes.append(_shape(scene.grounds))
		_surface()
		_placement()
		_same_plan()
		if seed_val == seeds[0]:
			await _drive()
	# Turning a park round does not make it a new one, so compare distances
	# between landmarks, which a turn leaves alone.
	var alike := 0
	for i in shapes.size():
		for k in i:
			var most := 0.0
			for n in shapes[i].size(): most = maxf(most,absf(shapes[i][n]-shapes[k][n]))
			alike += int(most<8)
	_test(alike==0,"every seed lays out a different park, not the same one turned (%d alike)" % alike)

func _shape(grounds) -> Array:
	var out := []
	for i in 4:
		out.append(grounds.stands[i].at.length())
		for k in i: out.append(grounds.stands[i].at.distance_to(grounds.stands[k].at))
	return out

# A joined player builds from the plan as it arrives over the network.
func _same_plan():
	var plan:Dictionary = bytes_to_var(var_to_bytes(scene.grounds.plan()))
	var copy = Grounds.new(scene.current_seed,plan)
	var same:bool = copy.pieces.size()==scene.grounds.pieces.size() and copy.stations==scene.grounds.stations and copy.pads==scene.grounds.pads and copy.strikers==scene.grounds.strikers and copy.path_angles==scene.grounds.path_angles
	var wide := int(scene.grounds.radius)-10
	for x in range(-wide,wide+1,7):
		for z in range(-wide,wide+1,7):
			same = same and copy.height(Vector3(x,0,z))==scene.grounds.height(Vector3(x,0,z))
	_test(same,"a joined player builds the same park from the plan (%d bytes)" % var_to_bytes(plan).size())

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

# Drop onto a surf face with and without slide, then ride up a chute's wall.
func _tricks():
	scene.rebuild(0) # whose ridge and chute have bends to try
	for i in 3: await physics_frame
	var ridge:Grounds.Piece
	var chute:Grounds.Piece
	for piece in scene.grounds.pieces:
		if piece.bend==0: continue
		# Sample where the cross-section is fully formed.
		if minf(piece.start+piece.half.y,piece.whole-piece.start-piece.half.y)<Grounds.FADE+8: continue
		if absf(piece.start+piece.half.y-piece.dip)<Grounds.FADE+Grounds.DIP and piece.dip>0: continue
		if piece.kind==Grounds.RIDGE and not ridge: ridge = piece
		if piece.kind==Grounds.CHUTE and not chute: chute = piece
	var drops := []
	for i in 2:
		var one := _wizard(ridge.surface(4,0))
		one.p.position.y += 9
		drops.append(one)
	var up := _wizard(chute.surface(0,0),chute.normal(chute.half.x,0)*Vector3(-1,0,-1)*40)
	var out:Vector3 = (up.p.velocity*Vector3(1,0,1)).normalized()
	var rim := chute.surface(chute.half.x,0).y
	var landed := [0.0,0.0]
	for tick in 75:
		for i in 2:
			_move(drops[i],Vector3.ZERO,i==0)
			if drops[i].p.is_on_floor() and landed[i]==0: landed[i] = Vector2(drops[i].p.velocity.x,drops[i].p.velocity.z).length()
		if tick<45: _move(up,out,true)
		await physics_frame
	_test(landed[0]>12,"slide turns a 9 m fall into %.0f m/s along the face" % landed[0])
	_test(up.peak>rim+3,"a chute wall launches %.1f m above its rim" % (up.peak-rim))

# Aim down the ridge and lean up or down the face to stay beside the crest.
func _surf(s:Dictionary, tick:int):
	if s.done or s.off: return
	var p = s.p
	var crest:PackedVector3Array = s.crest
	var here := Vector3(p.position.x,0,p.position.z)
	while s.near<crest.size()-2 and here.distance_to(crest[s.near]*Vector3(1,0,1))>here.distance_to(crest[s.near+1]*Vector3(1,0,1)): s.near += 1
	var way := ((crest[s.near+1]-crest[maxi(0,s.near-1)])*Vector3(1,0,1)).normalized()
	var out:Vector3 = way.cross(Vector3.UP)*s.side
	var from_crest := (here-crest[s.near]*Vector3(1,0,1)).dot(out)
	s.drift = maxf(s.drift,absf(from_crest))
	# The faces reach the ground before the crest does.
	if crest[s.near].y<5:
		s.done = true
		s.time = tick
		return
	if s.near>3 and scene.ground_height(p.position)<0.05 and p.is_on_floor():
		s.off = true
		return
	var goal := minf(4,s.near*1.0)
	if s.steers or s.near<3: _move(s,(way+out*clampf((goal-from_crest)*0.25,-0.9,0.9)).normalized(),true)
	else:
		p.simulate(1.0/60,{"move":Vector2.ZERO,"aim":way,"jump":false,"dash":false,"slide":true})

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
