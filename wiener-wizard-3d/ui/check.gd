extends SceneTree

# Run with --headless --script ui/check.gd. A graphical run with -- --pictures
# also captures each state in the engine's user data directory.
const UI = preload("res://ui/interface.gd")
var profile = preload("res://progression.gd").new()
var mode := "menu"
var players := {}
var order := [1,2,3,4]
var colors := [Color.ORANGE,Color.AQUA,Color.HOT_PINK,Color.VIOLET]
var combat := {"wave":4,"summon_at":600.0,"boss_name":"Bill the Grillmaster • Last Call","boss_ratio":0.67,"kills":1492}
var choices := []
var market := {}
var me := 1
var host := true
var steam := {"active":false, "code":"02G0-0000-00001"}
var lobby_count := 3
var endless := false
var elapsed := 126.6
var duration := 1200.0
var kind := "solo"
var ui
var seen := 0
var chosen := -1
var pictures := "--pictures" in OS.get_cmdline_user_args()

func slot(id): return id-1
func need(level,_actor): return 6+level*2
func choose(index):
	chosen = index
	choices = []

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
			"revive":0.4,"build":{"held":[Vector2i(0,1)],"tickets":42}}
	call_deferred("_exercise")

func _frame(state, buttons):
	await process_frame
	await process_frame
	assert(ui.page==state)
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

func _exercise():
	root.size = Vector2i(1280,720)
	if "--scene" in OS.get_cmdline_user_args():
		await _scene_check()
		quit()
		return
	ui = UI.new()
	ui.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(ui)
	ui.setup(self)
	await _frame("menu",6)
	ui._activate("roster")
	await _frame("roster",12)
	ui._activate("grimoire")
	await _frame("grimoire",13)
	ui._activate("records")
	await _frame("records",7)
	ui._activate("counter")
	await _frame("counter",13)
	ui._activate("back")
	await _frame("menu",6)
	ui.focus = 0
	_press(KEY_DOWN)
	_press(KEY_ENTER)
	await _frame("host",4)
	_press(KEY_ESCAPE)
	await _frame("menu",6)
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
	await _frame("menu",6)
	_press(KEY_ENTER)
	await _frame("playing",0)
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
	_mouse(center,true)
	_mouse(center,false)
	assert(not paused)
	paused = true
	_pad(JOY_BUTTON_DPAD_DOWN)
	assert(ui.focus==1)
	await _frame("pause",3)
	_press(KEY_ENTER)
	await _frame("guide",1)
	_press(KEY_ESCAPE)
	paused = false
	var pool := [{"title":"Shock Mustard","description":"Add a second automatic spell","spell":3},
		{"title":"Roller skates","description":"+15% movement speed"},
		{"title":"Double bun","description":"+30 max health and heal 50","key":"health"}]
	_mouse(center,true)
	choices = pool
	_mouse(center,false)
	assert(chosen==-1) # Releasing a held cast must not buy an upgrade.
	_mouse(center,true)
	assert(ui.pressed==1)
	await _frame("upgrade",3)
	_mouse(center,false)
	assert(chosen==1)
	choices = pool
	_pad(JOY_BUTTON_A)
	assert(chosen==0)
	choices = pool
	_press(KEY_3)
	assert(chosen==2)
	players[1].hp = 0
	await _frame("playing",0)
	mode = "defeat"
	await _frame("defeat",2)
	mode = "victory"
	await _frame("victory",2)
	leave()
	root.size = Vector2i(1024,768)
	await _frame("menu",6)
	ui._activate("join")
	await _frame("join",3)
	ui._activate("back")
	ui._activate("guide")
	await _frame("guide",1)
	ui._activate("quit")
	await _frame("quit",2)
	steam.active = true
	mode = "lobby"
	await _frame("lobby",4)
	host = false
	await _frame("lobby",3)
	mode = "playing"
	paused = true
	await _frame("pause",5)
	root.size = Vector2i(1440,810)
	var resume_point:Vector2 = root.get_visible_rect().get_center()+Vector2(0,40)*ui.board.scale
	_mouse(resume_point,true)
	_mouse(resume_point,false)
	assert(not paused)
	for cue in ui.audio.NOTES:
		ui.play_sound(cue)
	assert(ui.audio.voices.is_empty())
	assert(ui.audio.get_child_count() == 0)
	print("UI_CHECK ",seen," states, ",ui.audio.voices.size()," sound effects")
	await ui.audio.finish_playback()
	for voice in ui.audio.voices.values():
		assert(not voice.playing)
	ui.queue_free()
	await process_frame
	await process_frame
	quit()

func _scene_check():
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	ui = scene.ui
	await _frame("menu",6)
	var start:Vector2 = ui.board.actions[0].rect.get_center()*ui.board.scale
	_mouse(start,true)
	_mouse(start,false)
	await _frame("playing",0)
	scene.award(12)
	await _frame("upgrade",4)
	_press(KEY_1)
	var toggle := InputEventKey.new()
	toggle.keycode = KEY_TAB
	toggle.pressed = true
	root.push_input(toggle)
	await _frame("shop",10)
	root.push_input(toggle)
	await _frame("playing",0)
	scene.paused = true
	await _frame("pause",3)
	_pad(JOY_BUTTON_B)
	await _frame("playing",0)
	scene.leave()
	await _frame("menu",6)
	await ui.audio.finish_playback()
	scene.queue_free()
	await process_frame
	await process_frame
	print("UI_SCENE_CHECK ",seen," states")
