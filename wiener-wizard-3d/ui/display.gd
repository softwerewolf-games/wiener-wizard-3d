extends RefCounted

# Owns the window and the resolution of the 3D view. The HUD always draws at
# window resolution.
const PATH := "user://display.cfg"
const NATIVE := 0
const RETRO := 450
const RENDERS := [NATIVE,1440,1080,720,RETRO]
const SIZES := [Vector2i(1280,720),Vector2i(1280,800),Vector2i(1600,900),Vector2i(1920,1080),
	Vector2i(1920,1200),Vector2i(2560,1440),Vector2i(3440,1440),Vector2i(3840,2160)]
const MAXIMIZED := Vector2i.ZERO

var window:Window
var config := ConfigFile.new()
var render := NATIVE # target height in pixels
var windowed := SIZES[0] as Vector2i # used when not fullscreen
var persistent := false
var _request := 0

# Tests and benchmarks keep the defaults and never write the player's settings.
func setup(target:Window, restore:bool):
	window = target
	persistent = restore
	config.load(PATH)
	window.size_changed.connect(apply_render)
	if restore:
		render = config.get_value("display","render",NATIVE)
		if render not in RENDERS: render = NATIVE
		windowed = config.get_value("display","window",SIZES[0])
		if not Engine.is_embedded_in_editor():
			if config.get_value("display","fullscreen",false): set_fullscreen(true)
			elif config.has_section_key("display","window"): _apply_window()
		if config.has_section_key("display","vsync"): set_vsync(config.get_value("display","vsync"))
	apply_render()

func store(key:String, value):
	config.set_value("display",key,value)
	if persistent: config.save(PATH)

# Never render more pixels than the window shows.
static func scale_for(target:int, height:int) -> float:
	if target==NATIVE or height<=0: return 1.0
	# Whole-number scaling keeps the chunky pixels square.
	if target==RETRO: return 1.0/maxi(1,roundi(height/float(RETRO)))
	return minf(1.0,target/float(height))

func apply_render():
	window.scaling_3d_mode = Viewport.SCALING_3D_MODE_NEAREST if render==RETRO else Viewport.SCALING_3D_MODE_BILINEAR
	window.scaling_3d_scale = scale_for(render,window.size.y)

func cycle_render():
	render = RENDERS[(RENDERS.find(render)+1)%RENDERS.size()]
	apply_render()
	store("render",render)

func render_label() -> String:
	return "Native" if render==NATIVE else ("Retro" if render==RETRO else "%dp" % render)

func render_size() -> Vector2i:
	return Vector2i((Vector2(window.size)*window.scaling_3d_scale).round())

func fullscreen() -> bool:
	return window.mode in [Window.MODE_FULLSCREEN,Window.MODE_EXCLUSIVE_FULLSCREEN]

func set_fullscreen(on:bool):
	if on:
		_request += 1
		window.mode = Window.MODE_FULLSCREEN
	else: _apply_window()
	store("fullscreen",on)

func vsync() -> bool:
	return DisplayServer.window_get_vsync_mode()!=DisplayServer.VSYNC_DISABLED

func set_vsync(on:bool):
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if on else DisplayServer.VSYNC_DISABLED)
	store("vsync",on)

# Window sizes that fit on this screen, then maximized.
static func sizes_for(room:Vector2i) -> Array:
	var fits := SIZES.filter(func(s): return s.x<=room.x and s.y<=room.y)
	fits.append(MAXIMIZED)
	return fits

func _room() -> Vector2i:
	var border := window.get_size_with_decorations()-window.size if window.mode==Window.MODE_WINDOWED else Vector2i.ZERO
	return DisplayServer.screen_get_usable_rect(window.current_screen).size-border

func cycle_window():
	var options := sizes_for(_room())
	# Continue from what is on screen, including a window sized by hand.
	var current := MAXIMIZED if window.mode==Window.MODE_MAXIMIZED else window.size
	windowed = options[(options.find(current)+1)%options.size()]
	_apply_window()
	store("window",windowed)

func window_label() -> String:
	if window.mode==Window.MODE_MAXIMIZED: return "Maximized"
	return "%d x %d" % [window.size.x,window.size.y]

func _apply_window():
	_request += 1
	var request := _request
	if windowed==MAXIMIZED:
		if fullscreen():
			window.mode = Window.MODE_WINDOWED
			if not await _settled(request): return
		window.mode = Window.MODE_MAXIMIZED
		return
	if window.mode!=Window.MODE_WINDOWED:
		window.mode = Window.MODE_WINDOWED
		if not await _settled(request): return
	window.size = windowed
	var usable := DisplayServer.screen_get_usable_rect(window.current_screen)
	var outer := window.get_size_with_decorations()
	var inset := window.position-window.get_position_with_decorations()
	window.position = usable.position+inset+(usable.size-outer).max(Vector2i.ZERO)/2

# Desktops animate out of fullscreen and ignore a resize until that ends.
# False means a newer request took over.
func _settled(request:int) -> bool:
	var last := window.size
	var still := 0
	for i in 240:
		await window.get_tree().process_frame
		if request!=_request: return false
		still = still+1 if window.size==last and not fullscreen() else 0
		last = window.size
		if still>=20: break
	return true
