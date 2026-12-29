extends SceneTree

# Run with --headless --script ui/check.gd. A graphical run with -- --pictures
# also captures each state in the engine's user data directory.
const UI = preload("res://ui/interface.gd")
var profile = preload("res://progression.gd").new()
var mode := "menu"
var players := {}
var order := [1,2,3,4]
var colors := [Color.ORANGE,Color.AQUA,Color.HOT_PINK,Color.VIOLET]
var combat := {"wave":4,"wave_ticks":840,"enemy_count":33,"boss_name":"Bill the Grillmaster • Last Call","boss_ratio":0.67,"kills":1492,"carnage":0.0}
var choices := []
var offer_kind := "level"
var level_timer := 20.0
var chest_reveal := {}
var me := 1
var host := true
var steam := {"active":false, "code":"02G0-0000-00001"}
var party := {}
func refresh_seat(): pass
var endless := false
var elapsed := 126.6
var duration := 1200.0
var heat := 0
var kind := "solo"
var ui
var seen := 0
var chosen := -1
var traded := ""
var level_picks := {}
var pictures := "--pictures" in OS.get_cmdline_user_args()

func slot(id): return id-1
func can_debug_loadout(): return false
func need(level,_actor): return 6+level*2
func rerolls_left(): return 5
func reroll_price(): return 5
func trade(action,_index:=-1): traded = action
func choose(index):
	chosen = index
	choices = []
func dismiss_chest():
	chest_reveal = {}

func resume():
	paused = false

func leave():
	paused = false
	mode = "menu"

func start_run(style, _ip = ""):
	kind = style
	mode = "connecting" if style=="join" else "playing"

func _initialize():
	for id in order:
		players[id] = {"hp":84.0 if id!=3 else 0.0,"max_hp":130.0,"haste":1.0,"level":13,"xp":25,
			"revive":0.4,"build":{"held":[Vector2i(0,1)],"aimed":[0,-1],"tickets":42,"loot":[],"stats":{},"tomes":{"ranks":{}}}}
	call_deferred("_exercise")

func _frame(state, buttons):
	await process_frame
	await process_frame
	assert(ui.page==state)
	assert(ui.board.paper==(UI.Board.PLUM if ui.dark else Color("fbf8f3")))
	if not ui.dark:
		assert(ui.board.background==Color("f0e9df") and ui.board.edge==Color("a69c8f"))
		var light := Color(ui.board.paper).srgb_to_linear().get_luminance()
		for label in [ui.board.ink,ui.board.muted,ui.board.accent]:
			assert((light+0.05)/(Color(label).srgb_to_linear().get_luminance()+0.05)>=4.5)
	assert(ui.board.actions.size()==buttons,"%s expected %d buttons, got %d" % [state,buttons,ui.board.actions.size()])
	for button in ui.board.actions:
		assert(Rect2(Vector2.ZERO,ui.board.size).encloses(button.rect))
	seen += 1
	if pictures:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://%02d-%s.png" % [seen,state])

func _press(key):
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = key
	ui._input(event)

func _pad(button):
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	ui._input(event)

func _mouse(point:Vector2,down:bool):
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.pressed = down
	ui._input(event)

func _hover_icon(offset:Vector2,expected:String):
	var motion := InputEventMouseMotion.new()
	motion.position = (ui.board.size/2+offset)*ui.board.scale
	root.push_input(motion,true)
	await process_frame
	await process_frame
	assert(ui.board.hover_name==expected,"Expected '%s', got '%s'"%[expected,ui.board.hover_name])
	if pictures and expected:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://hover-%s-%s.png"%[ui.page,expected])

func _check_icon(id: String, side := 128):
	var path := "res://ui/mobile/icons/" + id + ".png"
	var icon := Image.new()
	assert(icon.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK, path)
	assert(icon.get_size() == Vector2i(side, side), path)
	# The old text placeholders filled the entire square.
	assert(icon.detect_alpha() != Image.ALPHA_NONE and icon.get_used_rect().has_area(), path)

