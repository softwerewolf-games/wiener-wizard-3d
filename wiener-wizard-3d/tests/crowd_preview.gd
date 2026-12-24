extends SceneTree

# Contact sheet of the crowd, one model per row, turning from the front to the back. Needs a display:
# godot --path . --script res://tests/crowd_preview.gd  ->  ../artifacts/crowd.png
const Models = preload("res://combat/crowd/models.gd")
const CELL := 340
const YAWS := [0,35,90,180,-60]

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
	cam.position = Vector3(0,1.9,5.6)
	cam.look_at(Vector3.UP*0.95)
	var body := MeshInstance3D.new()
	view.add_child(body)
	var sheet := Image.create_empty(CELL*YAWS.size(),CELL*Models.SCENES.size(),false,Image.FORMAT_RGBA8)
	for row in Models.SCENES.size():
		body.mesh = Models.merge(row)
		print(Models.SCENES[row].resource_path.get_file(),": ",body.mesh.surface_get_array_index_len(0)/3," triangles, ",body.mesh.get_aabb())
		for column in YAWS.size():
			body.rotation.y = deg_to_rad(YAWS[column])
			for i in 2: await process_frame
			await RenderingServer.frame_post_draw
			var shot := view.get_texture().get_image()
			shot.convert(Image.FORMAT_RGBA8)
			sheet.blit_rect(shot,Rect2i(0,0,CELL,CELL),Vector2i(column,row)*CELL)
	var path := ProjectSettings.globalize_path("res://").path_join("../artifacts/crowd.png")
	sheet.save_png(path)
	print("Saved ",path)
	quit()
