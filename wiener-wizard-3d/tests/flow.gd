extends SceneTree
# Finds the routes a sliding wizard can string together, and rides one.
# Run with --script res://tests/flow.gd, optionally -- --out=<folder> --seed=<n> --area=<n> --quick.
# --quick skips the search for one long ride.
#
# Riders use the production controller with slide held. They never jump or
# dash, so a player always has more in hand. From every place and speed that a
# run lets go of a rider, plan a smooth turn into each run nearby and ride it.
# Each success links two states of the route network.
const Park = preload("res://arena/park.gd")
const Player = preload("res://actors/player.gd")
const Route = preload("res://arena/route.gd")
const RIDERS := 160
const FLOW := 13.0 # slower than this is no longer flowing
const SPARE := 1.5 # kept in hand by the tour
const ENTRY := 16.0 # a slide started from a run
const BUCKET := 6.0
const REACH := 130.0 # longest link between two runs
const TURN := 3.8 # radians, summed over a link
const CELL := 10.0
const NEAR := 20.0
const TOUR_SECONDS := 540.0
const SEARCH_SECONDS := 1500.0
# What a rider carries from one run into the next.
const KEEP := ["position","velocity","sliding","_slide_cooldown","_coyote","_ground_age","_last_vy","_air_jump","_wall","_wall_time","_wall_speed","_kick_time","_kick_at","_dash_time","_from"]

var scene := Park.new()
var lines := []
var states := {} # key -> where a rider left a line, and how fast
var links := {} # key -> [key]
var trails := {} # key of link -> path with speeds
var fails := {}
var queue := []
var pool := []
var errors := 0

var colors := [Color.WHITE]
var kind := "solo"
var mode := "playing"
func controls_enabled() -> bool: return false
func sound(_cue:String): pass

func _initialize(): _run.call_deferred()

func _run():
	var began := Time.get_ticks_msec()
	root.add_child(scene)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--area="): Park.Grounds.area = float(arg.trim_prefix("--area="))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="): scene.rebuild(int(arg.trim_prefix("--seed=")))
	for i in 3: await physics_frame
	_collect()
	for i in RIDERS:
		var p := Player.new()
		root.add_child(p)
		p.add_to_group("wizard")
		p.setup(self,1,0,false)
		p.set_process(false)
		p.position = Vector3(0,-1000,0)
		pool.append({"p":p,"job":{}})
	# Climbs have to be reached with speed from another run.
	for i in lines.size():
		if lines[i].points[-1].y<=lines[i].points[0].y+0.1 or lines[i].flies: queue.append(_job("start",i,lines[i].points[0],lines[i].way*ENTRY,[]))
	while queue.size() or pool.any(func(r): return r.job.size()>0):
		for r in pool:
			if r.job.is_empty() and queue.size(): _begin(r)
			if r.job.size(): _tick(r)
		await physics_frame
	print("Explored %d states in %.1f s" % [states.size(),(Time.get_ticks_msec()-began)/1000.0])
	var loop := _endless()
	_report(loop)
	var tour := {"trail":[],"names":[]} if "--quick" in OS.get_cmdline_user_args() else await _tour(loop)
	_draw(loop,tour)
	print("Flow errors ",errors)
	quit(1 if errors else 0)

func _collect():
	for entry in scene.grounds.courses():
		var points := PackedVector3Array()
		for k in entry.points.size()-1:
			var cuts := maxi(1,ceili(entry.points[k].distance_to(entry.points[k+1])/3))
			for i in cuts: points.append(entry.points[k].lerp(entry.points[k+1],float(i)/cuts))
		points.append(entry.points[-1])
		_line(entry.name,points,entry.get("flies",false))
		if entry.get("both",false):
			points = points.duplicate()
			points.reverse()
			_line(entry.name+" back",points,false)

func _line(title:String, points:PackedVector3Array, flies:bool):
	# Join at the start, or anywhere it runs along the ground.
	var gates := [0]
	for k in range(4,points.size()-16,4):
		if points[k].y<0.3 and not flies: gates.append(k)
	lines.append({"name":title,"points":points,"gates":gates,"way":((points[1]-points[0])*Vector3(1,0,1)).normalized(),"flies":flies})

