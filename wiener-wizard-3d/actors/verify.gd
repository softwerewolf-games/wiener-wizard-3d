extends SceneTree

# Run from the project root with godot --headless --script actors/verify.gd
const PLAYER = preload("res://actors/player.gd")
var colors := [Color("ffb825")]
var kind := "solo"
var mode := "playing"
var player
var tick := 0
var errors := 0
var peak := 0.0
var first := 0.0
var second := 0.0
var ramp_start := 0.0
var edge := 0
var sounds := []
var glide := 0.0

# Stand in for the director. Everything is ice while frozen is set.
class Rink:
	var ground = self
	var frozen := false
	func slick(_pos): return frozen
	func clip_motion(_pos,flat,_dt): return flat
var combat := Rink.new()

func sound(cue: String) -> void:
	sounds.append(cue)

func controls_enabled() -> bool:
	return not paused

func _test(condition: bool, label: String) -> void:
	if condition:
		print("PASS ",label)
	else:
		push_error("FAIL " + label)
		errors += 1

func _box(at: Vector3, size: Vector3, tilt := 0.0) -> void:
	var floor_body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	var collider := CollisionShape3D.new()
	shape.size = size
	collider.shape = shape
	floor_body.add_child(collider)
	floor_body.position = at
	floor_body.rotation.z = tilt
	floor_body.collision_mask = 2
	root.add_child(floor_body)

func _initialize() -> void:
	call_deferred("_start")

func _start() -> void:
	if "--portrait" in OS.get_cmdline_user_args():
		_portrait()
		return
	_box(Vector3(0,-0.5,0),Vector3(30,1,120))
	_box(Vector3(0,4,2.7),Vector3(5,8,0.5))
	_box(Vector3(0,20,50),Vector3(40,60,1))
	_box(Vector3(26,3,0),Vector3(20,1,10),-0.36)
	mode = "menu"
	var preview = PLAYER.new()
	root.add_child(preview)
	preview.setup(self,1,0,false)
	preview._process(1.0 / 60)
	_test(preview.camera == null and preview._costume.visible and -preview._costume.basis.z.z > 0,"menu faces +Z and leaves camera alone")
	var paths := []
	for i in PLAYER.COSTUME.Progress.HEROES.size():
		preview.hero = i
		var model = preview._costume._model
		_test(model.find_children("*","MeshInstance3D").size()>=1 and preview._costume._paint.albedo_texture!=null and not paths.has(model.scene_file_path),"unique textured wizard %d" % i)
		paths.append(model.scene_file_path)
	preview.hero = 4
	_test(preview._grip(true,false)==14 and preview._grip(false,false)==14 and preview._grip(true,true)==7,"slippery grip on ground and ice")
	preview.hero = 0
	_test(preview._grip(true,false)==66 and preview._grip(false,false)==55 and preview._grip(true,true)==12,"changing wizards restores normal grip")
	_rig_checks()
	preview.queue_free()
	mode = "playing"
	player = PLAYER.new()
	root.add_child(player)
	player.setup(self,1,0,true)
	_test(player.shown(0.5)==player.position,"first frame draws in place")
	player.hold()
	player.position.x += 0.5
	_test(absf(player.shown(0.5).x-player.position.x+0.25)<0.001,"wizard is drawn between ticks")
	player.position.x += 20
	_test(player.shown(0.5)==player.position,"teleported wizard does not blend")
	player.position.x -= 20.5
	player.hold()

class Flat:
	func ground_height(_at: Vector3) -> float: return 0.0
var park

