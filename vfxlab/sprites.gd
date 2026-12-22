extends Node3D

# One sprite pool for all six studies. Colors are deliberately separate from
# the mask bakes. Stop placement and element order match combat/fx/kit.gd.
const PALETTES = [
    ["900d39","f52b11","ff9711","fff5a5","fffdeb"],
    ["63233a","b84613","f4960f","ffd74a","fff8c4"],
    ["142c92","0866dc","00cef9","87fbff","f4ffff"],
    ["4b159d","9329fe","ffb700","fff94b","fffff5"],
    ["3b267f","5164d3","77dfff","caffff","ffffff"],
    ["143e39","358923","97eb0b","e4ff47","fbffdd"],
    ["241d35","3a2c48","624559","a86662","f7ac63"],
]
const MODES = {"glow":true,"flare":true,"caustics":true,"cracks":true,"wispy":true}
var pictures := {}
var grids := {}
var total := 0
var raw := false
var phase := 0.0
var ramps: ImageTexture
var facing := Basis.IDENTITY
var quad := QuadMesh.new()

func _ready():
    if ramps != null: return
    for path in DirAccess.get_files_at("res://masks"):
        if not path.ends_with(".png"): continue
        var key := path.get_slice("_", 2).to_lower()
        if key == "smoke" and path.begins_with("T_Noise"): key = "smoke_noise"
        var img := Image.load_from_file("res://masks/" + path)
        pictures[key] = ImageTexture.create_from_image(img)
        grids[key] = int(path.get_slice("_", 4).left(1)) if path.begins_with("T_Flipbook") else 1
    var image := Image.create(256, PALETTES.size(), false, Image.FORMAT_RGB8)
    for row in PALETTES.size():
        var gradient := Gradient.new()
        gradient.offsets = PackedFloat32Array([0.0,0.30,0.57,0.82,1.0])
        var stops := PackedColorArray()
        for hex in PALETTES[row]: stops.append(Color(hex))
        gradient.colors = stops
        for i in 256: image.set_pixel(i,row,gradient.sample(i/255.0))
    ramps = ImageTexture.create_from_image(image)

func begin(view: Basis, time: float):
    facing = view
    phase = time
    total = 0

func finish():
    for i in range(total,get_child_count()): get_child(i).hide()

func _allocate():
    var node := MeshInstance3D.new()
    node.mesh = quad
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var mat := ShaderMaterial.new()
    mat.shader = preload("ink.gdshader")
    mat.set_shader_parameter("ramps", ramps)
    mat.set_shader_parameter("erosion", pictures.smoke_noise)
    node.material_override = mat
    add_child(node)

func put(key: String, style: int, at: Vector3, size: Vector2, frame := 0.0,
        opacity := 1.0, brightness := 1.0, spin := 0.0, flat := false,
        order := 0, dissolve := 0.0, custom := Basis.IDENTITY):
    if opacity <= 0.001 or minf(size.x,size.y) < 0.001: return
    if total == get_child_count(): _allocate()
    var node: MeshInstance3D = get_child(total)
    total += 1
    node.show()
    var basis := Basis(Vector3.RIGHT,-PI/2) if flat else facing
    if custom != Basis.IDENTITY: basis = custom
    basis = basis * Basis(Vector3.BACK, spin)
    node.transform = Transform3D(basis.scaled_local(Vector3(size.x,size.y,1)), at)
    var mat: ShaderMaterial = node.material_override
    var side: int = grids[key]
    var index := clampi(int(frame * side * side), 0, side * side - 1)
    var cell := Vector4(float(index % side)/side, floorf(float(index)/side)/side,
            1.0/side, (style+0.5)/PALETTES.size())
    mat.render_priority = order
    mat.set_shader_parameter("mask_tex", pictures[key])
    mat.set_shader_parameter("cell", cell)
    mat.set_shader_parameter("ink", Vector4(opacity,brightness,dissolve,phase))
    mat.set_shader_parameter("soft", MODES.has(key))
    mat.set_shader_parameter("falloff", key in ["caustics","cracks","wispy"])
    mat.set_shader_parameter("halo", key=="glow")
    mat.set_shader_parameter("raw", raw)