func _job(from:String, line:int, at:Vector3, velocity:Vector3, link:Array, gate:=0) -> Dictionary:
	var path := PackedVector3Array(link)
	path.append_array(lines[line].points.slice(gate))
	return {"from":from,"line":line,"at":at,"velocity":velocity,"path":path,"link":link.size()}

func _begin(r:Dictionary):
	r.job = queue.pop_back()
	_place(r,r.job.at,r.job.velocity)

func _place(r:Dictionary, at:Vector3, velocity:Vector3):
	var p = r.p
	p.position = Vector3(at.x,scene.ground_height(at)+0.05,at.z)
	p.velocity = velocity
	p.sliding = false
	p._slide_cooldown = 1.0
	p._wall_time = 0.0
	p._kick_time = 0.0
	p._coyote = 0.0
	_rest(r)

# Steer for a point ahead on the path. Returns "" while riding.
func _ride(r:Dictionary, path:PackedVector3Array) -> String:
	var p = r.p
	r.ticks += 1
	var here := Vector2(p.position.x,p.position.z)
	while r.next<path.size()-1 and here.distance_squared_to(_flat(path[r.next]))>=here.distance_squared_to(_flat(path[r.next+1])): r.next += 1
	var speed := Vector2(p.velocity.x,p.velocity.z).length()
	var want:float = clampf(speed*0.26,4,13)
	var k:int = r.next
	while k<path.size()-1 and here.distance_to(_flat(path[k]))<want: k += 1
	var aim := _flat(path[k])-here
	if k==path.size()-1 or aim.length()<1: aim = _flat(path[-1])-_flat(path[-2])
	var wish := Vector3(aim.x,0,aim.y).normalized()
	p.simulate(1.0/60,{"move":Vector2(0,-1),"aim":wish,"jump":false,"dash":false,"slide":true})
	speed = Vector2(p.velocity.x,p.velocity.z).length()
	if r.ticks%4==0: r.trail.append([p.position,speed])
	if r.ticks>5: r.lowest = minf(r.lowest,speed)
	r.slow = r.slow+1 if speed<FLOW else 0
	if r.slow>12: return "slows to a walk"
	if r.next>=path.size()-1 and p.is_on_floor(): return "done"
	if r.ticks>1500: return "takes too long"
	var stray := here.distance_to(_flat(path[r.next]))
	if r.next<path.size()-1 and stray>(24.0 if p.is_on_floor() else 40.0): return "slides off"
	if p.is_on_floor() and stray>3 and absf(p.position.y-path[r.next].y)>4: return "slides off"
	return ""

func _flat(v:Vector3) -> Vector2: return Vector2(v.x,v.z)

func _tick(r:Dictionary):
	var job:Dictionary = r.job
	var end := _ride(r,job.path)
	if end=="": return
	var p = r.p
	if end=="done":
		var to := _key(job.line,p.velocity)
		if not states.has(to):
			states[to] = {"line":job.line,"at":p.position,"velocity":p.velocity*Vector3(1,0,1),"key":to}
			links[to] = []
			_expand(states[to])
		if job.from!="start" and not to in links[job.from]:
			links[job.from].append(to)
			trails[job.from+">"+to] = r.trail
		elif job.from=="start": trails["start>"+to] = r.trail
	else:
		var where:String = "%s → %s" % [states[job.from].line if job.from!="start" else -1,job.line]
		if not fails.has(where): fails[where] = {"why":end,"at":p.position,"from":job.from,"line":job.line,"early":r.next<job.link}
	r.job = {}

func _key(line:int, velocity:Vector3) -> String:
	return "%d@%d" % [line,int(Vector2(velocity.x,velocity.z).length()/BUCKET)]

func _expand(state:Dictionary):
	for plan in _plans(state.at,state.velocity,state.line): queue.append(_job(state.key,plan.line,state.at,state.velocity,plan.link,plan.gate))