func _rig_checks() -> void:
	var dog = PLAYER.COSTUME.new()
	root.add_child(dog)
	var shape := CapsuleShape3D.new()
	shape.height = 1.95
	dog.build(Color.WHITE,shape)
	var rig = dog._rig
	var bones: Skeleton3D = rig._skeleton
	var turn = func(bone):
		var skeleton: Skeleton3D = dog._rig._skeleton
		return skeleton.get_bone_pose_rotation(skeleton.find_bone(bone))
	var fold = func(): return rad_to_deg(turn.call("chest").get_angle())
	var play = func(frames,velocity,grounded,sliding):
		for i in frames: dog.animate(1.0/60,0,false,velocity,grounded,sliding)
	play.call(30,Vector3(0,0,-11.5),true,false)
	var gap := Vector2(INF,-INF)
	for i in 40:
		play.call(1,Vector3(0,0,-11.5),true,false)
		var bun: float = bones.get_bone_pose_position(bones.find_bone("bun")).y
		gap = Vector2(minf(gap.x,bun),maxf(gap.y,bun))
	_test(rig.state=="ground" and gap.y-gap.x>0.1,"bun bounces apart from the body")
	play.call(30,Vector3(11.5,0,0),true,false)
	_test(absf(angle_difference(dog._model.rotation.y,PI))<0.01,"strafing keeps facing the aim")
	play.call(30,Vector3(11.5,0,0),true,true)
	_test(rig.state=="slide" and absf(angle_difference(dog._model.rotation.y,PI/2))<0.05,"slides bottom first")
	_test(absf(fold.call()-45)<4 and turn.call("chest").angle_to(turn.call("bun_top"))<0.1,"slide folds body and bun 45 degrees")
	play.call(3,Vector3(0,3,0),false,false)
	_test(rig.state=="ground","brief floor loss does not flicker")
	play.call(6,Vector3(0,3,0),false,false)
	_test(rig.state=="air","airborne pose")
	for i in range(1,PLAYER.COSTUME.Progress.HEROES.size()):
		dog.dress(i)
		play.call(30,Vector3(0,0,-11.5),true,true)
		_test(absf(fold.call()-45)<4 and turn.call("chest").angle_to(turn.call("bun_top"))<0.1,"%s folds" % PLAYER.COSTUME.Progress.HEROES[i][0])
	dog.free()
	# Remote wizards on a client never run collision.
	mode = "playing"
	kind = "join"
	park = Flat.new()
	var remote = PLAYER.new()
	root.add_child(remote)
	remote.setup(self,2,0,false)
	remote.velocity = Vector3(5,3,0)
	var uphill = remote._on_ground()
	remote.position.y = 3
	_test(uphill and not remote._on_ground(),"client infers remote ground contact")
	remote.free()
	kind = "solo"
	park = null

