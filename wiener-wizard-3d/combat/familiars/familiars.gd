extends Node3D

# Draws the four elemental familiars, one draw call for each kind in play.
# Models come from tools/build_familiars.py. Everything here is cosmetic and runs
# on every peer from the replicated position.
const Book = preload("../spellbook.gd")
const OBJECT = preload("../arsenal.gd").OBJECT
const SCENES = {
	Book.FROST_RANGED: preload("chill.glb"), Book.STORM_RANGED: preload("shock.glb"),
	Book.FLAME_RANGED: preload("fire.glb"), Book.ROT_RANGED: preload("rot.glb"),
}
const CAP := 16
const HOVER := 0.95
const RADIUS := 4.0 # Field radius of a familiar at its modelled size.
const SIGHT := 22.0
const LOOK_EVERY := 0.2

var batches := {}
var clock := 0.0

func _ready() -> void:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	for spell in SCENES:
		var scene = SCENES[spell].instantiate()
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = scene.find_children("*","MeshInstance3D")[0].mesh
		batch.instance_count = CAP
		batch.visible_instance_count = 0
		scene.free()
		var node := MultiMeshInstance3D.new()
		node.multimesh = batch
		node.material_override = paint
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		batches[spell] = batch

func has(spell:int) -> bool:
	return SCENES.has(spell)

func draw_frame(director,dt:float) -> void:
	clock += dt
	for batch in batches.values(): batch.visible_instance_count = 0
	for f in director.fields.values():
		var batch:MultiMesh = batches.get(f.type-OBJECT)
		if not batch or batch.visible_instance_count>=CAP: continue
		var index := batch.visible_instance_count
		batch.visible_instance_count = index+1
		batch.set_instance_transform(index,_pose(f,director.enemies,dt))

# Bob, squash and lean into movement, looking at the nearest foe or else the camera.
func _pose(f,enemies:Dictionary,dt:float) -> Transform3D:
	if f.get("look_at",-INF)<=clock:
		f.look_at = clock+LOOK_EVERY
		f.look_goal = _heading(f.pos,enemies,f.get("look",0.0))
	f.look = lerp_angle(f.get("look",f.look_goal),f.look_goal,1.0-exp(-9.0*dt))
	var step:Vector3 = (f.pos-f.get("last_pos",f.pos))/maxf(dt,0.0001)
	f.last_pos = f.pos
	var drift:Vector3 = f.get("drift",Vector3.ZERO).lerp(Vector3(step.x,0,step.z).limit_length(7),1.0-exp(-8.0*dt))
	f.drift = drift
	var beat:float = clock*5.0+f.id*1.7
	var tall := 1.0+0.06*sin(beat+0.8)
	var basis3 := Basis(Vector3.UP,f.look)*Basis(Vector3.BACK,0.07*sin(beat*0.5))
	if drift.length()>0.05: basis3 = Basis(Vector3.UP.cross(drift).normalized(),drift.length()*0.05)*basis3
	var size:float = f.radius/RADIUS
	var stretch := Vector3(1.0/sqrt(tall),tall,1.0/sqrt(tall))*size
	return Transform3D(basis3.scaled_local(stretch),f.pos+Vector3.UP*size*(HOVER+0.13*sin(beat)))

func _heading(from:Vector3,enemies:Dictionary,fallback:float) -> float:
	var best := SIGHT*SIGHT
	var goal := Vector3.INF
	for e in enemies.values():
		var distance:float = from.distance_squared_to(e.pos)
		# Joined players only hold living enemies, without their health.
		if distance<best and e.get("hp",1)>0:
			best = distance
			goal = e.pos
	if not goal.is_finite():
		var camera := get_viewport().get_camera_3d()
		if not camera: return fallback
		goal = camera.global_position
	return atan2(goal.x-from.x,goal.z-from.z)