# Smooth links from here into the start of every run in reach.
func _plans(at:Vector3, velocity:Vector3, leaving:int) -> Array:
	var out := []
	var speed := velocity.length()
	if speed<FLOW: return out
	var radius := clampf(speed/1.9*1.25,9,40)
	var from := Route.pose(at,velocity)
	for i in lines.size():
		var points:PackedVector3Array = lines[i].points
		if i==leaving: continue
		var best := {}
		var near := REACH
		for gate in lines[i].gates:
			var gap := _flat(points[gate]).distance_to(_flat(at))
			if gap>near: continue
			var way := ((points[gate+1]-points[gate])*Vector3(1,0,1)).normalized()
			# Already lined up with it, so ride straight on.
			if gap<8 and velocity.normalized().dot(way)>0.85 and absf(points[gate].y-at.y)<2:
				best = {"line":i,"gate":gate,"link":[]}
				break
			var link := _bend(at,from,Route.pose(points[gate],way),radius,near)
			if link.is_empty(): link = _bend(at,from,Route.pose(points[gate],way),radius*0.84,near)
			if link.is_empty(): continue
			near = link.size()*2.0
			best = {"line":i,"gate":gate,"link":link}
		if best.size(): out.append(best)
	return out

# The shortest clear turn, straight and turn between two headings.
func _bend(at:Vector3, from:Vector3, to:Vector3, radius:float, limit:float) -> Array:
	for option in Route.options(from,to,radius,radius):
		if option.length>limit or option.turn>TURN: continue
		var link := []
		var before := scene.ground_height(at)
		for q in Route.trace(from,option.legs,2.0):
			var here := Vector3(q.x,0,q.y)
			here.y = scene.ground_height(here)
			if here.y-before>1.4 or before-here.y>2.4 or Vector2(q.x,q.y).length()>scene.grounds.radius-6:
				link = []
				break
			before = here.y
			link.append(here)
		if link.is_empty(): continue
		link.pop_back()
		return link
	return []

# States a rider can keep leaving and coming back to: the largest strongly
# connected part of the network.
func _endless() -> Dictionary:
	var best := {}
	var left := states.keys()
	var back := {}
	for a in links:
		for b in links[a]:
			if not back.has(b): back[b] = []
			back[b].append(a)
	while left.size():
		var there := _flood(left[0],links)
		var here := _flood(left[0],back)
		var both := {}
		for k in there:
			if here.has(k): both[k] = true
		if both.size()>best.size(): best = both
		left = left.filter(func(k): return not both.has(k))
	return best

func _flood(from:String, edges:Dictionary) -> Dictionary:
	var seen := {from:true}
	var stack := [from]
	while stack.size():
		for k in edges.get(stack.pop_back(),[]):
			if seen.has(k): continue
			seen[k] = true
			stack.append(k)
	return seen

func _test(ok:bool, label:String):
	print("PASS " if ok else "FAIL ",label)
	if not ok: errors += 1

func _report(loop:Dictionary):
	var inside := {}
	for k in loop: inside[states[k].line] = true
	for i in lines.size():
		var exits := {}
		var slow := INF
		var fast := 0.0
		for k in states:
			if states[k].line!=i: continue
			var speed:float = states[k].velocity.length()
			slow = minf(slow,speed)
			fast = maxf(fast,speed)
			for to in links[k]: exits[lines[states[to].line].name] = true
		var status := "never finished" if fast==0 else "%2.0f–%2.0f m/s, leads to %d: %s" % [slow,fast,exits.size(),", ".join(exits.keys().slice(0,5))]
		print("%s %-34s %s" % ["  loop" if inside.has(i) else "  ----",lines[i].name,status])
	var dead := 0
	for k in states: dead += int(links[k].is_empty())
	print("Dead ends: %d of %d states" % [dead,states.size()])
	print("Failed hand-offs: ",fails.size())
	for where in fails:
		var f:Dictionary = fails[where]
		var who:String = lines[states[f.from].line].name if f.from!="start" else "standing start"
		print("    %s → %s %s %s at %s" % [who,lines[f.line].name,f.why,"on the way" if f.early else "on the run",f.at.round()])
	_test(inside.size()>=lines.size()*0.9,"%d of %d runs belong to endless routes" % [inside.size(),lines.size()])
	var cover := _cover(loop)
	# A launcher in the way throws a slide off its line.
	var caught := 0
	for at in scene.pads+scene.strikers.map(func(s): return s[0]):
		var hits := 0
		var all := _loop_trails(loop)
		for trail in all: hits += int(trail.any(func(step): return step[0].distance_to(at+Vector3.UP*0.5)<3))
		if hits: print("Launcher at %s catches %d of %d links" % [at.round(),hits,all.size()])
		caught += hits
	_test(caught<=_loop_trails(loop).size()*0.02,"launchers stay out of the way, %d links caught" % caught)
	# Wide parks still have empty wedges between the long runs: 68-77% when measured.
	# Raise this once something fills them.
	_test(cover>(0.8 if scene.grounds.wide()<1.2 else 0.65),"endless routes pass within %d m of %.0f%% of the park" % [NEAR,cover*100])

