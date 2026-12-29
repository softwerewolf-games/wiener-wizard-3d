extends CanvasLayer

const Board = preload("res://ui/board.gd")
const Arcade = preload("res://ui/arcade.gd")
const Display = preload("res://ui/display.gd")
const Code = preload("res://net/join_code.gd")
const KEYS = "1234567890ABCDEFGHJKMNPQRSTVWXYZ."
var game
var board
var audio
var address := LineEdit.new()
var page := ""
var section := ""
var focus := 0
var preview := 0
var dark := false
var display := Display.new()
var loadout = preload("res://ui/debug_loadout.gd").new()
var hand_page := 0
var pressed := -1
var pad := false
var keypad := false
var axes := [false,false]
var lan := ""
var host_password := ""
var toast := ""
var lifetime := 0.0
var choice_lock := 0.0
var chest_anim := 0.0

func arm_choice_lock():
	choice_lock = 0.45
	pressed = -1
	if page=="upgrade": board.layout_overlay()

func arm_chest_reveal():
	chest_anim = 0.0
	board.arm_chest()
	choice_lock = 0.25
	pressed = -1
	if page=="chest": board.layout_overlay()

func setup(owner_game):
	game = owner_game
	audio = Arcade.new()
	add_child(audio)
	board = Board.new()
	# Only the real game restores and saves display settings.
	display.setup(get_window(),game==get_tree().current_scene and "--bot" not in OS.get_cmdline_user_args())
	dark = display.config.get_value("display","dark",false)
	var level:float = display.config.get_value("display","music",1.0)
	audio.set_music(level if level in Arcade.LEVELS else 1.0)
	board.ui = self
	board.game = game
	add_child(board)
	board.add_child(address)
	address.visible = false
	address.max_length = 253
	address.placeholder_text = "XXXX-XXXX-XXXXX"
	address.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	address.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	address.add_theme_font_override("font",board.BODY)
	address.add_theme_font_size_override("font_size",23)
	address.text_submitted.connect(func(_value): _activate("connect"))
	get_viewport().size_changed.connect(_resize_board)
	_resize_board()
	_sync()

func show_message(message: String):
	# Keep notices in menus and the lobby while run feedback is redesigned.
	if game.mode in ["playing","victory","defeat"]: return
	toast = message
	lifetime = 3.7

func show_press_result(gained:String,lost:String):
	# Close the selection overlay before starting the result timer.
	_sync()
	toast = "Sizzle Press  ·  +1 %s  ·  −1 %s"%[gained,lost]
	lifetime = 3.7

func play_sound(cue: String):
	if audio: audio.play(cue)

func _process(dt):
	if not game: return
	lifetime = maxf(0,lifetime-dt)
	choice_lock = maxf(0,choice_lock-dt)
	if page=="chest": chest_anim += dt
	_sync()
	if page=="chest": board.show_chest.play(chest_anim)
	elif board.show_chest.visible: board.show_chest.stop()
	_score(dt)
	board.t += dt
	board.queue_redraw()

# Every peer picks its own mix from state it already has.
func _score(dt:float):
	var running:bool = game.mode=="playing" and game.combat!=null
	# Nobody can deal damage during the countdown after a pause either.
	var frozen:bool = game.has_method("is_frozen") and game.is_frozen()
	audio.blend(audio.layers(running,section=="playing" and not frozen,game.combat.carnage if game.combat!=null else 0.0,dt),dt)

func _resize_board():
	var viewport := get_viewport().get_visible_rect().size
	if viewport.x<=0 or viewport.y<=0: return
	var zoom := minf(1.2,minf(viewport.x/1280.0,viewport.y/810.0))
	board.scale = Vector2.ONE*zoom
	board.size = viewport/zoom
	if page in ["pause","upgrade","chest"]: board.layout_overlay()

