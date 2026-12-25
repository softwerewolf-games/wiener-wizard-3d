extends SceneTree

# Pictures of the park at the game's own resolution, one PNG a view. Needs a display:
# godot --path . --script res://tests/park_preview.gd -- [folder] [seed] [view,view]
# The default folder is ../artifacts/park. Prints draw calls and primitives for each.
const Park := preload("res://arena/park.gd")
const Prizes := preload("res://arena/prizes.gd")
const Grounds := Park.Grounds
const UP := Vector3.UP

# The parts of a session that prizes.gd reads.
class Session extends Node3D:
	var park
	var players := {}
	var combat = null

var views := {}

func _initialize(): call_deferred("_run")

func _run():
	var args := OS.get_cmdline_user_args()
	var folder := args[0] if args.size()>0 else ProjectSettings.globalize_path("res://").path_join("../artifacts/park")
	DirAccess.make_dir_recursive_absolute(folder)
	var only := args[2].split(",") if args.size()>2 else PackedStringArray()
	root.size = Vector2i(1280,720)
	var park := Park.new()
	root.add_child(park)
	if args.size()>1: park.rebuild(int(args[1]))
	var session := Session.new()
	session.park = park
	root.add_child(session)
	var prizes := Prizes.new()
	session.add_child(prizes)
	prizes.setup(session)
	_list(park)
	var cam := Camera3D.new()
	cam.near = 0.1
	root.add_child(cam)
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_NEAREST
	root.scaling_3d_scale = 0.5
	for view in views:
		if only.size() and not view in only: continue
		cam.position = views[view][0]
		cam.position.y = maxf(cam.position.y,park.ground_height(cam.position)+1.5)
		cam.look_at(views[view][1])
		cam.fov = views[view][2]
		for i in 3: await process_frame
		await RenderingServer.frame_post_draw
		var err := root.get_texture().get_image().save_png(folder.path_join(view+".png"))
		print(view," draws ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," primitives ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		if err!=OK:
			quit(1)
			return
	quit()

func _add(label:String, from:Vector3, to:Vector3, fov := 68.0):
	views[label] = [from,to,fov]

func _list(park):
	var grounds:Grounds = park.grounds
	_add("overview",Vector3(0,210,250),Vector3(0,0,20),60)
	_add("plaza",Vector3(4,3.4,22),Vector3(-6,4,-20))
	_add("plaza_rim",Vector3(20,3,22),Vector3(26,0,28))
	for i in 4:
		var frame:Transform3D = grounds.stand_transform(i)
		var top:float = Grounds.TOPS[i]
		_add("stand%d" % i,frame*Vector3(16,4,75),frame*Vector3(0,top*0.7,0))
		_add("top%d" % i,frame*Vector3(9,top+4,27),frame*Vector3(-3,top+4,-8),75)
	var ring := func(angle:float, radius:float, high:float) -> Vector3: return Vector3(sin(angle)*radius,high,cos(angle)*radius)
	_add("ring",ring.call(2.0,224,4),ring.call(2.3,232,5))
	_add("fence",ring.call(4.0,241,3.4),ring.call(4.05,250,2.5))
	_add("jump",grounds.jump_frames[0]*Vector3(6,4,9),grounds.jump_frames[0]*Vector3(0,2,-10))
	var seen := {}
	for st in grounds.stations:
		if seen.has(st.kind): continue
		seen[st.kind] = true
		var frame := Transform3D(Basis(UP,st.yaw),st.pos)
		_add("station%d" % st.kind,frame*Vector3(2.5,3,7.5),frame*Vector3(0,2.4,0))
	var striker:Vector3 = grounds.strikers[0][0]
	var aim:Vector3 = (grounds.strikers[0][3]-striker)*Vector3(1,0,1)
	_add("striker",striker+aim.normalized().rotated(UP,0.45)*13+UP*4,striker+UP*6,75)
	_add("pad",park.pads[0]+Vector3(3,3,5),park.pads[0])
	# The first of each kind of scattered model.
	var stalls := 0
	for node in park.scenery.get_children():
		var label := str(node.name).split("-")[0].to_lower()
		if label.begins_with("stall"):
			_add("stall%d" % stalls,node.transform*Vector3(1.5,3.2,8.5),node.transform*Vector3(0,3.2,0))
			stalls += 1
		elif "-" in str(node.name) and not views.has(label):
			var at:Transform3D = node.multimesh.get_instance_transform(0).orthonormalized()
			var back := 9.0 if label.begins_with("trees") else 4.5
			_add(label,at*Vector3(-back*0.4,2.6,back),at*Vector3(0,back*0.3,0))
	var wheel:Transform3D = park.scenery.wheel.global_transform
	var cabin:Vector3 = park.scenery.cabins.get_instance_transform(8).origin
	_add("cabin",wheel*(cabin+Vector3(5,-1,9)),wheel*(cabin-UP*2))
	var car:Transform3D = park.scenery.cars.get_instance_transform(2)
	_add("car",car*Vector3(5,3,-6),car.origin)