func _loop_trails(loop:Dictionary) -> Array:
	var out := []
	for name in trails:
		var ends:PackedStringArray = name.split(">")
		if loop.has(ends[0]) and loop.has(ends[1]): out.append(trails[name])
	return out

func _cover(loop:Dictionary) -> float:
	var hit := {}
	for trail in _loop_trails(loop):
		for step in trail:
			for x in range(-2,3):
				for z in range(-2,3):
					var cell := Vector2i(floori(step[0].x/CELL)+x,floori(step[0].z/CELL)+z)
					if (Vector2(cell)*CELL+Vector2.ONE*CELL/2).distance_to(_flat(step[0]))<=NEAR: hit[cell] = true
	var all := 0
	var got := 0
	var wide := ceili(scene.grounds.radius/CELL)
	for x in range(-wide,wide):
		for z in range(-wide,wide):
			if (Vector2(x,z)*CELL+Vector2.ONE*CELL/2).length()>scene.grounds.radius-12: continue
			all += 1
			got += int(hit.has(Vector2i(x,z)))
	return float(got)/all

# Ride on and on through the network, always heading for a run not yet seen,
# and back out of choices that lead nowhere. Then ride the whole route again in
# one go, since that is what the result claims.
func _tour(loop:Dictionary) -> Dictionary:
	var out := {"trail":[],"names":[]}
	if loop.size()<2:
		_test(false,"no endless route to tour")
		return out
	var goal := {}
	for k in loop: goal[states[k].line] = true
	var rider:Dictionary = pool[0]
	var from:Dictionary = states[loop.keys()[0]]
	_place(rider,from.at,from.velocity)
	var stack := [_stop(rider,from.key,{},goal)]
	var best := []
	var most := 0
	var ticks := 0
	while ticks<SEARCH_SECONDS*60 and stack.size():
		var stop:Dictionary = stack[-1]
		if stop.plans.is_empty():
			stack.pop_back()
			continue
		var plan:Dictionary = stop.plans.pop_front()
		_resume(rider,stop.keep)
		var path := PackedVector3Array(plan.link)
		path.append_array(lines[plan.line].points.slice(plan.gate))
		var end := ""
		while end=="":
			end = _ride(rider,path)
			ticks += 1
			await physics_frame
		# Barely making it is no route to recommend, and may fail the second time.
		if end!="done" or rider.lowest<FLOW+SPARE or not states.values().any(func(state): return state.line==plan.line): continue
		var seen:Dictionary = stop.seen.duplicate()
		seen[plan.line] = true
		var next := _stop(rider,_nearest(plan.line,rider.p.velocity),seen,goal)
		next.path = path
		next.line = plan.line
		next.time = stop.time+rider.ticks/60.0
		if next.time>TOUR_SECONDS: continue
		stack.append(next)
		var count := seen.keys().filter(func(i): return goal.has(i)).size()
		if count>most and next.plans.size():
			most = count
			best = stack.slice(1)
			if count==goal.size(): break
	print("Longest ride found: %d of %d runs in %.0f s. Riding it again in one go." % [most,goal.size(),best[-1].time if best else 0.0])
	_place(rider,from.at,from.velocity)
	var slow := 0
	var total := 0.0
	var broke := ""
	var rode := {}
	ticks = 0
	for stop in best:
		_resume(rider,_carry(rider))
		var end := ""
		while end=="":
			end = _ride(rider,stop.path)
			ticks += 1
			var speed := Vector2(rider.p.velocity.x,rider.p.velocity.z).length()
			total += speed
			slow += int(speed<FLOW)
			await physics_frame
		out.trail.append_array(rider.trail)
		out.names.append(lines[stop.line].name)
		if end!="done":
			broke = ". Broke: %s %s at %s" % [lines[stop.line].name,end,rider.p.position.round()]
			break
		if goal.has(stop.line): rode[stop.line] = true
	_test(broke=="" and rode.size()>=goal.size()*0.9,"one unbroken ride: %d of %d runs, %.0f s, average %.0f m/s, %.1f%% of it slow%s" % [rode.size(),goal.size(),ticks/60.0,total/maxi(1,ticks),100.0*slow/maxi(1,ticks),broke])
	print("Tour: "," → ".join(out.names))
	return out

