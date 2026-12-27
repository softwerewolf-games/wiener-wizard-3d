extends Node3D

# Food and kitchenware for the spells. Each model is one draw call while it is on
# screen and none otherwise. Models come from tools/build_props.py, point along
# +X and are about a metre long. Everything here is cosmetic.
const SCENE = preload("props.glb")
const CAP := 128
# Small pieces fly from every hit, so they need more room.
const BITS = {"crumb":640,"flake":384,"bean":384,"chip":640,"shred":384,"droplet":512,"fry":256,"star":384,"nacho":256,
	"beef_leg":192,"sausage_arm":192,"sausage_leg":192, # Two for every field the director allows.
	"skull":384} # One for every enemy the director allows.

var batches := {}
var dropped := 0

func _ready() -> void:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	var scene = SCENE.instantiate()
	for part in scene.find_children("*","MeshInstance3D"):
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = part.mesh
		batch.instance_count = BITS.get(String(part.name),CAP)
		batch.visible_instance_count = 0
		var node := MultiMeshInstance3D.new()
		node.multimesh = batch
		node.material_override = paint
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.hide()
		add_child(node)
		batches[String(part.name)] = {"mesh":batch,"node":node,"count":0,"peak":0}
	scene.free()

func put(kind:String, pos:Vector3, basis:Basis) -> void:
	var batch = batches[kind]
	if batch.count>=batch.mesh.instance_count:
		dropped += 1
		return
	batch.mesh.set_instance_transform(batch.count,Transform3D(basis,pos))
	batch.count += 1

func drawn(kind:String) -> int:
	return batches[kind].mesh.visible_instance_count

func total() -> int:
	return batches.values().reduce(func(sum,batch): return sum+batch.mesh.visible_instance_count,0)

func finish() -> void:
	for batch in batches.values():
		batch.mesh.visible_instance_count = batch.count
		batch.node.visible = batch.count>0
		batch.peak = maxi(batch.peak,batch.count)
		batch.count = 0