func _physics_process(dt: float) -> bool:
	if not player: return false
	tick += 1
	var cmd := {"move": Vector2.ZERO, "aim": Vector3.FORWARD, "jump": false, "dash": false,
		"slide": false, "cast": 0}
	if tick == 5:
		player._camera_step(dt,0, player.global_position)
		_test(player.camera.global_position.z < 2.28 and player.camera.global_position.z > 1.7,"wall avoids camera clipping")
		_test(player.read_input(dt).aim.is_equal_approx(-player.camera.global_basis.z),"aim matches camera forward")
		var key := InputEventKey.new()
		key.pressed = true
		key.keycode = KEY_SPACE
		player._unhandled_input(key)
		_test(player.read_input(dt).jump and not player.read_input(dt).jump,"jump edge consumed once")
		var button := InputEventJoypadButton.new()
		button.pressed = true
		button.button_index = JOY_BUTTON_RIGHT_SHOULDER
		player._unhandled_input(button)
		_test(player.read_input(dt).cast==2 and player.read_input(dt).cast==0,"gamepad aimed cast tap")
		var click := InputEventMouseButton.new()
		click.pressed = true
		click.button_index = MOUSE_BUTTON_LEFT
		player._unhandled_input(click)
		_test(player.read_input(dt).cast==1 and player.read_input(dt).cast==0,"mouse aimed cast tap")
		button.button_index = JOY_BUTTON_B
		_test(not button.is_action_pressed("ui_cancel"),"gamepad dash does not trigger pause")
		player._unhandled_input(button)
		_test(player.read_input(dt).dash,"gamepad dash")
		paused = true
		player._unhandled_input(click)
		key.keycode = KEY_SPACE
		player._unhandled_input(key)
		var idle: Dictionary = player.read_input(dt)
		_test(not idle.jump and idle.cast==0 and idle.aim == player.aim,"paused controls idle")
		paused = false
	if tick in range(6,31):
		cmd.move = Vector2.UP
	if tick == 29: _test(absf(player.velocity.z + 9)<0.02,"run speed is 9 m/s")
	if tick == 31:
		cmd.jump = true
		cmd.dash = true
	if tick in range(32,50):
		cmd.move = Vector2.RIGHT
	if tick == 32: _test(absf(player.velocity.z + 26)<0.02,"dash bursts at 26 m/s")
	if tick == 50:
		var flat := Vector2(player.velocity.x,player.velocity.z)
		_test(flat.x > 2 and flat.y < -13 and absf(flat.length()-14.4)<0.1,"dash fades in the air while strafing")
		cmd.jump = true
	if tick == 51:
		_test(player.velocity.y > 9,"double jump")
		cmd.jump = true
	if tick == 52:
		_test(player.velocity.y < 9 and sounds.count("jump")==2,"no third jump")
		_test(player._effects._ring.visible,"air jump burst")
		_test(player._effects._life.count(0.0) < player._effects.COUNT,"trail sparks")
	if tick in range(52,130):
		peak = maxf(peak,player.position.y)
		if first == 0 and player.is_on_floor():
			first = player.velocity.length()
			cmd.jump = true
		elif first > 0 and second == 0:
			second = Vector2(player.velocity.x,player.velocity.z).length()
			_test(absf(second-14.4)<0.1 and second >= first-0.1 and player.velocity.y>9,"hop keeps only the momentum left after a dash")
	if tick == 130:
		_test(second > 0 and peak > 3,"reached apex and landed")
		_test(player._boom > 0.99,"camera returns to full follow distance")
		player.position = Vector3(12,0.01,0)
		player.velocity = Vector3.ZERO
	if tick in range(130,165):
		cmd.move = Vector2.RIGHT
		if not player.is_on_floor() and tick>135 and not edge:
			edge = tick
		if tick == edge+3:
			cmd.jump = true
		if tick == edge+4:
			_test(player.velocity.y > 10 and player._air_jump,"late ledge jump preserves double jump")
	if tick == 165:
		_test(edge > 135,"left platform")
		player.position = Vector3(21,6,0)
		player.velocity = Vector3.ZERO
	if tick == 193:
		player.velocity.x = 8
	if tick in range(193,212):
		cmd.slide = true
	if tick == 195:
		ramp_start = player.velocity.x
	if tick == 212:
		_test(player.sliding and ramp_start > 10 and player.velocity.x > ramp_start+0.5,"downhill slide gains speed")
		player._view_yaw = -PI / 2
		player._camera_step(dt, player.velocity.length(), player.global_position)
		_test(player._slope_pitch < 0 and player.read_input(dt).aim.is_equal_approx(-player.camera.global_basis.z),"downhill camera keeps aim aligned")
		player.velocity.y = 23
	if tick == 213:
		_test(player.velocity.y > 22,"launch impulse preserved")
		player.position = Vector3(PLAYER.Grounds.rim+3,4,0)
		player.velocity = Vector3(8,0,0)
	if tick == 214:
		_test(player.position.x <= PLAYER.Grounds.rim+0.01 and player.velocity.x < 0,"rim recovery")
		player.position.y = -5
	if tick == 215:
		_test(player.position.y > 1 and absf(player.position.x-(PLAYER.Grounds.fence-7)) < 0.1,"fall recovery")
		player.position = Vector3(0,0.01,0)
		player.velocity = Vector3.ZERO
	if tick in range(216,250): cmd.move = Vector2.UP
	if tick == 249: combat.frozen = true
	if tick in range(250,262): cmd.move = Vector2.DOWN
	if tick == 262: _test(absf(player.velocity.z + PLAYER.SPEED - 12*dt*12)<0.05,"ice keeps you moving with reduced grip")
	if tick in range(262,275): cmd.slide = true
	if tick == 264: glide = player.velocity.length()
	if tick == 275:
		_test(player.sliding and player.velocity.length() > glide-0.4,"slides glide across ice")
		combat.frozen = false
	if tick == 300:
		_test(absf(player.velocity.z) < 0.5,"dry ground stops you")
		player.position = Vector3(0, 0.01, -20)
		player.velocity = Vector3.ZERO
	if tick == 310:
		player.velocity = Vector3.FORWARD * 40
	if tick in range(310,340):
		cmd.slide = true
		cmd.move = Vector2.RIGHT
	if tick == 340:
		var flat := Vector3(player.velocity.x, 0, player.velocity.z)
		_test(absf(flat.length() - 39.575) < 0.05, "half-second carve retains speed minus drag")
		_test(absf(flat.angle_to(Vector3.FORWARD) - 0.95) < 0.01, "carve limits turn rate")
		player.velocity = Vector3.FORWARD * 70
		cmd.slide = true
	if tick == 341:
		_test(player.velocity.length() <= 62.01, "slide speed capped")
	if tick == 342:
		_test(not player.sliding and is_equal_approx(player.floor_snap_length, 0.38), "release restores walking snap")
		_wall_jumps(dt)
		_dash_checks(dt)
		_leaning(dt)
		_speed_camera(dt)
		print("Peak %.2f m, hop %.2f -> %.2f m/s, errors %d" % [peak,first,second,errors])
		quit(1 if errors else 0)
		return false
	player.simulate(dt, cmd)
	return false

