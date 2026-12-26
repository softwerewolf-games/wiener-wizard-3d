extends Node

# OpenGL compiles a material the first time it is drawn, which froze the opening
# seconds of a run. Draw one of everything behind a cover at startup instead.
# It walks the real effect nodes, so new effects are covered without a list.
const Parade = preload("../parade.gd")
const Costume = preload("res://actors/costume.gd")
const Effects = preload("res://actors/effects.gd")
const PER_FRAME := 8
const EVERYWHERE := AABB(Vector3.ONE*-1000,Vector3.ONE*2000) # Never culled.

# Room for one of each is plenty.
class Tiny:
	const MAX_MOBS = 1
	const MAX_SHOTS = 1
	const MAX_FIELDS = 1

var kept := [] # Built-in materials lose their shader when the last user goes.
var cover := CanvasLayer.new()

func run():
	_cover()
	for i in 2: await get_tree().process_frame # Show the cover before stalling.
	var stage := Node3D.new()
	add_child(stage)
	var nodes := _cast(stage)
	for i in range(0,nodes.size(),PER_FRAME):
		var camera := get_viewport().get_camera_3d()
		if camera: stage.global_transform = camera.global_transform.translated_local(Vector3.FORWARD*4)
		for node in nodes.slice(i,i+PER_FRAME): node.show()
		await get_tree().process_frame
	await get_tree().process_frame
	stage.queue_free()
	cover.queue_free()

# Everything a run draws that the home screen does not, hidden and ready to show.
func _cast(stage:Node3D) -> Array:
	var parade := Parade.new()
	stage.add_child(parade)
	parade.setup(Tiny)
	parade.caption_node.text = "0"
	var coated := Costume.new()
	stage.add_child(coated)
	coated.build(Color.WHITE,CapsuleShape3D.new())
	parade.spell_fx.dress(coated,{"pos":Vector3.ZERO,"burn":1,"wet":0,"oil":0,"toxic":0,"shock":0,"ice":0})
	var effects := Effects.new()
	stage.add_child(effects)
	effects.build(Color.WHITE)
	var nodes := stage.find_children("*","GeometryInstance3D",true,false)+stage.find_children("*","ColorRect",true,false)
	for node in nodes:
		node.hide()
		kept.append(node.material if node is ColorRect else node.material_override)
		if node is GeometryInstance3D: node.custom_aabb = EVERYWHERE
		if node is MultiMeshInstance3D:
			for surface in node.multimesh.mesh.get_surface_count(): kept.append(node.multimesh.mesh.surface_get_material(surface))
			node.multimesh.visible_instance_count = 1
			node.multimesh.set_instance_transform(0,Transform3D(Basis.from_scale(Vector3.ONE*0.2),Vector3.ZERO))
		elif node is MeshInstance3D: kept.append(node.material_overlay)
	kept = kept.filter(func(mat): return mat!=null)
	return nodes

func _cover():
	cover.layer = 100
	add_child(cover)
	var back := ColorRect.new()
	back.color = Color("210f26")
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover.add_child(back)
	var note := Label.new()
	note.text = "Heating the grill..."
	note.add_theme_font_override("font",preload("res://ui/ink.gd").DISPLAY)
	note.add_theme_font_size_override("font_size",44)
	note.add_theme_color_override("font_color",Color("ffca39"))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	note.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover.add_child(note)
