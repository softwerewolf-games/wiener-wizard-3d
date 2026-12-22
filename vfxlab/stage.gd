extends Node3D

const Spells = preload("spells.gd")
var fx := Spells.new()
var camera := Camera3D.new()
var floor_mat := ShaderMaterial.new()
var finish := ColorRect.new()
var hud := CanvasLayer.new()
var title := Label.new()
var help := Label.new()
var bar := ProgressBar.new()
var which := 0
var time := 0.0
var speed := 1.0
var paused := false
var daylight := false
var post := true
var bloom := 0.57
var distant := false
var automated := false
var overlap := false
var distortion := true
var neighbors: Array[Spells] = []

func _ready():
    add_child(camera)
    var ground := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2.ONE*320.0
    ground.mesh = plane
    floor_mat.shader = preload("floor.gdshader")
    ground.material_override = floor_mat
    add_child(ground)
    add_child(fx)
    for side in [-1,1]:
        var other := Spells.new()
        other.pictures = fx.pictures
        other.grids = fx.grids
        other.ramps = fx.ramps
        other.position = Vector3(side*3.25,0.0,-1.6)
        add_child(other)
        neighbors.append(other)
    add_child(finish)
    finish.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    finish.mouse_filter = Control.MOUSE_FILTER_IGNORE
    finish.material = ShaderMaterial.new()
    finish.material.shader = preload("finish.gdshader")
    add_child(hud)
    _interface()
    var args := OS.get_cmdline_user_args()
    if args.size() >= 2 and args[0] in ["stills","sequence"]:
        automated = true
        hud.hide()
        _capture(args[0],args[1])
    else:
        _draw_frame()

func _interface():
    hud.add_child(title)
    hud.add_child(help)
    hud.add_child(bar)
    title.position = Vector2(34,24)
    title.add_theme_font_size_override("font_size",29)
    help.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
    help.position = Vector2(34,668)
    help.add_theme_font_size_override("font_size",15)
    for label in [title,help]:
        label.add_theme_constant_override("outline_size",7)
        label.add_theme_color_override("font_outline_color",Color("19182d"))
    bar.show_percentage = false
    bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    bar.offset_top = -8
    bar.max_value = Spells.CYCLE
    bar.step = 0.001
    bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(dt: float):
    if automated: return
    if not paused: time = fposmod(time+dt*speed,Spells.CYCLE)
    _draw_frame()

func _draw_frame():
    camera.position = Vector3(0,5.9,12.5) if not distant else Vector3(0,8.6,19.5)
    camera.look_at(Vector3(0,1.37,0))
    camera.fov = 32.0
    fx.show_spell(which,time,camera.global_basis)
    for i in neighbors.size():
        var other := neighbors[i]
        other.visible = overlap
        if overlap:
            other.detail = fx.detail
            other.raw = fx.raw
            other.show_spell((which+2+i*2)%6,fposmod(time+0.11-i*0.24,Spells.CYCLE),camera.global_basis)
    var age := time-Spells.TRAVEL
    var energy := 0.0
    if age>=0.0: energy = 0.74*exp(-age*3.4)
    var hue := Color(Spells.PALETTES[which][2])
    floor_mat.set_shader_parameter("hue",Vector3(hue.r,hue.g,hue.b))
    floor_mat.set_shader_parameter("energy",0.0 if fx.raw else energy)
    floor_mat.set_shader_parameter("daylight",float(daylight))
    floor_mat.set_shader_parameter("radius",Spells.RADIUS[which])
    finish.visible = post and not fx.raw
    finish.material.set_shader_parameter("daylight",float(daylight))
    finish.material.set_shader_parameter("bloom",bloom)
    finish.material.set_shader_parameter("grade",1.0)
    var uv := camera.unproject_position(Spells.HIT)/get_viewport().get_visible_rect().size
    finish.material.set_shader_parameter("origin",uv)
    finish.material.set_shader_parameter("age",age)
    finish.material.set_shader_parameter("distortion",float(distortion))
    finish.material.set_shader_parameter("pulse",energy*energy)
    if not hud.visible: return
    bar.value = time
    title.text = "%02d   /   %s    ·    %s" % [which+1,Spells.NAME[which],
        "Masks" if fx.raw else ("Bloom %.2f" % bloom if post else "No post")]
    help.position.y = get_viewport().get_visible_rect().size.y-55
    help.text = "1–6   Spell     Space   Pause     ← →   Step     S   Slow     P   Post     − +   Bloom     M   Masks     D   Day     F   Far     V   Debris     X   Overlap     W   Warp     H   Hide"

func _input(event: InputEvent):
    if automated: return
    if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
        time = Spells.CYCLE*event.position.x/get_viewport().get_visible_rect().size.x
        paused = true
    if not event is InputEventKey or not event.pressed: return
    if event.keycode>=KEY_1 and event.keycode<=KEY_6:
        which = event.keycode-KEY_1
        if not paused: time = 0
    match event.keycode:
        KEY_SPACE: paused = not paused
        KEY_R: time = 0; paused = false
        KEY_LEFT, KEY_RIGHT:
            paused = true
            time = fposmod(time+(1.0 if event.keycode==KEY_RIGHT else -1.0)/60.0,Spells.CYCLE)
        KEY_D: daylight = not daylight
        KEY_S: speed = 0.25 if speed==1.0 else 1.0
        KEY_P: post = not post
        KEY_M: fx.raw = not fx.raw
        KEY_F: distant = not distant
        KEY_H: hud.visible = not hud.visible
        KEY_X: overlap = not overlap
        KEY_W: distortion = not distortion
        KEY_V: fx.detail = not fx.detail
        KEY_MINUS: bloom = maxf(0,bloom-0.1)
        KEY_EQUAL, KEY_PLUS: bloom = minf(2,bloom+0.1)

func _capture(mode: String, folder: String):
    DirAccess.make_dir_recursive_absolute(folder)
    for style in 6:
        which = style
        var times := [0.31,0.53,0.69,0.92,1.29,1.62,0.69,0.69,0.69,0.69,0.52,0.52]
        var count := 48 if mode=="sequence" else times.size()
        for i in count:
            var movie := mode=="sequence"
            time = Spells.CYCLE*i/count if movie else times[i]
            daylight = not movie and i==6
            post = movie or i not in [7,11]
            overlap = not movie and i==9
            distant = not movie and i==8
            _draw_frame()
            await RenderingServer.frame_post_draw
            var image := get_viewport().get_texture().get_image()
            var path := folder.path_join("%d-%02d" % [style,i])
            var result := image.save_webp(path+".webp",true,0.91) if movie else image.save_png(path+".png")
            if result != OK:
                get_tree().quit(1)
                return
    print("PASS captured ",mode)
    get_tree().quit()
