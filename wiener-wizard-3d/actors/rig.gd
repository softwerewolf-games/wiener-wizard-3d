extends RefCounted

# Plays the clips in a rigged wizard. Movement picks the base pose and casting
# is layered over it, so it works while walking, mid-slide and in the air.
const FADE := 0.12
const RECAST := 0.2
const AIR_DELAY := 0.08
# Bones the cast layer may take over.
const CAST_BONES := ["recoil","hat"]

var state := "idle"
var _tree := AnimationTree.new()
var _skeleton: Skeleton3D
var _model: Node3D
var _stride := 0.0
var _turn := 0.0
var _airborne := 0.0
var _since_cast := INF

func _init(model: Node3D) -> void:
	_model = model
	_skeleton = model.find_children("*","Skeleton3D")[0]
	var clips: AnimationPlayer = model.get_node("AnimationPlayer")
	var graph := AnimationNodeBlendTree.new()
	for clip in ["idle","walk","slide","air","down","cast"]:
		var node := AnimationNodeAnimation.new()
		node.animation = clip
		graph.add_node(clip,node)
		if clip != "cast": clips.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	graph.add_node("pace",AnimationNodeTimeScale.new())
	graph.connect_node("pace",0,"walk")
	graph.add_node("ground",AnimationNodeBlend2.new())
	graph.connect_node("ground",0,"idle")
	graph.connect_node("ground",1,"pace")
	var pose := AnimationNodeTransition.new()
	pose.xfade_time = FADE
	graph.add_node("pose",pose)
	var inputs := ["ground","slide","air","down"]
	pose.input_count = inputs.size()
	for i in inputs.size():
		pose.set_input_name(i,inputs[i])
		graph.connect_node("pose",i,inputs[i])
	var shot := AnimationNodeOneShot.new()
	shot.fadein_time = 0.04
	shot.fadeout_time = 0.12
	shot.filter_enabled = true
	# The importer pads clips with rest tracks for every bone, so name the ones to take.
	var cast_clip := clips.get_animation("cast")
	for track in cast_clip.get_track_count():
		var path := cast_clip.track_get_path(track)
		if path.get_concatenated_subnames() in CAST_BONES: shot.set_filter_path(path,true)
	graph.add_node("cast_layer",shot)
	graph.connect_node("cast_layer",0,"pose")
	graph.connect_node("cast_layer",1,"cast")
	graph.connect_node("output",0,"cast_layer")
	_tree.tree_root = graph
	# Stepped from animate() so a paused solo game holds its pose.
	_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	model.add_child(_tree)
	_tree.anim_player = _tree.get_path_to(clips)
	_tree.active = true
	_tree.advance(0)

# Casts that land during the windup of the last one share its motion.
func cast() -> void:
	if _since_cast < RECAST: return
	_since_cast = 0.0
	_tree.set("parameters/cast_layer/request",AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func step(dt: float, facing: float, velocity: Vector3, grounded: bool, sliding: bool, down: bool) -> void:
	_since_cast += dt
	_airborne = 0.0 if grounded else _airborne+dt
	var speed := Vector2(velocity.x,velocity.z).length()
	var next := "ground"
	if down: next = "down"
	elif sliding: next = "slide"
	elif _airborne>AIR_DELAY: next = "air"
	if next != state:
		state = next
		_tree.set("parameters/pose/transition_request",next)
	# Slide bottom first, whichever way the aim points.
	var heading := wrapf(atan2(-velocity.x,-velocity.z)-facing,-PI,PI) if next=="slide" and speed>0.5 else 0.0
	var ease := 1.0-exp(-14*dt)
	_turn = lerp_angle(_turn,heading,ease)
	_model.rotation.y = PI+_turn
	_stride = lerpf(_stride,clampf(speed/5.0,0,1),ease)
	_tree.set("parameters/ground/blend_amount",_stride)
	_tree.set("parameters/pace/scale",clampf(speed*0.17,0.8,2.2))
	_tree.advance(dt)