func _speed_camera(dt:float):
	var at := Vector3(8,0,-20)
	var pivot := at+Vector3.UP*1.32
	for i in 60: player._camera_step(dt,PLAYER.SPEED,at)
	var near:float = player.camera.global_position.distance_to(pivot)
	var ray:Vector3 = pivot+player._view_basis()*Vector3(PLAYER.CAMERA_REST.x,PLAYER.CAMERA_REST.y,0)
	_test((ray-player.camera.global_position).normalized().is_equal_approx(-player.camera.global_basis.z),"aim ray starts on the crosshair line")
	var one_frame:float = PLAYER.CAMERA_PULL.length()*0.13 # The ease covers 11% of the pullback per tick.
	for i in 10: player._camera_step(dt,PLAYER.DASH_SPEED,at)
	var dash:float = player.camera.global_position.distance_to(pivot)
	_test(dash>near and player.speed_lines<0.01,"dash pulls back without speed lines")
	player._camera_step(dt,PLAYER.SLIDE_SPEED_LIMIT,at)
	var first_frame:float = player.camera.global_position.distance_to(pivot)
	_test(first_frame>dash and first_frame<dash+one_frame and player.speed_lines<0.2,"camera and streaks ease into a fast slide")
	for i in 60: player._camera_step(dt,PLAYER.SLIDE_SPEED_LIMIT,at)
	var far:float = player.camera.global_position.distance_to(pivot)
	_test(far>near*1.45 and player.speed_lines>0.99,"top speed reaches full pullback and streaks")
	player._camera_step(dt,0,at)
	_test(player.camera.global_position.distance_to(pivot)>far-one_frame and player.speed_lines>0.8,"braking eases the view back in")
	for i in 60: player._camera_step(dt,0,at)
	_test(absf(player.camera.global_position.distance_to(pivot)-near)<0.01 and player.speed_lines<0.01,"stopping restores the normal view")

func _dash_checks(dt:float):
	var cmd := {"move":Vector2.UP,"aim":Vector3.FORWARD,"jump":false,"dash":false,"slide":true}
	for incoming in [0.0,18.0,40.0]:
		_throw(dt,Vector3(8,0.01,0),Vector3.FORWARD*incoming,[],0)
		player.dash_cooldown = 0
		for i in 15:
			cmd.dash = i==0
			player.simulate(dt,cmd)
		var carried:float = -player.velocity.z
		_test(player.sliding and absf(carried-maxf(incoming,14.4))<0.15,"dash into slide carries %.2f m/s from %.0f" % [carried,incoming])
		if incoming==0:
			for i in ceili(player.dash_cooldown/dt): player.simulate(dt,cmd)
			for i in 15:
				cmd.dash = i==0
				player.simulate(dt,cmd)
				if i==0: _test(absf(player.velocity.z+26)<0.02,"second dash restores the burst")
			_test(absf(player.velocity.z+14.4)<0.15,"repeated flat dashes cannot stack speed")
	_throw(dt,Vector3(0,0.01,48),Vector3.ZERO,[],0)
	player.dash_cooldown = 0
	for i in 8:
		player.simulate(dt,{"move":Vector2.UP,"aim":Vector3.BACK,"jump":i==5,"dash":i==0,"slide":false})
	_test(absf(player.velocity.z+14.4)<0.1 and player.velocity.y>8,"a wall kick cannot bank dash speed")

