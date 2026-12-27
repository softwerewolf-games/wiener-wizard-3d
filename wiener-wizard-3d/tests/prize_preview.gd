extends SceneTree

# Contact sheet of the turning prizes: a row for each model, eight angles across.
# Run with a display:
# --script tests/prize_preview.gd -- <output.png>
# With --icons in place of the output it redraws ui/mobile/icons/items from the models. Do that after
# tools/build_items.py, reimporting before and after. --spells does the same for the spells, straight from
# where tools/build_spells.py leaves them, and --perks for the power-ups, prizes and menu icons of
# tools/build_perks.py.
const Stage = preload("res://ui/prize_stage.gd")
const Book = preload("res://combat/spellbook.gd")
const CELL := 240
# The menu icons that are not named after their model, with their sizes.
const MENU := {
	"ui/heat_pepper": ["icons/ui/heat-pepper-m1",128],
	"ui/token": ["icons/ui/power-up-token",256],
	"ui/admission": ["characters/ticket",96],
}

func _initialize():
	_capture.call_deferred()

func _capture():
	var stage := Stage.new()
	root.add_child(stage)
	match OS.get_cmdline_user_args()[0]:
		"--icons": return await _icons(stage,Stage.MODELS.keys().map(func(id): return "items/"+id))
		"--spells": return await _icons(stage,Book.SPELLS.map(func(entry): return "spells/"+entry.id))
		"--perks":
			var ids := MENU.keys()
			for folder in ["perks","prizes"]:
				for file in DirAccess.get_files_at("res://ui/mobile/icons/"+folder):
					if file.ends_with(".png"): ids.append(folder+"/"+file.get_basename())
			return await _icons(stage,ids)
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

# One picture each, as the item first faces you, cropped to fill the square. Ids are folder/name.
func _icons(stage,ids:Array):
	const EDGE := 4
	for id in ids:
		var entry:Array = MENU.get(id,["icons/"+id,128])
		var full:int = entry[1]
		if id.begins_with("items/"): stage.arm(id.trim_prefix("items/"))
		else:
			var file := GLTFDocument.new()
			var state := GLTFState.new()
			assert(file.append_from_file(ProjectSettings.globalize_path("res://../artifacts/%s.glb" % id),state)==OK)
			stage.shown = id
			stage.put(file.generate_scene(state))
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
		square.resize(full-EDGE*2,full-EDGE*2,Image.INTERPOLATE_LANCZOS)
		var icon := Image.create(full,full,false,Image.FORMAT_RGBA8)
		icon.blit_rect(square,Rect2i(0,0,full,full),Vector2i(EDGE,EDGE))
		icon.save_png("res://ui/mobile/%s.png" % entry[0])
	print("PASS drew %d icons" % ids.size())
	quit()
