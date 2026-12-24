extends RefCounted

# Plays the clips in a rigged wizard. Movement picks the pose.
const FADE := 0.12
const AIR_DELAY := 0.08

var state := "idle"
var _tree := AnimationTree.new()
var _skeleton: Skeleton3D
var _model: Node3D
var _stride := 0.0
var _turn := 0.0
var _airborne := 0.0

func _init(model: Node3D) -> void:
	_model = model
	_skeleton = model.find_children("*","Skeleton3D")[0]
	var clips: AnimationPlayer = model.get_node("AnimationPlayer")
	var graph := AnimationNodeBlendTree.new()
	for clip in ["idle","walk","slide","air","down"]:
		var node := AnimationNodeAnimation.new()
		node.animation = clip
		graph.add_node(clip,node)
		clips.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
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
	graph.connect_node("output",0,"pose")
	_tree.tree_root = graph
	# Stepped from animate() so a paused solo game holds its pose.
	_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	model.add_child(_tree)
	_tree.anim_player = _tree.get_path_to(clips)
	_tree.active = true
	_tree.advance(0)

func step(dt: float, facing: float, velocity: Vector3, grounded: bool, sliding: bool, down: bool) -> void:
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