# A place in the tour to come back to, with the ways on from it, best first.
func _stop(r:Dictionary, key:String, seen:Dictionary, goal:Dictionary) -> Dictionary:
	var keep := _carry(r)
	var plans := _plans(r.p.position,r.p.velocity*Vector3(1,0,1),states[key].line)
	var far := _steps(key,seen,goal,plans)
	plans.sort_custom(func(a,b): return far[a.line]<far[b.line])
	return {"keep":keep,"plans":plans,"seen":seen,"time":0.0}

func _carry(r:Dictionary) -> Dictionary:
	var keep := {}
	for name in KEEP: keep[name] = r.p.get(name)
	return keep

# Set off with this position and speed. The body also remembers the floor it
# last touched, so touch it afresh, or a rewound rider drifts from one that
# rode here.
func _resume(r:Dictionary, keep:Dictionary):
	for i in 2:
		r.p.position = keep.position
		r.p.velocity = Vector3.DOWN
		r.p.move_and_slide()
	for name in KEEP: r.p.set(name,keep[name])
	_rest(r)

func _rest(r:Dictionary):
	r.next = 0
	r.ticks = 0
	r.slow = 0
	r.lowest = INF
	r.trail = []

func _nearest(line:int, velocity:Vector3) -> String:
	var best := _key(line,velocity)
	var gap := INF
	for k in states:
		var miss:float = absf(states[k].velocity.length()-velocity.length())
		if states[k].line==line and miss<gap:
			gap = miss
			best = k
	return best

# For each choice, how many runs until one not yet seen. 99 leads nowhere new.
func _steps(from:String, seen:Dictionary, goal:Dictionary, plans:Array) -> Dictionary:
	var out := {}
	for plan in plans:
		out[plan.line] = 99
		var starts:Array = links[from].filter(func(k): return states[k].line==plan.line)
		if starts.is_empty(): starts = states.keys().filter(func(k): return states[k].line==plan.line)
		var depth := {}
		var row := []
		for k in starts:
			depth[k] = 1
			row.append(k)
		while row.size():
			var k:String = row.pop_front()
			if goal.has(states[k].line) and not seen.has(states[k].line):
				out[plan.line] = depth[k]
				break
			for to in links[k]:
				if depth.has(to): continue
				depth[to] = depth[k]+1
				row.append(to)
	return out

func _draw(loop:Dictionary, tour:Dictionary):
	var folder := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): folder = arg.trim_prefix("--out=")
	if folder=="": return
	var wide := ceili(scene.grounds.radius)
	var image := Image.create(wide*4,wide*4,false,Image.FORMAT_RGB8)
	for y in wide*2:
		for x in wide*2:
			var p := Vector3(x-wide+0.5,0,y-wide+0.5)
			if p.length()>wide: continue
			var h := scene.ground_height(p)
			image.fill_rect(Rect2i(x*2,y*2,2,2),Color(0.13,0.15,0.2).lerp(Color(0.62,0.62,0.68),h/40.0) if h>0.02 else Color(0.09,0.1,0.14))
	for trail in trails.values(): _plot(image,trail,1,Color(0.4,0.4,0.45))
	for trail in _loop_trails(loop): _plot(image,trail,2)
	image.save_png(folder+"/flow.png")
	print("Saved ",folder,"/flow.png")
	var ride := image.duplicate()
	ride.adjust_bcs(0.45,1,0.4)
	_plot(ride,tour.trail,3)
	ride.save_png(folder+"/tour.png")

# Red is slow, yellow is 28 m/s, green is 45 and up.
func _plot(image:Image, trail:Array, size:int, flat:=Color.TRANSPARENT):
	for i in trail.size()-1:
		var cuts := ceili(trail[i][0].distance_to(trail[i+1][0])*2)
		if cuts>40: continue
		for j in cuts:
			var p:Vector3 = trail[i][0].lerp(trail[i+1][0],float(j)/cuts)
			var hue := clampf((trail[i][1]-FLOW)/32.0,0,1)*0.36
			image.fill_rect(Rect2i(int(p.x*2)+image.get_width()/2-size/2,int(p.z*2)+image.get_height()/2-size/2,size,size),flat if flat.a>0 else Color.from_hsv(hue,0.85,1))
