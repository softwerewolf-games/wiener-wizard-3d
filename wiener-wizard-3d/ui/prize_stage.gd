extends SubViewport

# Turns one item in front of an open chest. The models come from tools/build_items.py.
const MODELS = {
	"kindling": preload("prizes/kindling.glb"), "ember_residue": preload("prizes/ember_residue.glb"),
	"deep_reservoir": preload("prizes/deep_reservoir.glb"), "conductor": preload("prizes/conductor.glb"),
	"solvent": preload("prizes/solvent.glb"), "coolant": preload("prizes/coolant.glb"),
	"swift_boots": preload("prizes/swift_boots.glb"), "vitality": preload("prizes/vitality.glb"),
	"focus": preload("prizes/focus.glb"), "blasting": preload("prizes/blasting.glb"),
	"scavenger": preload("prizes/scavenger.glb"), "reclaimer": preload("prizes/reclaimer.glb"),
	"whetstone": preload("prizes/whetstone.glb"), "keen_eye": preload("prizes/keen_eye.glb"),
	"iron_skin": preload("prizes/iron_skin.glb"), "lucky_charm": preload("prizes/lucky_charm.glb"),
	"troll_salve": preload("prizes/troll_salve.glb"), "leech_fang": preload("prizes/leech_fang.glb"),
	"grounding_rod": preload("prizes/grounding_rod.glb"), "overload": preload("prizes/overload.glb"),
	"permafrost": preload("prizes/permafrost.glb"), "shatterpoint": preload("prizes/shatterpoint.glb"),
	"virulence": preload("prizes/virulence.glb"), "oil_sense": preload("prizes/oil_sense.glb"),
	"storm_sense": preload("prizes/storm_sense.glb"), "volley": preload("prizes/volley.glb"),
	"overtime": preload("prizes/overtime.glb"),
}
const START := -0.45 # Three quarters on, like the icons.
const SPEED := 1.15 # Radians a second once it settles.
const LINGER := 0.45 # How much it slows as its front comes round, from 0 to 1.
const WHIRL := 2 # Extra turns while it flies out of the chest.
const TILT := 0.24 # Looking down on it a little. The build script sizes the models for this.
const ROOM := 1.02 # The models fill -1 to 1, outline and all.

var camera := Camera3D.new()
var table := Node3D.new()
var turn := MeshInstance3D.new()
var still := MeshInstance3D.new()
var shown := ""

func _init():
	own_world_3d = true
	transparent_bg = true
	msaa_3d = Viewport.MSAA_4X
	size = Vector2i(64,64)
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2*ROOM
	camera.position.z = 6
	add_child(camera)
	add_child(table)
	table.rotation.x = TILT
	table.add_child(turn)
	add_child(still)

func has_model(id:String) -> bool:
	return MODELS.has(id)

# Draw one small frame, so the first chest does not wait for shaders.
func warm_up():
	arm(MODELS.keys()[0])
	shown = ""
	render_target_update_mode = SubViewport.UPDATE_ONCE

func arm(id:String):
	shown = id if has_model(id) else ""
	if shown.is_empty(): return stop()
	put(MODELS[id].instantiate())

func put(scene:Node):
	turn.mesh = null
	still.mesh = null
	for part in scene.find_children("*","MeshInstance3D"):
		if part.name=="turn": turn.mesh = part.mesh
		else: still.mesh = part.mesh
	scene.free()
	# Flat color with hard pixels, as costume.gd dresses the wizards. The ink is in the mesh.
	var paint:StandardMaterial3D = turn.mesh.surface_get_material(0).duplicate()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	turn.material_override = paint
	still.material_override = paint

# How far round it is, some seconds after the lid went.
static func angle(after:float) -> float:
	var round := SPEED*after-TAU*WHIRL*exp(-after*3.2)
	return START+round-LINGER*sin(round)

func play(after:float,pixels:int):
	if shown.is_empty(): return
	pixels = clampi(pixels,64,1024)
	if size.x!=pixels: size = Vector2i(pixels,pixels)
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	turn.rotation.y = angle(after)
	var pulse := 1+0.05*sin(after*9)
	still.scale = Vector3(pulse,pulse,1)

func stop():
	render_target_update_mode = SubViewport.UPDATE_DISABLED
