extends SceneTree

# Contact sheet of the turning prizes: a row for each model, eight angles across.
# Run with a display:
# --script tests/prize_preview.gd -- <output.png>
const Stage = preload("res://ui/prize_stage.gd")
const CELL := 240

func _initialize():
	_capture.call_deferred()

func _capture():
	var stage := Stage.new()
	root.add_child(stage)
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
