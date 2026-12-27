extends SceneTree

# Contact sheet of the turning prizes: a row for each model, eight angles across.
# Run with a display:
# --script tests/prize_preview.gd -- <output.png>
# With --icons in place of the output it redraws ui/mobile/icons/items from the models. Do that after
# tools/build_items.py, reimporting before and after.
const Stage = preload("res://ui/prize_stage.gd")
const CELL := 240

func _initialize():
	_capture.call_deferred()

func _capture():
	var stage := Stage.new()
	root.add_child(stage)
	if OS.get_cmdline_user_args()[0]=="--icons": return await _icons(stage)
	var sheet := Image.create(CELL*8,CELL*Stage.MODELS.size(),false,Image.FORMAT_RGBA8)
	sheet.fill(Color("4a3a5c"))
	var row := 0
	for id in Stage.MODELS:
		stage.arm(id)
		assert(stage.turn.mesh!=null)
		for i in 8:
			stage.play(0,CELL)
			stage.turn.rotation.y = Stage.START+TAU*i/8
			await process_frame
			await RenderingServer.frame_post_draw
			var shot := stage.get_texture().get_image()
			shot.convert(Image.FORMAT_RGBA8)
			sheet.blend_rect(shot,Rect2i(0,0,CELL,CELL),Vector2i(i,row)*CELL)
		row += 1
	sheet.save_png(OS.get_cmdline_user_args()[0])
	print("PASS drew %d prizes" % row)
	quit()

# One picture each, as the item first faces you, cropped to fill the square.
func _icons(stage):
	const SIDE := 128
	const EDGE := 4
	for id in Stage.MODELS:
		stage.arm(id)
		stage.play(0,1024)
		stage.turn.rotation.y = Stage.START
		stage.still.scale = Vector3.ONE
		await process_frame
		await RenderingServer.frame_post_draw
		var shot:Image = stage.get_texture().get_image()
		shot.convert(Image.FORMAT_RGBA8)
		var used := shot.get_used_rect()
		var side := maxi(used.size.x,used.size.y)
		var square := Image.create(side,side,false,Image.FORMAT_RGBA8)
		square.blit_rect(shot,used,(Vector2i(side,side)-used.size)/2)
		square.resize(SIDE-EDGE*2,SIDE-EDGE*2,Image.INTERPOLATE_LANCZOS)
		var icon := Image.create(SIDE,SIDE,false,Image.FORMAT_RGBA8)
		icon.blit_rect(square,Rect2i(0,0,SIDE,SIDE),Vector2i(EDGE,EDGE))
		icon.save_png("res://ui/mobile/icons/items/%s.png" % id)
	print("PASS drew %d icons" % Stage.MODELS.size())
	quit()
