extends CanvasLayer

const Board = preload("res://ui/board.gd")
const Arcade = preload("res://ui/arcade.gd")
var game
var board
var audio
var address := LineEdit.new()
var page := ""
var section := ""
var focus := 0
var pressed := -1
var pad := false
var keypad := false
var axes := [false,false]
var lan := ""
var toast := ""
var lifetime := 0.0

func setup(owner_game):
	game = owner_game
	audio = Arcade.new()
	add_child(audio)
	board = Board.new()
	board.ui = self
	board.game = game
	add_child(board)
	board.add_child(address)
	address.visible = false
	address.max_length = 253
	address.placeholder_text = "127.0.0.1"
	address.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	address.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	address.add_theme_color_override("font_color",board.INK)
	address.add_theme_color_override("caret_color",board.INK)
	address.add_theme_color_override("font_placeholder_color",Color("897c92"))
	address.add_theme_font_override("font",board.body)
	address.add_theme_font_size_override("font_size",23)
	address.text_submitted.connect(func(_value): _activate("connect"))
	_sync()

func show_message(message: String):
	toast = message
	lifetime = 3.7

func play_sound(cue: String):
	if audio: audio.play(cue)

func _process(dt):
	if not game: return
	lifetime = maxf(0,lifetime-dt)
	_sync()
	var viewport := get_viewport().get_visible_rect().size
	var zoom := minf(1.2,minf(viewport.x/1230.0,viewport.y/810.0))
	board.scale = Vector2.ONE*zoom
	board.size = viewport/zoom
	board.t += dt
	board.queue_redraw()

func _sync():
	var state: String = game.mode
	if game.mode=="playing":
		if not game.players.has(game.me): state = "connecting"
		elif game.paused: state = "pause"
		elif not game.choices.is_empty(): state = "upgrade"
	if section == state: return
	section = state
	if state=="victory": play_sound("victory")
	if state=="defeat": play_sound("down")
	_open(state)

func _open(next: String, initial := 0):
	page = next
	board.actions.clear()
	pressed = -1
	focus = initial
	keypad = pad and page=="join"
	address.visible = page == "join"
	if address.visible and not pad:
		address.grab_focus()
		address.select_all()
	if page == "host" or (page == "pause" and game.kind == "host"):
		lan = _local_address()

func _local_address() -> String:
	for ip in IP.get_local_addresses():
		if ":" in ip: continue
		if ip.begins_with("192.168.") or ip.begins_with("10."): return ip
		if ip.begins_with("172.") and int(ip.get_slice(".",1)) in range(16,32): return ip
	return ""

func _activate(action: String):
	play_sound("select")
	pressed = -1
	match action:
		"solo": game.start_run("solo")
		"host","join","guide","quit": _open(action)
		"back":
			if page=="guide": _open(section,3 if section=="menu" else 1)
			elif page=="join": _open("menu",2)
			elif page=="quit": _open("menu",4)
			else: _open("menu",1)
		"exit": get_tree().quit()
		"start": game.start_run("host")
		"connect": game.start_run("join",address.text.strip_edges())
		"resume": game.resume()
		"leave": game.leave()
		"endless": game.continue_endless()
		"again":
			var kind: String = game.kind
			game.leave()
			game.start_run(kind)
		"delete": address.text = address.text.left(-1)
		_:
			if action.begins_with("pick"):
				game.choose(int(action.right(1)))
				focus = 0
			elif action.begins_with("key"):
				address.text += action.right(1)
				address.caret_column = address.text.length()
	_sync()

func _highlight(index: int):
	if index==focus or index<0: return
	focus = index
	play_sound("move")

func _step(direction: int,vertical: bool):
	if board.actions.is_empty(): return
	if keypad:
		if vertical:
			if focus<2: _highlight(11 if focus+direction<0 else focus+direction)
			elif direction<0 and focus<5: _highlight(1)
			elif direction>0 and focus>=11: _highlight(0)
			else: _highlight(focus+direction*3)
		elif focus>=2:
			_highlight(focus+posmod(focus-2+direction,3)-(focus-2)%3)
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
		if page=="join": keypad = true
		pad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		pad = false
	if page=="playing": return
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		var loc: Vector2 = event.position/board.scale
		var hit := -1
		for i in board.actions.size():
			if board.actions[i].rect.has_point(loc): hit = i
		if event is InputEventMouseMotion:
			if event.relative.length_squared()>0: _highlight(hit)
		elif event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:
				pressed = hit
				_highlight(hit)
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
			JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,
			JOY_BUTTON_START:KEY_ESCAPE}.get(event.button_index,KEY_NONE)
	elif event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
		if event.axis==JOY_AXIS_LEFT_X: key = KEY_LEFT if event.axis_value<0 else KEY_RIGHT
		else: key = KEY_UP if event.axis_value<0 else KEY_DOWN
	else: return
	if key==KEY_ESCAPE:
		if page in ["guide","join","host","quit"]: _activate("back")
		elif page=="connecting": _activate("leave")
		elif page=="pause": _activate("resume")
		else: return
	elif board.actions.is_empty(): return
	elif key in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT,KEY_W,KEY_A,KEY_S,KEY_D,KEY_TAB]:
		if address.has_focus(): address.release_focus()
		elif page=="join" and key==KEY_UP and focus==0 and not pad:
			address.grab_focus()
			address.select_all()
		else: _step(-1 if key in [KEY_UP,KEY_LEFT,KEY_W,KEY_A] else 1,key in [KEY_UP,KEY_DOWN,KEY_W,KEY_S,KEY_TAB])
	elif key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE] and focus<board.actions.size():
		_activate(board.actions[focus].action)
	elif page=="upgrade" and key>=KEY_1 and key<=KEY_3:
		_activate("pick"+str(key-KEY_1))
	else: return
	get_viewport().set_input_as_handled()
