extends SceneTree

# Contact sheet of every spell prop. Run with a display:
# --resolution 1600x1400 --script tests/prop_preview.gd -- <output.png>
const Props = preload("res://combat/props/props.gd")
const COLUMNS := 8

func _initialize():
	_capture.call_deferred()

func _capture():
	var out:String = OS.get_cmdline_user_args()[0]
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("a8906f")
	world.add_child(env)
	var props := Props.new()
	world.add_child(props)
	var kinds:Array = props.batches.keys()
	var rows := ceili(kinds.size()/float(COLUMNS))
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = rows*1.7
	cam.position = Vector3((COLUMNS-1)*0.95,-(rows-1)*0.85,20)
	for i in kinds.size():
		var at := Vector3(i%COLUMNS*1.9,-(i/COLUMNS)*1.7,0)
		props.put(kinds[i],at,Basis(Vector3.RIGHT,0.35)*Basis(Vector3.UP,-0.5))
		var label := Label3D.new()
		label.text = kinds[i]
		label.position = at+Vector3(0,-0.75,1)
		label.pixel_size = 0.006
		world.add_child(label)
	props.finish()
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	print("PASS drew ",kinds.size()," props")
	quit()
