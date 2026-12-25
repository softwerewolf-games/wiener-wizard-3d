extends SceneTree

# Pictures of the wizards made by tools/build_roster.py. Needs a display:
# godot --path . --script res://tests/roster_preview.gd -- --out=<folder>
# Writes sheet-N.png (front, back and slide), bounce.png (hat and bun through a run), hats.png (swapped hats)
# and scale.png (in-game sizes beside the first five).
# Add --only=corndog,old_dog to draw fewer, --portraits for one large picture each, --motion for run, slide and jump frames.
const Rig = preload("res://actors/rig.gd")
const DT := 1.0/60
const RUN := Vector3(0,0,-11.5)
const CELL := 300
const ROSTER = preload("res://tests/roster.gd").ROSTER
# velocity, grounded, sliding, camera yaw
const POSES = [
	[Vector3.ZERO,true,false,200],
	[Vector3.ZERO,true,false,0],
	[RUN,true,false,152],
	[RUN,true,true,215],
	[RUN,true,true,90],
]

var _view: SubViewport
var _cam: Camera3D
var _out := "res://../artifacts/roster"

func _initialize(): call_deferred("_run")

func _run():
	var names: Array = ROSTER
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--out="): _out = arg.trim_prefix("--out=")
		if arg.begins_with("--only="): names = Array(arg.trim_prefix("--only=").split(","))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	_stage()
	if "--portraits" in args:
		for slug in names: await _portrait(slug)
		quit()
		return
	if "--motion" in args:
		for slug in names: await _motion(slug)
		quit()
		return
	const PER := 4
	for page in ceili(names.size()/float(PER)):
		var shown := names.slice(page*PER,page*PER+PER)
		var sheet := _blank(POSES.size(),shown.size())
		for y in shown.size():
			for x in POSES.size():
				var pose: Array = POSES[x]
				var dog := _dog(shown[y])
				_pose(dog,pose,40)
				_shoot_from(pose[3],1.0,shown[y])
				await _shot(sheet,x,y)
				dog.free()
		_save(sheet,"sheet-%d" % (page+1))
	if names.size()==ROSTER.size():
		await _bounce(["corndog","barbie_q","top_dog"])
		await _hats()
		await _scale()
	quit()

func _dog(slug: String) -> Node3D:
	var dog: Node3D = load("res://actors/dogs/%s_rigged.glb" % slug).instantiate()
	for part in dog.find_children("*","MeshInstance3D"):
		var paint: StandardMaterial3D = part.mesh.surface_get_material(0).duplicate()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		part.material_override = paint
	_view.add_child(dog)
	dog.set_meta("rig",Rig.new(dog))
	return dog

func _pose(dog: Node3D, pose: Array, frames: int):
	for f in frames: dog.get_meta("rig").step(DT,0,pose[0],pose[1],pose[2],false)

# The one hat swap: another wizard's Hat mesh on this wizard's Hat node, which already fits the head.
func _wear(dog: Node3D, slug: String):
	var other := _dog(slug)
	var mine: MeshInstance3D = _hat(dog)
	mine.mesh = _hat(other).mesh
	mine.material_override = _hat(other).material_override
	other.free()

func _hat(dog: Node3D) -> MeshInstance3D: return dog.find_children("Hat","MeshInstance3D")[0]

func _bounce(names: Array):
	var sheet := _blank(8,names.size())
	for y in names.size():
		var dog := _dog(names[y])
		_shoot_from(180,1.0)
		_pose(dog,[RUN,true,false],40)
		for x in 8:
			_pose(dog,[RUN,true,false],3)
			await _shot(sheet,x,y)
		dog.free()
	_save(sheet,"bounce")

func _motion(slug: String):
	var sheet := _blank(6,3)
	for y in 3:
		var dog := _dog(slug)
		_shoot_from([150,235,140][y],0.8)
		var pose := [RUN,y<2,y==1]
		_pose(dog,pose,40)
		for x in 6:
			_pose(dog,pose,4)
			await _shot(sheet,x,y)
		dog.free()
	_save(sheet,slug+"-motion")