func _sync():
	var state: String = game.mode
	if game.mode=="playing":
		var reveal = game.get("chest_reveal")
		if not game.players.has(game.me): state = "connecting"
		elif game.paused or game.get("team_paused") == true: state = "pause"
		elif reveal is Dictionary and not reveal.is_empty(): state = "chest"
		elif not game.choices.is_empty() or game.get("waiting_level") == true: state = "upgrade"
	if section == state: return
	if game.mode=="playing": lifetime = 0.0
	# Command-line hosts skip the host screen. Avoid network queries on pause.
	if state in ["playing","lobby"] and section=="menu" and page!="host" and game.kind=="host" and not game.steam.active:
		lan = _local_address()
	section = state
	_apply_scheme()
	if state=="victory": play_sound("victory")
	if state=="defeat": play_sound("down")
	_open(state)

func _apply_scheme():
	board.scheme(dark)
	address.add_theme_color_override("font_placeholder_color",Color("897c92") if dark else board.muted)
	address.add_theme_color_override("font_color",board.ink)
	address.add_theme_color_override("caret_color",board.ink)

func _preview_wizard(index:int):
	preview = index if index<game.profile.HEROES.size() else game.profile.hero
	if game.get("preview"):
		game.preview.show_roster(preview,game.profile.valid(preview,game.profile.earned_mask()))

func _open(next: String, initial := 0):
	if next=="pause" and page!="pause": hand_page = 0
	if next=="roster":
		_preview_wizard(initial)
	elif next=="lobby" and game.get("preview"):
		game.preview.show_party(game.party,game.colors)
	elif page in ["roster","lobby"] and game.get("preview"):
		game.preview.show_crew(game.profile.hero)
	page = next
	board.hover_point = Vector2.INF
	board.layout_overlay()
	pressed = -1
	focus = initial
	if page=="menu": host_password = ""
	address.visible = page in ["join","password","host_password"]
	keypad = pad and address.visible
	if address.secret: address.clear()
	address.secret = page in ["password","host_password"]
	address.max_length = 32 if address.secret else 253
	address.placeholder_text = "Password" if address.secret else "XXXX-XXXX-XXXXX"
	if page=="host_password": address.text = host_password
	if address.visible and not pad:
		address.grab_focus()
		address.select_all()
	if page=="host": lan = _local_address()

func _local_address() -> String:
	for ip in IP.get_local_addresses():
		if ":" in ip: continue
		if ip.begins_with("192.168.") or ip.begins_with("10."): return ip
		if ip.begins_with("172.") and int(ip.get_slice(".",1)) in range(16,32): return ip
	return ""

var leaf := 0
var pages := 1