func _check_audio():
	var a = ui.audio
	var A = UI.Arcade
	# A layer of another length would drift out of time.
	assert(a.band.stream.stream_count==4)
	for part in A.LAYERS: assert(part.loop and is_equal_approx(part.get_length(),A.LAYERS[0].get_length()))
	var all:int = A.CARNIVAL|A.BASS|A.DRUMS|A.GUITAR
	# Deal a steady share of the arriving enemies for a while.
	var fight := func(share:float) -> int:
		var mix := 0
		for i in 1800: mix = a.layers(true,true,a.seen+share/60,1.0/60)
		return mix
	assert(fight.call(0.05)==A.CARNIVAL)
	assert(fight.call(0.3)==A.CARNIVAL|A.BASS)
	assert(fight.call(0.6)==all-A.GUITAR)
	assert(fight.call(0.75)==all-A.GUITAR)
	assert(fight.call(1.0)==all)
	assert(fight.call(0.7)==all) # Easing off a little keeps the guitars.
	# Pauses and chests hold the band, whatever the rest of the squad does meanwhile.
	var held:float = a.pace
	assert(a.layers(true,false,a.seen+50,30.0)==all and a.pace==held)
	assert(a.layers(true,true,a.seen,1.0/60)==all and a.pace<=held)
	assert(a.layers(false,false,a.seen,0.1)==A.CARNIVAL)
	assert(a.layers(true,true,a.seen,0.1)==A.CARNIVAL) # A new run starts quiet.
	a.blend(all,10.0)
	assert(a.gains==[1.0,1.0,1.0,1.0] and a.band.stream.get_sync_stream_volume(3)==0.0)
	a.blend(A.CARNIVAL,A.FADE_OUT/2)
	assert(a.gains[0]==1.0 and is_equal_approx(a.gains[3],0.5))
	a.set_music(1.0)
	for i in 4: ui._activate("music")
	assert(a.music==0.0 and a.band.volume_db<=-80.0 and A.label(a.music)=="Off")
	ui._activate("music")
	assert(a.music==1.0)

func _check_number_scale():
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(3,2,5)
	cam.rotation = Vector3(-0.2,0.7,0)
	var height := 810.0
	for fov in [68.0,84.0]:
		cam.fov = fov
		var ahead := func(depth): return cam.to_global(Vector3(depth*0.3,0,-depth))
		var near:float = UI.Board.number_zoom(cam,ahead.call(10),height)
		var far:float = UI.Board.number_zoom(cam,ahead.call(40),height)
		assert(is_equal_approx(near,far*4),"numbers shrink in step with distance")
		# The text covers the same pixels as an object of its height at the enemy.
		var foot:Vector3 = ahead.call(20)
		var tall := cam.unproject_position(foot).distance_to(cam.unproject_position(foot+cam.global_basis.y*UI.Board.NUMBER_SIZE))
		tall *= height/root.get_visible_rect().size.y
		assert(absf(UI.Board.number_zoom(cam,foot,height)*UI.Board.NUMBER_POINT-tall)<0.01)
		assert(UI.Board.number_zoom(cam,ahead.call(0.5),height)==UI.Board.NUMBER_MAX_ZOOM)
	cam.free()

func _check_display():
	var D = UI.Display
	assert(D.scale_for(D.NATIVE,2160)==1.0)
	assert(D.scale_for(1080,2160)==0.5)
	assert(D.scale_for(1440,1080)==1.0) # Never supersample a small window.
	assert(is_equal_approx(D.scale_for(D.RETRO,1332),1.0/3))
	assert(D.sizes_for(Vector2i(1920,1100)).slice(-2)==[Vector2i(1920,1080),D.MAXIMIZED])
	assert(D.sizes_for(Vector2i(800,600))==[D.MAXIMIZED])
	var display = ui.display
	assert(not display.persistent and display.render==D.NATIVE)
	# The view follows the window, so a maximized window renders every pixel.
	for size in [Vector2i(1920,1080),Vector2i(1280,720)]:
		root.size = size
		assert(display.render_size()==size)
	ui._activate("render") # 1440p
	assert(root.scaling_3d_scale==1.0)
	ui._activate("render")
	ui._activate("render") # 720p
	root.size = Vector2i(1920,1080)
	assert(display.render_size()==Vector2i(1280,720))
	ui._activate("render")
	assert(root.scaling_3d_scale==0.5 and root.scaling_3d_mode==Viewport.SCALING_3D_MODE_NEAREST)
	ui._activate("render")
	assert(display.render==D.NATIVE and root.scaling_3d_scale==1.0)
	root.size = Vector2i(1280,720)