# Throw the wizard at a wall whose face is at z = 49.5 and jump at one tick.
func _throw(dt: float, from: Vector3, speed: Vector3, press: Array, ticks: int, stick := Vector2.ZERO, slide := false) -> void:
	player.position = from
	player.velocity = Vector3.ZERO
	# Settle on the ground, or clear the last flight, before the throw.
	for i in 40: player.simulate(dt, {"move": Vector2.ZERO, "aim": Vector3.BACK, "jump": false, "dash": false, "slide": false})
	player.position = from
	player.velocity = speed
	player._air_jump = 1
	player._wall_time = 0.0
	player._kick_at = Vector3.INF
	for i in ticks: player.simulate(dt, {"move": stick, "aim": Vector3.BACK, "jump": i in press, "dash": false, "slide": slide})

class Slope:
	func ground_height(_at: Vector3) -> float: return 0.0
	func ground_normal(_at: Vector3) -> Vector3: return Vector3(0.6,0.8,0)

func _leaning(dt: float) -> void:
	park = Slope.new()
	var tilt = func(): return rad_to_deg(player._costume.basis.y.angle_to(Vector3.UP))
	var steady := true
	for heading in [0.0,1.5,3.0]:
		player.yaw = heading
		player.hold()
		player.sliding = true
		for i in 120: player._process(dt)
		steady = steady and absf(tilt.call()-36.9)<1
		player.sliding = false
		for i in 60: player._process(dt)
		steady = steady and tilt.call()<0.5
	_test(steady,"slides lean with the slope, then stand up straight")
	park = null

func _wall_jumps(dt: float) -> void:
	var speed := Vector3(10,0,25)
	var level = func(): return Vector2(player.velocity.x,player.velocity.z)
	# Contact comes on tick 12.
	for press in [8,13,20]:
		_throw(dt,Vector3(0,12,44),speed,[press],24)
		_test(absf(level.call().length()-speed.length())<0.1 and player.velocity.z<-20 and player.velocity.x>9 and player._air_jump==1,"wall jump keeps %.1f m/s, pressed on tick %d" % [level.call().length(),press])
	_throw(dt,Vector3(0,12,44),speed,[30],32,Vector2.UP)
	_test(player.velocity.z<0 and level.call().length()<13 and player._air_jump==1,"a late wall jump leaves at running pace")
	_throw(dt,Vector3(0,12,44),speed,[13],30,Vector2.UP)
	_test(level.call().length()>26 and player.velocity.z<-20,"holding forward does not cancel the kick")
	_throw(dt,Vector3(0,12,49),Vector3(0,0,5),[2],3)
	var first_kick: float = player.velocity.y
	player.position = Vector3(0,12,49)
	player.velocity = Vector3(0,0,5)
	player._kick_time = 0.0
	for i in 4: player.simulate(dt, {"move": Vector2.ZERO, "aim": Vector3.BACK, "jump": i==2, "dash": false, "slide": false})
	_test(first_kick>9 and player._air_jump==0,"the same spot kicks once")
	_throw(dt,Vector3(0,0.01,40),Vector3(0,0,30),[20],24,Vector2.ZERO,true)
	_test(player.velocity.z<-26 and player.velocity.y>8,"sliding into a wall can be jumped out of")
	_throw(dt,Vector3(0,0.01,47),Vector3.ZERO,[25],27,Vector2.UP)
	_test(player.velocity.y>9 and player.velocity.z>-1,"walking up to a wall jumps normally")

func _portrait() -> void:
	mode = "menu"
	var park = load("res://arena/park.gd").new()
	root.add_child(park)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(10,6,17)
	cam.look_at(Vector3(1,3,-7))
	cam.fov = 48
	var model = PLAYER.new()
	root.add_child(model)
	model.setup(self,1,0,false)
	model.position = Vector3(9,0,6)
	model.yaw = PI+0.2
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/wizard_portrait.png")
	model.queue_free()
	mode = "playing"
	var hero = PLAYER.new()
	root.add_child(hero)
	hero.setup(self,1,0,true)
	hero.position = Vector3(-3,0,6)
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/wizard_trailing.png")
	quit()