func _activate(action: String):
	pressed = -1
	if page=="debug":
		if action=="locked": return
		if action=="back": _open("pause",2)
		else: loadout.activate(self,action)
		play_sound("select")
		return
	if page=="roster" and action in ["prev","next"]:
		_roster_page(-1 if action=="prev" else 1)
		return
	if action.begins_with("heat"):
		var rung = action.right(1).to_int()
		if rung<=game.profile.highest():
			game.profile.heat = rung
			_highlight(game.profile.HEROES.size()+game.profile.HEATS.size())
		else: game.toast("Win the previous heat to unlock this difficulty")
		return
	if action.begins_with("entry"):
		var index = action.trim_prefix("entry").to_int()
		var profile = game.profile
		if page=="counter":
			if not profile.buy(index): game.toast("Max rank" if profile.ranks()[index]==5 else "Earn more tokens by finishing a run")
			return
		if page=="roster":
			_preview_wizard(index)
			if not profile.valid(index,profile.earned_mask()): return
			profile.hero = index
			if section=="lobby": game.refresh_seat()
			_highlight(profile.HEROES.size()+profile.heat)
		elif page=="grimoire":
			var bit = 1 << index
			if not (profile.unlocked(profile.earned_mask()) & bit): return
			if profile.available() & bit and profile.count(profile.available())<=12:
				game.toast("Keep at least 12 spells active")
				return
			profile.disabled ^= bit
		profile.save()
		return
	play_sound("select")
	match action:
		"debug":
			if page=="pause" and game.can_debug_loadout():
				_open("debug",loadout.tab+1)
		"hand_page":
			var count:int = game.players[game.me].build.held.size()
			hand_page = (hand_page+1)%ceili(count/6.0)
			board.layout_overlay()
		"roster","grimoire","records","counter":
			leaf = 0
			preview = game.profile.hero
			_open(action,preview if action=="roster" else 0)
		"prev","next":
			leaf = posmod(leaf+(-1 if action=="prev" else 1),pages)
			_open(page,0)
		"solo": game.start_run("solo")
		"settings": _open("settings")
		"debug_menu","reset_unlocks": _open(action)
		"confirm_reset":
			if page!="reset_unlocks" or game.mode!="menu": return
			if game.profile.reset_unlocks():
				if game.get("preview"): game.preview.show_crew(game.profile.hero)
				show_message("Unlock progress reset")
			else:
				show_message("Could not save. Unlock progress is unchanged.")
			_open("debug_menu",1)
		"dark":
			dark = not dark
			_apply_scheme()
			display.store("dark",dark)
		"fullscreen": display.set_fullscreen(not display.fullscreen())
		"window": display.cycle_window()
		"render": display.cycle_render()
		"vsync": display.set_vsync(not display.vsync())
		"music":
			audio.set_music(Arcade.next_level(audio.music))
			display.store("music",audio.music)
		"enable","minimum":
			var profile = game.profile
			profile.disabled = 0
			if action=="minimum":
				for i in range(board.Book.SPELLS.size()-1,-1,-1):
					if profile.count(profile.available())<=12: break
					if profile.available() & (1<<i): profile.disabled |= 1<<i
			profile.save()
		"coop","host","join","guide","quit","host_password": _open(action)
		"back":
			var home = {"roster":0,"coop":2,"grimoire":3,"records":3,"counter":4,"settings":5,"quit":6}
			if section=="lobby": _open("lobby",1)
			elif page in home: _open("menu",home[page])
			elif page in ["host","join"]: _open("coop",0 if page=="host" else 1)
			elif page=="reset_unlocks": _open("debug_menu")
			elif page=="debug_menu": _open("settings",7)
			elif page=="guide": _open("settings" if section=="menu" else section,6 if section=="menu" else 1)
			elif page=="host_password": _open("host",1)
			elif page=="password": game.leave()
			else: _open("menu",1)
		"exit": get_tree().quit()
		"steam": game.steam.begin(true,"",host_password)
		"start": game.start_run("host")
		"launch": game.launch_party()
		"ready": game.set_ready(not game.party[game.me].ready)
		"wizard": _open("roster",game.profile.hero)
		"party": game.return_to_party()
		"copy":
			DisplayServer.clipboard_set(game.steam.code)
			game.toast("Join code copied")
		"invite": game.steam.invite()
		"paste":
			address.text = DisplayServer.clipboard_get().strip_edges()
			address.caret_column = address.text.length()
		"connect":
			if page=="host_password":
				host_password = address.text
				_open("host")
				return
			if page=="password":
				game.steam.submit_password(address.text)
				_sync()
				return
			var entry := address.text.strip_edges()
			if entry.is_valid_ip_address() or entry=="localhost":
				game.start_run("join",entry)
			elif Code.decode(entry)!=0:
				game.steam.begin(false,entry)
			else:
				game.toast("Enter a Steam code or a LAN address.")
		"resume": game.resume()
		"take_chest":
			# The first press skips to the card, the next one takes it.
			if chest_anim < board.chest_settled():
				chest_anim = board.chest_settled()
			else:
				game.dismiss_chest()
		"cancel_press": game.trade("cancel")
		"reroll":
			game.trade("reroll",0)
			focus = 0
		"leave": game.leave()
		"endless": game.continue_endless()
		"again":
			game.leave()
			game.start_run("solo")
		"delete": address.text = address.text.left(-1)
		_:
			if action.begins_with("aim_"):
				game.trade("aim",int(action.trim_prefix("aim_")))
			elif action.begins_with("pick"):
				game.choose(int(action.trim_prefix("pick")))
				focus = 0
			elif action.begins_with("key"):
				address.text += action.right(1)
				address.caret_column = address.text.length()
	_sync()

func _highlight(index: int):
	if index==focus or index<0: return
	focus = index
	if page=="roster": _preview_wizard(index)
	play_sound("move")