func _exercise():
	# The results card uses the same atlas as the small roster buttons.
	var portraits = UI.Board.PORTRAITS
	var columns := UI.Board.PORTRAIT_COLUMNS
	var cell := Vector2i(360,408)
	assert(portraits.get_size()==Vector2(cell*Vector2i(columns,ceili(float(profile.HEROES.size())/columns))))
	if pictures:
		var sheet:Image = portraits.get_image()
		assert(sheet.has_mipmaps())
		for i in profile.HEROES.size():
			var at := Vector2i(i%columns,floori(float(i)/columns))*cell
			var bounds := sheet.get_region(Rect2i(at,cell)).get_used_rect()
			assert(bounds.size.y>cell.y*0.6 and Rect2i(Vector2i.ONE,cell-Vector2i(2,2)).encloses(bounds))
	# Facing west puts west straight ahead and north to the right.
	var player := Vector3(40,10,50)
	var frame := UI.Board.map_frame(Vector3.FORWARD,Vector2.ZERO,player)
	var here := Vector2(player.x,player.z)
	assert((frame * here).is_zero_approx())
	assert((frame * (here+Vector2.LEFT*UI.Board.MAP_RANGE)).is_equal_approx(Vector2.UP * UI.Board.MAP_RADIUS))
	assert((frame * (here+Vector2.UP*UI.Board.MAP_RANGE)).is_equal_approx(Vector2.RIGHT * UI.Board.MAP_RADIUS))
	var distant := Vector2(180,-240)
	var pip := UI.Board.bell_offset(distant)
	assert(pip.is_equal_approx(distant.normalized()*(UI.Board.MAP_RADIUS-UI.Board.SKULL_RADIUS)))
	assert(UI.Board.bell_offset(Vector2(3,4))==Vector2(3,4))
	# The rotated map samples the same world coordinates as the station icons.
	var uv := UI.Board.map_uv(frame,PackedVector2Array([frame*here,frame*Vector2.ZERO]))
	assert(uv[0].is_equal_approx(Vector2(0.5,0.5)+here/UI.Board.Park.map_width()))
	assert(uv[1].is_equal_approx(Vector2(0.5,0.5)))
	var rim := UI.Board.map_frame(Vector3.RIGHT,Vector2.ZERO,Vector3(240,0,0))
	var lens := UI.Board.map_lens(rim,Vector2.ZERO)
	assert(Geometry2D.is_point_in_polygon(Vector2.ZERO,lens))
	assert(not Geometry2D.is_point_in_polygon(Vector2(20,0),lens))
	for spell in UI.Board.Book.SPELLS:
		_check_icon("spells/" + spell.id)
	for book in UI.Board.Tomes.BOOKS: _check_icon("perks/"+book[2])
	for item in UI.Board.ITEM_ART:
		_check_icon("items/" + item)
	for instant in UI.Board.Tomes.INSTANT:
		_check_icon("perks/" + instant[0].to_snake_case())
	for key in profile.BADGES:
		_check_icon("badges/" + key.to_snake_case(), 224)
	for prize in profile.PRIZES:
		_check_icon(UI.Board.prize_icon(prize[0]))
	root.size = Vector2i(1280,720)
	if "--scene" in OS.get_cmdline_user_args():
		await _scene_check()
		quit()
		return
	ui = UI.new()
	ui.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(ui)
	ui.setup(self)
	await _frame("menu",7)
	ui._activate("settings")
	await _frame("settings",9)
	profile.apply({"water":4})
	profile.hero = 4
	_click_action("debug_menu")
	await _frame("debug_menu",2)
	_press(KEY_ENTER)
	await _frame("reset_unlocks",2)
	assert(ui.board.actions[ui.focus].action=="back")
	_press(KEY_ENTER)
	await _frame("debug_menu",2)
	assert(profile.hero==4 and profile.valid(4,profile.earned_mask()))
	_pad(JOY_BUTTON_A)
	await _frame("reset_unlocks",2)
	_pad(JOY_BUTTON_DPAD_DOWN)
	_pad(JOY_BUTTON_A)
	await _frame("debug_menu",2)
	assert(profile.hero==0 and profile.earned_mask()==0)
	_press(KEY_ESCAPE)
	await _frame("settings",9)
	assert(ui.board.actions[ui.focus].action=="debug_menu")
	_check_display()
	_check_number_scale()
	_check_audio()
	ui._activate("roster")
	await _frame("roster",46)
	assert(ui.board.actions[4].action=="entry4")
	assert(ui.board.actions[5].rect.position.y>ui.board.actions[0].rect.position.y)
	assert(UI._grid_step(10,37,1,true)==15)
	assert(UI._grid_step(34,37,1,true)==36)
	assert(UI._grid_step(36,37,1,true)==37)
	assert(UI._grid_step(36,37,1,false)==0)
	_press(KEY_DOWN)
	assert(ui.focus==5 and ui.preview==5)
	_press(KEY_PAGEDOWN)
	assert(ui.preview==20)
	_press(KEY_PAGEDOWN)
	assert(ui.preview==35)
	await process_frame
	await process_frame
	assert(ui.board.actions[35].rect.has_area() and not ui.board.actions[5].rect.has_area())
	_press(KEY_PAGEUP)
	_press(KEY_PAGEUP)
	assert(ui.preview==5)
	_pad(JOY_BUTTON_DPAD_UP)
	_press(KEY_RIGHT)
	assert(ui.focus==1 and ui.preview==1 and profile.hero==0)
	_press(KEY_RIGHT)
	assert(ui.preview==2)
	_press(KEY_ENTER)
	assert(profile.hero==0 and ui.page=="roster")
	_pad(JOY_BUTTON_DPAD_LEFT)
	_pad(JOY_BUTTON_DPAD_LEFT)
	_pad(JOY_BUTTON_A)
	assert(ui.board.actions[ui.focus].action=="heat0")
	_pad(JOY_BUTTON_DPAD_RIGHT)
	assert(ui.board.actions[ui.focus].action=="heat1")
	_pad(JOY_BUTTON_DPAD_LEFT)
	_pad(JOY_BUTTON_A)
	assert(ui.board.actions[ui.focus].action=="solo")
	_pad(JOY_BUTTON_DPAD_LEFT)
	assert(ui.board.actions[ui.focus].action=="back")
	var previous_dark:bool = ui.dark
	var previous_totals:Dictionary = profile.totals.duplicate()
	root.size = Vector2i(1024,768)
	ui.dark = true
	ui._apply_scheme()
	profile.apply({"kills":1,"wave":6,"fire":327,"stone_shot":500,"tokens":90,"Extra Padding":5,"Stale Crust":2})
	ui._activate("grimoire")
	await _frame("grimoire",13)
	_press(KEY_DOWN)
	assert(ui.board.actions[ui.focus].action=="grimoire")
	_pad(JOY_BUTTON_DPAD_DOWN)
	assert(ui.board.actions[ui.focus].action=="entry0")
	_pad(JOY_BUTTON_DPAD_DOWN)
	assert(ui.board.actions[ui.focus].action=="entry2")
	_press(KEY_RIGHT)
	assert(ui.board.actions[ui.focus].action=="entry3")
	_pad(JOY_BUTTON_A)
	assert(profile.disabled==1<<3)
	_pad(JOY_BUTTON_LEFT_SHOULDER)
	await _frame("grimoire",10)
	assert(ui.leaf==ui.pages-1 and ui.board.actions[7].action=="entry62")
	_press(KEY_PAGEDOWN)
	await _frame("grimoire",13)
	assert(ui.leaf==0)
	_click_action("entry3")
	assert(profile.disabled==0)
	ui._activate("records")
	await _frame("records",5)
	_press(KEY_PAGEUP)
	await _frame("records",5)
	assert(ui.leaf==ui.pages-1)
	ui._activate("counter")
	await _frame("counter",9)
	_press(KEY_DOWN)
	_press(KEY_RIGHT)
	assert(ui.board.actions[ui.focus].action=="entry1")
	_press(KEY_ENTER)
	assert(profile.ranks()[1]==3 and profile.totals.tokens==18)
	_pad(JOY_BUTTON_LEFT_SHOULDER)
	await _frame("counter",4)
	assert(ui.board.actions[1].action=="entry18")
	profile.totals = previous_totals
	ui.dark = previous_dark
	ui._apply_scheme()
	root.size = Vector2i(1280,720)
	ui._activate("back")
	await _frame("menu",7)
	assert(ui.focus==4)
	_press(KEY_UP)
	_press(KEY_UP)
	_press(KEY_ENTER)
	await _frame("coop",3)
	_press(KEY_ENTER)
	await _frame("host",4)
	_press(KEY_ESCAPE)
	await _frame("coop",3)
	_pad(JOY_BUTTON_DPAD_DOWN)
	_pad(JOY_BUTTON_A)
	await _frame("join",37)
	_pad(JOY_BUTTON_DPAD_DOWN)
	_pad(JOY_BUTTON_DPAD_DOWN)
	_pad(JOY_BUTTON_A)
	assert(ui.address.text=="1")
	ui.address.text = "127.0.0.1"
	_pad(JOY_BUTTON_DPAD_UP)
	_pad(JOY_BUTTON_DPAD_UP)
	_pad(JOY_BUTTON_A)
	await _frame("connecting",1)
	_press(KEY_ESCAPE)
	await _frame("menu",7)
	ui.show_message("Check the host address")
	assert(ui.lifetime>0)
	_press(KEY_DOWN)
	_press(KEY_ENTER)
	await _frame("playing",0)
	assert(ui.lifetime==0)
	ui.show_message("Unlocked")
	assert(ui.lifetime==0)
	if pictures:
		# Changing wizard must not change the compact progress panel.
		var corner := Rect2i(0,0,260,100)
		var before := root.get_texture().get_image().get_region(corner)
		var hero:int = profile.hero
		profile.hero = (hero+1)%profile.HEROES.size()
		await process_frame
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().get_region(corner).get_data()==before.get_data())
		profile.hero = hero
	# Stress the HUD with all status effects, a downed ally, boss and full loadout.
	root.size = Vector2i(1024,768)
	players[1].ail = 63
	players[1].build.held = [Vector2i(0,1),Vector2i(1,2),Vector2i(3,1),Vector2i(-1,5),Vector2i(4,1),Vector2i(5,5)]
	players[1].build.aimed = [0,3]
	combat.last_call = true
	ui.pad = true
	await _frame("playing",0)
	assert(ui.board.size.x>=1280 and ui.board.size.y>=810)
	ui.pad = false
	players[1].ail = 0
	players[1].build.aimed = [0,-1]
	combat.last_call = false
	root.size = Vector2i(1280,720)
	for page in preload("res://combat/spellbook.gd").PAGES:
		players[1].build.held = [Vector2i(page.start+page.count-1,3)]
		await _frame("playing",0)
	players[1].build.held = [Vector2i(1,1)]
	elapsed = 4
	combat.boss_name = ""
	await _frame("playing",0)
	# Send input before the first draw, including a press spanning that draw.
	var center := root.get_visible_rect().get_center()
	paused = true
	ui._sync()
	var resume = ui.board.actions[0].rect.get_center()*ui.board.scale
	_mouse(resume,true)
	_mouse(resume,false)
	assert(not paused)
	paused = true
	ui.focus = 0
	_pad(JOY_BUTTON_DPAD_DOWN)
	assert(ui.focus==1)
	await _frame("pause",4)
	_press(KEY_ENTER)
	await _frame("guide",1)
	_press(KEY_ESCAPE)
	paused = false
	var pool = preload("res://combat/build.gd").new().level_choices(null)
	_mouse(center,true)
	choices = pool
	ui.arm_choice_lock()
	_mouse(center,false)
	assert(chosen==-1) # Releasing a held cast must not buy an upgrade.
	_mouse(center,true)
	_mouse(center,false)
	assert(chosen==-1 and ui.pressed==-1)
	_press(KEY_1)
	_press(KEY_SPACE)
	assert(chosen==-1) # Input lock prevents accidental keyboard picks right on level up.
	ui.choice_lock = 0.0
	_press(KEY_SPACE)
	assert(chosen==-1) # Space never confirms a level-up card.
	await _frame("upgrade",4)
	offer_kind = "press"
	var press_kit = UI.Board.Build.new()
	for code in UI.Board.Build.ITEMS.size(): press_kit.loot.append(code)
	choices = press_kit.press_choices()
	ui.arm_choice_lock()
	await _frame("upgrade",choices.size()+1)
	ui.choice_lock = 0.0
	for i in choices.size():
		var slot:Rect2 = ui.board.actions[i].rect
		assert(slot.size.x==slot.size.y and ui.board.action_at(slot.get_center())==i)
	ui.focus = 12-UI.Board.PRESS_COLUMNS
	_pad(JOY_BUTTON_DPAD_DOWN)
	assert(ui.focus==12 and choices[ui.focus].title=="Sharp Cheddar")
	_press(KEY_ENTER)
	assert(chosen==12)
	chosen = -1
	ui.show_press_result("Sharp Cheddar","Free Coffee")
	assert(ui.page=="playing" and ui.lifetime>0 and "+1 Sharp Cheddar" in ui.toast and "−1 Free Coffee" in ui.toast)
	press_kit.loot = [12,12,8]
	choices = press_kit.press_choices()
	ui.arm_choice_lock()
	await _frame("upgrade",choices.size()+1)
	ui.choice_lock = 0.0
	_pad(JOY_BUTTON_B)
	assert(traded=="cancel")
	offer_kind = "level"
	# Every item turns on the card.
	var prize = ui.board.show_chest.prize
	assert(prize.MODELS.keys()==UI.Board.ITEM_ART)
	for id in prize.MODELS:
		prize.arm(id)
		assert(prize.shown==id and prize.turn.mesh.get_surface_count()==1)
		# Sized to fill the view from every side. Seen from above, a tall one can measure a little over.
		var box:AABB = prize.turn.mesh.get_aabb()
		assert(box.get_longest_axis_size()>1.2 and box.get_longest_axis_size()<=2.07)
	assert(prize.still.mesh==null and prize.angle(3)>prize.angle(2) and prize.angle(0)<prize.angle(1))
	prize.arm("")
	# Every rarity opens with the park's own chest. The first press skips to the card, the next takes it.
	choices = []
	var show = ui.board.show_chest
	assert(not show.visible and show.stage.render_target_update_mode!=SubViewport.UPDATE_ALWAYS)
	var length := 0.0
	var thrown := 0
	for rarity in 4:
		chest_reveal = {"kind":"item" if rarity else "relic","code":[1,2,7,17][rarity],"rarity":rarity,"title":"Greasy Chili","description":"Chili blast pools oil.","count":2,"chest_kind":rarity%2}
		if rarity in [0,2]: chest_reveal.bonus = UI.Board.Build.item_info(24)
		ui.arm_chest_reveal()
		await _frame("chest",1)
		assert(show.visible and show.lid.rotation.x==0 and not show.coins.visible and not show.plume.visible)
		# Better prizes take longer to arrive and throw more out.
		var pieces:int = show.coins.multimesh.visible_instance_count+show.scraps.multimesh.visible_instance_count
		assert(ui.board.chest_settled()>length and pieces>thrown)
		length = ui.board.chest_settled()
		thrown = pieces
		ui.choice_lock = 0.0
		_press(KEY_ENTER)
		assert(not chest_reveal.is_empty() and ui.chest_anim>=ui.board.chest_settled())
		await _frame("chest",1)
		assert(prize.shown==["","deep_reservoir","vitality","leech_fang"][rarity])
		assert((prize.render_target_update_mode==SubViewport.UPDATE_ALWAYS)==(rarity>0))
		assert(show.bonus_prize.shown==("storm_sense" if rarity in [0,2] else ""))
		assert((show.bonus_prize.render_target_update_mode==SubViewport.UPDATE_ALWAYS)==(rarity in [0,2]))
		assert(show.lid.rotation.x<-1 and show.scraps.visible and show.plume.visible)
		_press(KEY_ENTER)
		assert(chest_reveal.is_empty())
		await process_frame
		await process_frame
	assert(not show.visible and show.stage.render_target_update_mode==SubViewport.UPDATE_DISABLED)
	assert(prize.render_target_update_mode==SubViewport.UPDATE_DISABLED)
	assert(show.bonus_prize.render_target_update_mode==SubViewport.UPDATE_DISABLED)
	await _frame("playing",0)
	choices = pool
	await _frame("upgrade",4)
	if pictures:
		var overlay := root.get_texture().get_image()
		# Locking input must leave the Take labels unchanged.
		ui.arm_choice_lock()
		ui.board.queue_redraw()
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().get_data()==overlay.get_data())
		ui.choice_lock = 0.0
		# The scene must show through both gaps between the three cards.
		ui.board.hide()
		await RenderingServer.frame_post_draw
		var gameplay := root.get_texture().get_image()
		ui.board.show()
		# Keep the space between tickets and reroll clear.
		var scale:Vector2 = Vector2(overlay.get_size())/ui.board.size
		var reroll:Rect2 = ui.board.actions.back().rect
		var gap_area := Rect2i((reroll.position-Vector2(230,0))*scale,Vector2(220,reroll.size.y)*scale)
		assert(overlay.get_region(gap_area).get_data()==gameplay.get_region(gap_area).get_data())
		for i in 2:
			var left:Rect2 = ui.board.actions[i].rect
			var right:Rect2 = ui.board.actions[i+1].rect
			var gap := Vector2((left.end.x+right.position.x)/2,left.get_center().y)
			var pixel := Vector2i(gap*scale)
			assert(overlay.get_pixelv(pixel)==gameplay.get_pixelv(pixel))
	# Exercise the signature art, both school badges and a full dark loadout.
	var full = UI.Board.Build.new()
	full.held = [Vector2i(0,5),Vector2i(1,5),Vector2i(2,3),Vector2i(3,5),Vector2i(4,5),Vector2i(5,5)]
	full.loot = range(10)
	full.tomes.ranks = {0:3,1:3,2:2,3:4}
	var saved = players[1].build
	players[1].build = full
	choices = full.level_choices(null)
	assert(choices[0].kind=="fusion")
	var dark:bool = ui.dark
	ui.dark = true
	ui._apply_scheme()
	await _frame("upgrade",4)
	players[1].build = saved
	choices = pool
	ui.dark = dark
	ui._apply_scheme()
	_press(KEY_DOWN)
	assert(ui.board.actions[ui.focus].action=="reroll")
	_press(KEY_ENTER)
	assert(traded=="reroll" and ui.focus==0 and chosen==-1)
	traded = ""
	_pad(JOY_BUTTON_Y)
	assert(traded=="reroll" and chosen==-1)
	traded = ""
	_press(KEY_R)
	assert(traded=="reroll" and chosen==-1)
	var mid_card:Vector2 = ui.board.actions[1].rect.get_center()*ui.board.scale
	_mouse(mid_card,true)
	assert(ui.pressed==1)
	_mouse(mid_card,false)
	assert(chosen==1)
	choices = pool
	ui.choice_lock = 0.0
	_pad(JOY_BUTTON_A)
	assert(chosen==0)
	choices = pool
	ui.choice_lock = 0.0
	_press(KEY_3)
	assert(chosen==2)
	players[1].hp = 0
	await _frame("playing",0)
	mode = "defeat"
	await _frame("defeat",3)
	mode = "victory"
	await _frame("victory",3)
	leave()
	root.size = Vector2i(1024,768)
	await _frame("menu",7)
	ui._activate("join")
	await _frame("join",3)
	var paste:Rect2 = ui.board.actions[2].rect
	assert(not paste.intersects(ui.address.get_rect()))
	assert(not paste.intersects(ui.board.actions[0].rect))
	assert(ui.board.action_at(paste.get_center())==2)
	ui._activate("back")
	ui._activate("guide")
	await _frame("guide",1)
	ui._activate("quit")
	await _frame("quit",2)
	steam.active = true
	kind = "host"
	for i in 3: party[i+1] = {"slot":i,"name":["Wyatt","A very long name wow","Player 3"][i],"hero":i,"ready":i==1}
	mode = "lobby"
	await _frame("lobby",5)
	ui._activate("wizard")
	await _frame("roster",46)
	profile.apply({"wave":8})
	_press(KEY_LEFT)
	assert(ui.preview==36 and profile.hero==0)
	_press(KEY_ENTER)
	assert(profile.hero==36 and ui.board.actions[ui.focus].action=="heat0")
	_press(KEY_ESCAPE)
	await _frame("lobby",5)
	_press(KEY_ESCAPE)
	assert(mode=="lobby" and ui.board.actions[ui.focus].action=="leave")
	mode = "playing"
	paused = true
	# Stress the narrow team layout with every bonus and item.
	full.held = saved.held
	full.loot = range(UI.Board.ITEM_ART.size())
	for item in UI.Board.Build.ITEMS:
		for key in item[3]: full.stats[key] = 100
	for book in UI.Board.Tomes.BOOKS: full.stats[book[1]] = 100
	players[1].build = full
	ui.dark = true
	await _frame("pause",7)
	for i in ui.board.actions.size():
		assert(ui.board.action_at(ui.board.actions[i].rect.get_center())==i)
	players[1].build = saved
	ui.dark = dark
	paused = false
	for ending in ["defeat","victory"]:
		mode = ending
		await _frame(ending,3)
	host = false
	me = 2
	mode = "lobby"
	await _frame("lobby",5)
	steam.active = false
	await _frame("lobby",3)
	steam.active = true
	mode = "defeat"
	await _frame("defeat",2)
	me = 1
	mode = "playing"
	paused = true
	await _frame("pause",6)
	root.size = Vector2i(1440,810)
	ui._resize_board()
	var resume_point:Vector2 = ui.board.actions[0].rect.get_center()*ui.board.scale
	_mouse(resume_point,true)
	_mouse(resume_point,false)
	assert(not paused)
	print("UI_CHECK ",seen," states")
	await ui.audio.finish_playback()
	ui.queue_free()
	await process_frame
	await process_frame
	quit()