func _hats():
	const WEARERS = ["corndog","the_brat","foot_long","lil_smokie","raw_dog"]
	const HATS = ["the_michigan","anne_chovie","linksalot","sonoran","top_dog","texas_tommy","danger_dog"]
	var sheet := _blank(HATS.size(),WEARERS.size())
	for y in WEARERS.size():
		for x in HATS.size():
			var dog := _dog(WEARERS[y])
			_wear(dog,HATS[x])
			_pose(dog,POSES[0],30)
			_shoot_from(195,1.0,WEARERS[y])
			await _shot(sheet,x,y)
			dog.free()
	_save(sheet,"hats")

# Dressed by the game's own costume, beside the first five.
func _scale():
	const Costume = preload("res://actors/costume.gd")
	const SHOWN = ["lil_smokie",0,"the_brat",1,"corndog",2,"paul_bunyan",3,"foot_long"]
	_view.size = Vector2i(1800,640)
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.size = 4.2
	_cam.position = Vector3(0,2.4,8)
	_cam.look_at(Vector3(0,1.6,0))
	var shape := CapsuleShape3D.new()
	shape.height = 1.95
	shape.radius = 0.44
	for i in SHOWN.size():
		var dog = Costume.new()
		_view.add_child(dog)
		dog.build(Color.WHITE,shape)
		if SHOWN[i] is int: dog.dress(SHOWN[i])
		else: dog.fit(SHOWN[i])
		for f in 30: dog.animate(DT,PI,false)
		dog.position.x = (i-4)*1.28
	await process_frame
	await RenderingServer.frame_post_draw
	_save(_view.get_texture().get_image(),"scale")

func _portrait(slug: String):
	_view.size = Vector2i(840,660)
	var front := _dog(slug)
	_pose(front,[Vector3.ZERO,true,false],40)
	front.position = Vector3(-0.66,0,0)
	var slide := _dog(slug)
	_pose(slide,[RUN,true,true],40)
	slide.position = Vector3(0.62,0,-0.1)
	_cam.fov = 30
	_cam.position = Vector3(0,1.75,5.2)*(1.3 if slug=="foot_long" else 1.0)
	_cam.look_at(Vector3(0,1.3 if slug=="foot_long" else 0.98,0))
	slide.rotation.y = -0.6
	front.rotation.y = 0.12
	await process_frame
	await RenderingServer.frame_post_draw
	_save(_view.get_texture().get_image(),slug)
	front.free()
	slide.free()

func _stage():
	_view = SubViewport.new()
	_view.size = Vector2i(CELL,CELL)
	_view.msaa_3d = Viewport.MSAA_4X
	_view.own_world_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("7fae72")
	_view.add_child(world)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	ground.mesh.size = Vector2(16,9)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = Color("5d8a55")
	ground.material_override = paint
	_view.add_child(ground)
	_cam = Camera3D.new()
	_view.add_child(_cam)

func _shoot_from(yaw: float, zoom: float, slug := ""):
	var tall := 1.35 if slug=="foot_long" else 1.0
	_cam.fov = 32/zoom
	_cam.position = Vector3(0,1.75*tall,4.7*tall).rotated(Vector3.UP,deg_to_rad(yaw))
	_cam.look_at(Vector3(0,0.98*tall,0))

func _blank(x: int, y: int) -> Image: return Image.create_empty(CELL*x,CELL*y,false,Image.FORMAT_RGBA8)

func _shot(sheet: Image, x: int, y: int):
	await process_frame
	await RenderingServer.frame_post_draw
	var shot := _view.get_texture().get_image()
	shot.convert(Image.FORMAT_RGBA8)
	sheet.blit_rect(shot,Rect2i(0,0,CELL,CELL),Vector2i(x,y)*CELL)

func _save(image: Image, title: String):
	var path := ProjectSettings.globalize_path(_out).path_join(title+".png")
	image.save_png(path)
	print("Saved ",path)