func _roster_page(direction:int):
	var count:int = game.profile.HEROES.size()
	var pages_count := ceili(float(count)/Board.PAGE_SIZE)
	if pages_count<2: return
	var current := floori(float(preview)/Board.PAGE_SIZE)
	var first := posmod(current+direction,pages_count)*Board.PAGE_SIZE
	_highlight(mini(first+preview%Board.PAGE_SIZE,count-1))

static func _grid_step(index:int,count:int,direction:int,vertical:bool) -> int:
	if not vertical: return posmod(index+direction,count)
	var columns := Board.roster_columns(count)
	var target := index+direction*columns
	if target<0: return -1
	if target>=count and index-index%columns+columns<count: return count-1
	return mini(target,count)

func _roster_step(direction:int,vertical:bool):
	var first:int = game.profile.HEROES.size()
	var heats:int = game.profile.HEATS.size()
	var start := first+heats
	var heat:int = first+game.profile.heat
	if focus<first:
		var target := _grid_step(focus,first,direction,vertical)
		if target<0: _highlight(start)
		elif target==first: _highlight(heat)
		else: _highlight(target)
	elif focus<start:
		if vertical: _highlight(game.profile.hero if direction<0 else start)
		else: _highlight(first+posmod(focus-first+direction,heats))
	elif vertical: _highlight(heat if direction<0 else 0)
	else: _highlight(start+1 if focus==start else start)

func _collection_row(direction:int):
	# Choose the nearest column on the next row, including short final pages.
	var from:Vector2 = board.actions[focus].rect.get_center()
	var best := INF
	var target := focus
	for i in board.actions.size():
		var delta:Vector2 = board.actions[i].rect.get_center()-from
		if delta.y==0: continue
		var distance := fposmod(delta.y*direction,board.size.y)
		var score:float = distance+absf(delta.x)/board.size.x
		if score<best:
			best = score
			target = i
	_highlight(target)

func _step(direction: int,vertical: bool):
	if board.actions.is_empty(): return
	if page=="debug":
		loadout.step(self,direction,vertical)
		return
	if page=="roster":
		_roster_step(direction,vertical)
		return
	if vertical and page in ["grimoire","counter","records"]:
		_collection_row(direction)
		return
	if keypad:
		if vertical:
			if focus<2: _highlight(30 if focus+direction<0 else focus+direction)
			elif direction<0 and focus<9: _highlight(1)
			elif direction>0 and focus>=30: _highlight(0)
			else: _highlight(focus+direction*7)
		elif focus>=2:
			_highlight(focus+posmod(focus-2+direction,7)-(focus-2)%7)
		else: _highlight(1-focus)
	else:
		_highlight(posmod(focus+direction,board.actions.size()))