func _scene_check():
	var scene = load("res://main.tscn").instantiate()
	scene.fixed_seed = 0
	root.add_child(scene)
	ui = scene.ui
	await _frame("menu",7)
	assert(scene.preview.crew.size()==3 and scene.preview.camera.current)
	var saved_totals:Dictionary = scene.profile.totals.duplicate()
	scene.profile.apply({"kills":60,"wave":6,"fire":327,"tokens":32,"Extra Padding":5,"Stale Crust":2})
	ui._activate("grimoire")
	await _frame("grimoire",13)
	ui._activate("records")
	await _frame("records",5)
	ui._activate("counter")
	await _frame("counter",9)
	scene.profile.totals = saved_totals
	ui._open("menu",0)
	await process_frame
	await process_frame
	_press(KEY_ENTER)
	await _frame("roster",46)
	var crew = scene.preview.crew
	assert(crew[0].visible and not crew[1].visible and not crew[2].visible)
	for i in range(1,5):
		_press(KEY_RIGHT)
		assert(crew[0]._index==i and scene.profile.hero==0)
		assert((crew[0]._paint.albedo_color==Color.BLACK)==(i>=2))
		await _frame("roster",46)
	_press(KEY_ESCAPE)
	await _frame("menu",7)
	assert(ui.focus==0 and crew[0]._index==0 and crew[1].visible and crew[2].visible)
	_press(KEY_ENTER)
	await _frame("roster",46)
	var brat:Vector2 = ui.board.actions[1].rect.get_center()*ui.board.scale
	_mouse(brat,true)
	_mouse(brat,false)
	assert(scene.profile.hero==1 and crew[0]._index==1)
	assert(crew[0]._paint.albedo_color!=Color.BLACK)
	_pad(JOY_BUTTON_B)
	await _frame("menu",7)
	assert(crew[0]._index==1 and crew[1]._index==0 and crew[2]._index==2)
	var start:Vector2 = ui.board.actions[1].rect.get_center()*ui.board.scale
	_mouse(start,true)
	_mouse(start,false)
	await _frame("playing",0)
	scene.award(12)
	await _frame("upgrade",4)
	ui.choice_lock = 0.0
	_press(KEY_1)
	await _frame("playing",0)
	var build = scene.players[1].build
	build.held = [Vector2i(0,1),Vector2i(1,2),Vector2i(3,1),Vector2i(-1,5),Vector2i(4,1),Vector2i(5,1)]
	build.aimed = [0,3]
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	scene._input(escape)
	await _frame("pause",10)
	await _hover_icon(UI.Board.PAUSE_LOADOUT+Vector2(37,94),"Chili Blast")
	await _hover_icon(UI.Board.PAUSE_LOADOUT+Vector2(37,216),"Triple Fried")
	await _hover_icon(Vector2(0,-330),"")
	_press(KEY_DOWN)
	_press(KEY_DOWN)
	_press(KEY_ENTER)
	await _frame("debug",39)
	assert(not scene.debug_run and scene.paused)
	_pad(JOY_BUTTON_LEFT_SHOULDER)
	await _frame("debug",37) # 15 spells on the final page
	assert(ui.loadout.leaf==3)
	_press(KEY_PAGEDOWN)
	await _frame("debug",39)
	_click_action("+0")
	assert(build.held[0]==Vector2i(0,2) and scene.debug_run)
	_click_action("tab1")
	await _frame("debug",11)
	_click_action("master1")
	assert(Vector2i(-2,5) in build.held)
	_click_action("tab2")
	await _frame("debug",39)
	_click_action("+7")
	assert(build.loot.count(7)==1)
	_click_action("tab3")
	await _frame("debug",31) # 13 tomes
	_click_action("+0")
	assert(build.tomes.ranks[0]==1 and build.held.size()==7)
	_press(KEY_ESCAPE)
	await _frame("pause",11)
	_click_action("hand_page")
	await _frame("pause",6)
	await _hover_icon(UI.Board.PAUSE_LOADOUT+Vector2(37,94),"Mustard Monsoon")
	await _hover_icon(UI.Board.PAUSE_LOADOUT+Vector2(118,94),"")
	await _hover_icon(UI.Board.PAUSE_LOADOUT+Vector2(26,363),"Family Size  1 / 5")
	await _hover_icon(UI.Board.PAUSE_LOADOUT+Vector2(21,450),"All Beef")
	_click_action("hand_page")
	await _frame("pause",11)
	await _hover_icon(UI.Board.PAUSE_LOADOUT+Vector2(37,150),"")
	assert(scene.paused and scene.resume_countdown==0.0)
	ui._activate("aim_3")
	assert(build.aimed==[0,-1] and scene.paused)
	scene.resume()
	assert(not scene.paused and scene.resume_countdown > 2.5)
	scene.resume_countdown = 0.0
	ui._sync()
	build.held[1] = Vector2i(6,2)
	var start_button := InputEventJoypadButton.new()
	start_button.button_index = JOY_BUTTON_START
	start_button.pressed = true
	scene._input(start_button)
	await _frame("pause",10) # Melee shows a plain label instead of a button.
	_pad(JOY_BUTTON_B)
	await _frame("playing",0)
	# Capture both run summaries over the park without awarding progression.
	assert(scene.debug_run)
	build.held.resize(6)
	scene._finish("defeat")
	await _frame("defeat",3)
	assert(ui.board.actions[0].action=="again")
	await _hover_icon(Vector2(-93,-107),"Chili Blast")
	await _hover_icon(Vector2(-109,192),"All Beef")
	scene._finish("victory")
	await _frame("victory",3)
	assert(ui.board.actions[0].action=="endless")
	scene.leave()
	await _frame("menu",7)
	await ui.audio.finish_playback()
	scene.queue_free()
	await process_frame
	await process_frame
	print("UI_SCENE_CHECK ",seen," states")

func _click_action(action:String):
	var index:int = ui.board.actions.find_custom(func(button): return button.action==action)
	assert(index>=0,action)
	var point:Vector2 = ui.board.actions[index].rect.get_center()*ui.board.scale
	_mouse(point,true)
	_mouse(point,false)
