extends SceneTree

# Contact sheet of the chest opening: a row for each rarity, a column for each moment.
# Run with a display:
# --resolution 1280x810 --script tests/chest_preview.gd -- <output.png> [item code for each rarity]
const UI = preload("res://ui/interface.gd")
const Show = preload("res://ui/chest_show.gd")
const Build = preload("res://combat/build.gd")
const Grounds = preload("res://arena/grounds.gd")
const CELL := Vector2i(640,405)
const ITEMS := [0,7,9,1] # one for each rarity
var profile = preload("res://progression.gd").new()
var mode := "playing"
var players := {1:{}}
var me := 1
var choices := []
var chest_reveal := {}
var combat = null
var kind := "solo"
var steam := {"active":false}
var ui

func _initialize():
	_capture.call_deferred()

func _capture():
	RenderingServer.set_default_clear_color(Color("7fa65a"))
	chest_reveal = Build.item_info(ITEMS[0]) # Start on the chest, not the HUD.
	ui = UI.new()
	root.add_child(ui)
	ui.setup(self)
	for i in 10: await process_frame
	var sheet:Image
	var codes := OS.get_cmdline_user_args().slice(1)
	for rarity in 4:
		chest_reveal = Build.item_info(int(codes[rarity]) if codes else ITEMS[rarity])
		if codes: chest_reveal.rarity = rarity
		assert(chest_reveal.rarity==rarity)
		chest_reveal.merge({"count":1+rarity%2,"chest_kind":Grounds.STATION_RELIC if rarity==3 else Grounds.STATION_CHEST})
		if rarity==2:
			chest_reveal.bonus = Build.item_info(19)
			chest_reveal.bonus.count = 2
		ui.arm_chest_reveal()
		var open := Show.opens_at(rarity)
		var done := Show.settles_at(rarity)
		var moments := [0.1,open-Show.KNOCK+0.12,open+0.1,lerpf(open,done,0.6),done+0.4,done+2.0]
		if sheet==null: sheet = Image.create(CELL.x*moments.size(),CELL.y*4,false,Image.FORMAT_RGBA8)
		for i in moments.size():
			for settle in 3:
				ui.chest_anim = moments[i]
				await process_frame
			await RenderingServer.frame_post_draw
			var shot := root.get_texture().get_image()
			if rarity==2 and i==5:
				shot.save_png(OS.get_cmdline_user_args()[0].get_basename()+"-bonus.png")
			shot.convert(Image.FORMAT_RGBA8)
			shot.resize(CELL.x,CELL.y,Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(shot,Rect2i(Vector2i.ZERO,CELL),Vector2i(i,rarity)*CELL)
	sheet.save_png(OS.get_cmdline_user_args()[0])
	print("PASS drew 4 rarities")
	await ui.audio.finish_playback()
	quit()