func _input(event):
	if not game: return
	_sync()
	if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
		if absf(event.axis_value)<0.36: axes[event.axis] = false
		if absf(event.axis_value)<0.68 or axes[event.axis]: return
		axes[event.axis] = true
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value)>0.6):
		if address.has_focus(): address.release_focus()
		if address.visible: keypad = true
		pad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		pad = false
	if page=="playing": return
	if page in ["pause","defeat","victory"]:
		if event is InputEventMouseMotion:
			board.hover_point = event.position
		elif pad:
			board.hover_point = Vector2.INF
	if page in ["upgrade","chest"] and choice_lock > 0.0:
		# Ignore combat inputs held as the upgrade or chest menu appears.
		if event is InputEventMouseMotion:
			var hover:int = board.action_at(event.position/board.scale)
			if not pad or event.relative.length_squared()>0: _highlight(hover)
		return
	if page=="chest":
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
			_activate("take_chest")
			get_viewport().set_input_as_handled()
		elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_E,KEY_ESCAPE]:
			_activate("take_chest")
			get_viewport().set_input_as_handled()
		elif event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_A,JOY_BUTTON_B,JOY_BUTTON_X]:
			_activate("take_chest")
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		var hit:int = board.action_at(event.position/board.scale)
		var pager:bool = page=="roster" and hit>=0 and board.actions[hit].action in ["prev","next"]
		if event is InputEventMouseMotion:
			if not pager and (not pad or event.relative.length_squared()>0): _highlight(hit)
		elif page=="roster" and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			_roster_page(-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
		elif page=="debug" and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			loadout.turn(self,-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
		elif event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:
				pressed = hit
				if not pager: _highlight(hit)
			elif hit>=0 and hit==pressed:
				_activate(board.actions[hit].action)
				get_viewport().set_input_as_handled()
			else: pressed = -1
		return
	var key := KEY_NONE
	if event is InputEventKey:
		if not event.pressed or event.echo: return
		key = event.keycode
		if address.has_focus() and key not in [KEY_ESCAPE,KEY_DOWN,KEY_UP,KEY_TAB]: return
	elif event is InputEventJoypadButton:
		if not event.pressed: return
		key = {JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN,JOY_BUTTON_DPAD_LEFT:KEY_LEFT,
			JOY_BUTTON_LEFT_SHOULDER:KEY_PAGEUP,JOY_BUTTON_RIGHT_SHOULDER:KEY_PAGEDOWN,
			JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_Y:KEY_R,
			JOY_BUTTON_START:KEY_ESCAPE}.get(event.button_index,KEY_NONE)
	elif event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
		if event.axis==JOY_AXIS_LEFT_X: key = KEY_LEFT if event.axis_value<0 else KEY_RIGHT
		else: key = KEY_UP if event.axis_value<0 else KEY_DOWN
	else: return
	if key==KEY_ESCAPE:
		if page=="upgrade" and game.get("offer_kind")=="press": _activate("cancel_press")
		elif page in ["coop","roster","grimoire","records","counter","settings","guide","debug_menu","reset_unlocks","debug","join","host","quit","host_password","password"]: _activate("back")
		elif page=="connecting": _activate("leave")
		elif page=="lobby":
			# One stray press must not break up the party.
			var last:int = board.actions.size()-1
			if focus==last: _activate("leave")
			else: _highlight(last)
		elif page=="pause": _activate("resume")
		else: return
	elif page=="debug" and key in [KEY_PAGEUP,KEY_PAGEDOWN]:
		loadout.turn(self,-1 if key==KEY_PAGEUP else 1)
	elif page in ["grimoire","counter","records","roster"] and key in [KEY_PAGEUP,KEY_PAGEDOWN]:
		_activate("prev" if key==KEY_PAGEUP else "next")
	elif page in ["grimoire","counter","records"] and key==KEY_TAB:
		_step(1,false)
	elif board.actions.is_empty(): return
	elif page=="upgrade":
		# Never let combat WASD/Space keys accidentally pick a level-up card.
		if game.get("offer_kind")=="press" and key in [KEY_UP,KEY_DOWN]:
			var last:int = game.choices.size()
			if key==KEY_DOWN: _highlight(0 if focus==last else mini(last,focus+Board.PRESS_COLUMNS))
			else: _highlight(last-1 if focus==last else (last if focus<Board.PRESS_COLUMNS else focus-Board.PRESS_COLUMNS))
		elif key in [KEY_LEFT,KEY_RIGHT]:
			_step(-1 if key==KEY_LEFT else 1,false)
		elif key==KEY_DOWN: _highlight(board.actions.size()-1)
		elif key==KEY_UP:
			if board.actions[focus].action=="reroll": _highlight(0)
		elif key==KEY_R and board.actions[-1].action=="reroll": _activate("reroll")
		elif key in [KEY_ENTER,KEY_KP_ENTER] and focus<board.actions.size():
			_activate(board.actions[focus].action)
		elif key>=KEY_1 and key<KEY_1+mini(9,game.choices.size()):
			_activate("pick"+str(key-KEY_1))
		else: return
	elif key in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT,KEY_W,KEY_A,KEY_S,KEY_D,KEY_TAB]:
		if address.has_focus(): address.release_focus()
		elif address.visible and key==KEY_UP and focus==0 and not pad:
			address.grab_focus()
			address.select_all()
		else: _step(-1 if key in [KEY_UP,KEY_LEFT,KEY_W,KEY_A] else 1,key in [KEY_UP,KEY_DOWN,KEY_W,KEY_S,KEY_TAB])
	elif key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE] and focus<board.actions.size():
		_activate(board.actions[focus].action)
	else: return
	get_viewport().set_input_as_handled()
