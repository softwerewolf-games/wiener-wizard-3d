extends SceneTree

# Contact sheet of the familiars, one per row, turning from the front to the back. Needs a display:
# godot --path . --script res://tests/familiar_preview.gd  ->  ../artifacts/familiars.png
const Familiars = preload("res://combat/familiars/familiars.gd")
const CELL := 340
const YAWS := [0,40,90,180,-60]

func _initialize(): call_deferred("_render")

func _render():
	var view := SubViewport.new()
	view.size = Vector2i(CELL,CELL)
	view.msaa_3d = Viewport.MSAA_4X
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("a6a6a6")
	view.add_child(world)
	var cam := Camera3D.new()
	cam.fov = 26
	view.add_child(cam)
	cam.position = Vector3(0,0.24,2.4)
	cam.look_at(Vector3.ZERO)
	var familiars := Familiars.new()
	view.add_child(familiars)
	var spells := Familiars.SCENES.keys()
	var sheet := Image.create_empty(CELL*YAWS.size(),CELL*spells.size(),false,Image.FORMAT_RGBA8)
	for row in spells.size():
		for other in familiars.batches.values(): other.visible_instance_count = 0
		var batch:MultiMesh = familiars.batches[spells[row]]
		batch.visible_instance_count = 1
		for column in YAWS.size():
			batch.set_instance_transform(0,Transform3D(Basis(Vector3.UP,deg_to_rad(YAWS[column])),Vector3.ZERO))
			for i in 2: await process_frame
			await RenderingServer.frame_post_draw
			var shot := view.get_texture().get_image()
			shot.convert(Image.FORMAT_RGBA8)
			sheet.blit_rect(shot,Rect2i(0,0,CELL,CELL),Vector2i(column,row)*CELL)
	var path := ProjectSettings.globalize_path("res://").path_join("../artifacts/familiars.png")
	sheet.save_png(path)
	print("Saved ",path)
	quit()
