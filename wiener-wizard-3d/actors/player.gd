extends CharacterBody3D

# Keyboard / gamepad
# WASD / left stick - move, mouse / right stick - look
# Space / A - jump, Shift / B - dash, Ctrl or C / LT - slide
# Left / right mouse, RT / RB - hold to fire the two aimed spells


const Progress = preload("res://progression.gd")
const COSTUME = preload("res://actors/costume.gd")
const EFFECTS = preload("res://actors/effects.gd")
const SPEED := 9.0
const DASH_SPEED := 26.0
const DASH_CARRY := 1.6 # Multiple of run speed retained from the burst.
const SLIDE_ENTRY := 1.32
const BODY_RADIUS := 0.44
const BODY_HEIGHT := 1.95
const SLIDE_SPEED_LIMIT := 62.0
const CAMERA_PIVOT := 1.32 # height above the feet the camera swings around
const CAMERA_REST := Vector3(1.56, 1.82, 8.75) # shoulder, rise and distance at a walk
const CAMERA_PULL := Vector3(0, 1.3, 4.6) # added at full slide speed
const BREAKTHROUGH_SPEED := 32.0 # Horizontal m/s needed to push through a crowd.
const SLIDE_DRAG := 0.85
const SLIDE_DOWNHILL := 1.75 # share of gravity a slope adds to a slide
const SLIDE_UPHILL := 0.9 # and takes from it, so hills pay back more than they cost
const SLIDE_TURN_RATE := 1.9 # radians per second
const STEEP := 0.72 # floor normal height below which nobody can stand still
const GRAVITY := 26.0
const COYOTE := 0.115
const JUMP_BUFFER := 0.135
const DASH_COOLDOWN := 0.85
const WALL_GRACE := 0.18 # seconds after a hit to jump with the speed you brought
const WALL_AHEAD := 0.1 # an early press this close to a wall waits for it
const WALL_FAST := 11.0 # A dash or slide can kick from the ground, a run cannot.
const Grounds = preload("res://arena/grounds.gd")

var hp := 100.0
var max_hp := 100.0
var base_hp := 100.0 # Before anything was added. Thick Bun turns the rest into power.
var power := 1.0
var haste := 1.0
var speed_mult := 1.0
var build = preload("res://combat/build.gd").new()
var hero := 0:
	set(value):
		hero = value
		if _costume: _costume.dress(hero)
var allowed := -1
var deeds := {}
var ail := 0 # Burning 1, soaked 2, greasy 4, shocked 8, on ice 16, corroded 32. Set by the host.

func usable(spell:int) -> bool:
	return spell>=0 and spell<Book.SPELLS.size() and bool(allowed & (1 << spell))

func _grip(moving:bool,slick:bool) -> float:
	var perks := Progress.passives(hero)
	if slick: return perks.get("ice_grip",12.0)
	return perks.get("grip",66.0 if moving else 55.0)

func equip(index:int, spells:int):
	hero = index
	var starter = Progress.HEROES[index][1]
	allowed = spells
	build.held = [Vector2i(starter,1)]
	match hero:
		1: speed_mult = 0.9
		2: max_hp -= 14
		3: speed_mult = 0.92
	base_hp = max_hp
	hp = max_hp

# Only the host applies growth. Clients receive level and the resulting
# stats together in the regular snapshot.
func advance_level(target:int):
	if target<=level: return
	var gains := Progress.gains(hero)
	for stat in gains:
		build.add(self,stat,gains[stat]*(target-level))
	level = target

var level := 0
var xp := 0.0
var ranks = Progress.new().ranks()
var saved_once := false
var pending := 0
var revive := 0.0
var aim := Vector3.FORWARD
var yaw := 0.0
var sliding := false

var game
var peer_id: int
var local := false
var preview := false
var camera: Camera3D
var _probe := PhysicsShapeQueryParameters3D.new()
var _boom := 1.0
var _pull := 0.0
var speed_lines := 0.0
var _view_yaw := 0.0
var _slope_pitch := 0.0
var _lean := Vector3.UP
var _pitch := -0.17
var _jump_pressed := false
var _dash_pressed := false
var _interact_pressed := false
var _cast_pressed := 0
var _coyote := 0.0
var _ground_age := 0.0
var _jump_buffer := 0.0
var triple_jump := false
var _air_jump := 1
var _wall := Vector3.ZERO # facing of the last wall touched
var _wall_time := 0.0
var _wall_speed := Vector3.ZERO # level velocity just before the hit
var _wall_keep := 0.0
var _kick := Vector3.ZERO # facing and place of the last wall jump
var _kick_at := Vector3.INF
var _kick_time := 0.0
var _dash_time := 0.0
var _dash_carry := 0.0
var dash_cooldown := 0.0
var _slide_cooldown := 0.0
var _costume
var _effects
var _last_vy := 0.0
var _last_hp := 100.0
var _from := Vector3.INF # position and yaw at the previous tick
var _from_yaw := 0.0

func setup(owner_game, id: int, color_index: int, is_local: bool) -> void:
	game = owner_game
	peer_id = id
	local = is_local
	preview = game.mode == "menu"
	collision_layer = 0 if preview else 2
	collision_mask = 1
	_set_floor_contact(false)
	floor_constant_speed = true
	floor_stop_on_slope = true
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.height = BODY_HEIGHT
	shape.radius = BODY_RADIUS
	collider.shape = shape
	collider.position.y = shape.height * 0.5
	add_child(collider)
	_costume = COSTUME.new()
	add_child(_costume)
	_costume.build(game.colors[color_index], shape)
	if preview:
		yaw = PI
		_costume.rotation.y = yaw
		return
	_effects = EFFECTS.new()
	add_child(_effects)
	_effects.build(game.colors[color_index])
	if local:
		camera = Camera3D.new()
		add_child(camera)
		camera.top_level = true
		camera.near = 0.06
		camera.fov = 68
		camera.current = true
		var sphere := SphereShape3D.new()
		sphere.radius = 0.24
		_probe.shape = sphere
		_probe.collision_mask = 1

func hold() -> void:
	_from = position
	_from_yaw = yaw

# Where to draw the wizard between two 60 Hz ticks. Long steps are teleports.
func shown(part: float) -> Vector3:
	if not _from.is_finite() or _from.distance_squared_to(position) > 9.0:
		return position
	return _from.lerp(position, part)

func _look(turn: Vector2) -> void:
	_view_yaw = wrapf(_view_yaw - turn.x, -PI, PI)
	_pitch = clampf(_pitch - turn.y, -1.31, 1.09)

const Book = preload("res://combat/spellbook.gd")

func _unhandled_input(event: InputEvent) -> void:
	if not local or not game.controls_enabled():
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_look(event.screen_relative * 0.0025)
	elif event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.physical_keycode if event.physical_keycode else event.keycode
		match key:
			KEY_SPACE: _jump_pressed = true
			KEY_SHIFT: _dash_pressed = true
			KEY_E, KEY_F: _interact_pressed = true
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT: _cast_pressed |= 1
			MOUSE_BUTTON_RIGHT: _cast_pressed |= 2
	elif event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_A: _jump_pressed = true
			JOY_BUTTON_B: _dash_pressed = true
			JOY_BUTTON_X: _interact_pressed = true
			JOY_BUTTON_RIGHT_SHOULDER: _cast_pressed |= 2

func _stick(device: int, x: JoyAxis, y: JoyAxis) -> Vector2:
	var v := Vector2(Input.get_joy_axis(device, x), Input.get_joy_axis(device, y))
	return v.normalized() * clampf((v.length() - 0.16) / 0.84, 0, 1)

func _view_basis() -> Basis:
	return Basis.from_euler(Vector3(clampf(_pitch + _slope_pitch, -1.45, 1.25), _view_yaw, 0))

func _clear_edges() -> void:
	_jump_pressed = false
	_dash_pressed = false
	_interact_pressed = false
	_cast_pressed = 0

func read_input(delta: float) -> Dictionary:
	var cmd := {"move": Vector2.ZERO, "aim": aim, "jump": false, "dash": false,
		"slide": false, "cast": 0, "interact": false}
	if local and game.controls_enabled():
		var move := Vector2(
			int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
			int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W)))
		cmd.slide = Input.is_physical_key_pressed(KEY_CTRL) or Input.is_physical_key_pressed(KEY_C)
		# Bit 1 is the first aimed spell, bit 2 the second. Edges catch taps
		# that start and end between two physics ticks.
		cmd.cast = _cast_pressed
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): cmd.cast |= 1
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT): cmd.cast |= 2
		for device in Input.get_connected_joypads():
			if Input.get_joy_axis(device, JOY_AXIS_TRIGGER_RIGHT) > 0.25: cmd.cast |= 1
			if Input.is_joy_button_pressed(device, JOY_BUTTON_RIGHT_SHOULDER): cmd.cast |= 2
			move += _stick(device, JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
			var right := _stick(device, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
			_look(right * right.length() * Vector2(3.8, 2.8) * delta)
			cmd.slide = cmd.slide or Input.get_joy_axis(device, JOY_AXIS_TRIGGER_LEFT) > 0.25
		cmd.move = move.limit_length()
		cmd.aim = -_view_basis().z
		cmd.jump = _jump_pressed
		cmd.dash = _dash_pressed
		cmd.interact = _interact_pressed
	_clear_edges()
	return cmd

func _sound(cue: String) -> void:
	if local:
		game.sound(cue)

func _set_floor_contact(carving: bool) -> void:
	floor_snap_length = 0.85 if carving else 0.38
	floor_max_angle = deg_to_rad(68 if carving else 52)

func simulate(delta: float, cmd: Dictionary) -> void:
	aim = cmd.aim
	if Vector2(aim.x, aim.z).length_squared() > 0.0001:
		yaw = atan2(-aim.x, -aim.z)
	var alive := hp > 0
	var move: Vector2 = cmd.move if alive else Vector2.ZERO
	var wish := Vector3(move.x, 0, move.y).rotated(Vector3.UP, yaw)
	var flat := Vector3(velocity.x, 0, velocity.z)
	var run := SPEED * speed_mult
	# A pad or impact may have launched us after the last physics step.
	var grounded := is_on_floor() and velocity.y <= 0.1
	var combat = game.get("combat")
	var slick:bool = grounded and combat and combat.ground.slick(position)
	dash_cooldown = maxf(0, dash_cooldown - delta)
	# Hopping or holding slide cannot bank the burst. Keep incoming ramp speed.
	if _dash_time > 0 and _dash_time <= delta:
		flat = flat.limit_length(_dash_carry)
	_dash_time = maxf(0, _dash_time - delta)
	_slide_cooldown = maxf(0, _slide_cooldown - delta)
	_coyote = COYOTE if grounded else maxf(0, _coyote - delta)
	_wall_time = maxf(0, _wall_time - delta)
	_wall_keep = maxf(0, _wall_keep - delta)
	_kick_time = maxf(0, _kick_time - delta)
	if grounded:
		_air_jump = 2 if triple_jump else 1
		_kick_at = Vector3.INF
	elif velocity.y > 0.1:
		_coyote = 0
	_jump_buffer = JUMP_BUFFER if cmd.jump and alive else maxf(0, _jump_buffer - delta)
	if _jump_buffer > 0 and alive and _can_kick():
		flat = _wall_jump(flat, wish, run)
		grounded = false
	elif _jump_buffer > 0 and alive and (_coyote > 0 or (_air_jump > 0 and not _wall_ahead(flat))):
		if _coyote > 0:
			velocity.y = 10.65
		else:
			_air_jump -= 1
			velocity.y = maxf(velocity.y, 9.65)
			_effects.burst(global_position, true)
		_jump_buffer = 0
		_coyote = 0
		grounded = false
		_sound("jump")
	# Still pushing at the wall must not undo the jump off it.
	if _kick_time > 0:
		wish -= _kick * minf(0, wish.dot(_kick))
		if wish.length() < 0.05: wish = Vector3.ZERO
	if cmd.dash and alive and dash_cooldown <= 0:
		dash_cooldown = DASH_COOLDOWN
		_dash_time = 0.155
		var direction := wish.normalized() if wish else Vector3.FORWARD.rotated(Vector3.UP, yaw)
		_dash_carry = maxf(flat.length(), run * DASH_CARRY)
		flat = direction * maxf(_dash_carry, DASH_SPEED + run - SPEED)
		if not grounded:
			velocity.y = maxf(velocity.y, 1.0)
		_sound("dash")
	var was_sliding := sliding
	var slope := get_floor_normal() if grounded else Vector3.UP
	sliding = grounded and alive and cmd.slide and _dash_time <= 0 and (flat.length() > 3.0 or slope.y < STEEP)
	# Holding slide in the air readies a grip on faces too steep to walk.
	_set_floor_contact(alive and cmd.slide and _dash_time <= 0)
	if sliding and not was_sliding and _slide_cooldown <= 0:
		flat = flat.normalized() * maxf(flat.length(), run * SLIDE_ENTRY)
		_slide_cooldown = 0.75
	if _dash_time <= 0:
		if sliding:
			# Gravity projected along the ramp accelerates a downhill slide.
			var tangent := Vector3.DOWN.slide(slope)
			var pull := Vector3(tangent.x, 0, tangent.z)
			flat += pull * GRAVITY * (SLIDE_DOWNHILL if pull.dot(flat) >= 0 else SLIDE_UPHILL) * delta
			flat = flat.limit_length(SLIDE_SPEED_LIMIT).move_toward(Vector3.ZERO, (0.6 if slick else SLIDE_DRAG) * delta)
			if wish:
				# Rotate the velocity so carving costs only the normal slide drag.
				var turn := flat.signed_angle_to(wish, Vector3.UP)
				var limit := SLIDE_TURN_RATE * delta
				flat = flat.rotated(Vector3.UP, clampf(turn, -limit, limit))
		elif grounded:
			# Allow a few frames to hop again before applying ground friction.
			if flat.length() > run and _ground_age < 0.068:
				flat = _air_accel(flat, wish, run, delta)
			else:
				flat = flat.move_toward(wish * run, _grip(wish!=Vector3.ZERO,slick) * delta)
		else:
			flat = _air_accel(flat, wish, run, delta)
	_ground_age = _ground_age + delta if grounded else 0.0
	if alive and combat:
		flat = combat.clip_motion(position, flat, delta)
	velocity.x = flat.x
	velocity.z = flat.z
	velocity.y = -0.3 if grounded else maxf(-42, velocity.y - GRAVITY * delta)
	if sliding:
		# Follow the surface at an even pace. If it ends, the climb carries on.
		velocity = _along(flat, slope)
	var before := velocity
	move_and_slide()
	if is_on_wall(): _touch_wall(get_wall_normal(), before)
	if sliding:
		var left := position
		if not is_on_floor(): apply_floor_snap()
		if is_on_floor():
			# Hug a rounded brow, but fly off a lip that drops away.
			if before.y > 0 and before.normalized().dot(get_floor_normal()) > 0.3:
				position = left
				velocity = before
			else: velocity = flat
	elif not grounded and is_on_floor() and cmd.slide and alive:
		# Land on a slope and the fall turns into speed along it.
		var glance := before.slide(get_floor_normal())
		var level := Vector3(glance.x, 0, glance.z)
		if level.length() > 0.1:
			velocity = level.normalized() * minf(glance.length(), maxf(SLIDE_SPEED_LIMIT, flat.length()))
	_recover()

func _touch_wall(normal: Vector3, before: Vector3) -> void:
	if absf(normal.y) > 0.4: return
	_wall = Vector3(normal.x, 0, normal.z).normalized()
	_wall_time = WALL_GRACE
	var level := Vector3(before.x, 0, before.z)
	if _dash_time > 0: level = level.limit_length(_dash_carry)
	if _wall_keep <= 0 or level.length() >= _wall_speed.length():
		_wall_speed = level
		_wall_keep = WALL_GRACE

func _wall_ahead(flat: Vector3) -> bool:
	var hit := KinematicCollision3D.new()
	return test_move(global_transform, flat * WALL_AHEAD, hit) and absf(hit.get_normal().y) <= 0.4

# One kick from each spot until landing, so a single wall cannot be climbed.
func _can_kick() -> bool:
	if _wall_time <= 0: return false
	if _coyote > 0 and (_wall_keep <= 0 or -_wall_speed.dot(_wall) < WALL_FAST): return false
	var moved := Vector2(position.x - _kick_at.x, position.z - _kick_at.z).length()
	return not _kick_at.is_finite() or _wall.dot(_kick) < 0.9 or moved > 6

# Bounce off at the angle of approach, bent toward the stick, at full speed.
func _wall_jump(flat: Vector3, wish: Vector3, run: float) -> Vector3:
	var brought := _wall_speed if _wall_keep > 0 else flat
	var way := brought.bounce(_wall).normalized() + wish.slide(_wall) * 0.6
	way = way.slide(_wall) + _wall * maxf(way.dot(_wall), 0.4)
	velocity.y = maxf(velocity.y, 10.65)
	_kick = _wall
	_kick_at = position
	_kick_time = 0.35
	_wall_time = 0
	_wall_keep = 0
	_jump_buffer = 0
	_coyote = 0
	_dash_time = 0
	_effects.burst(global_position, true)
	_sound("jump")
	return way.normalized() * maxf(brought.length(), run)

# A level velocity turned to run along a surface without changing its speed.
static func _along(flat: Vector3, normal: Vector3) -> Vector3:
	var climb := -(normal.x * flat.x + normal.z * flat.z) / maxf(normal.y, 0.1)
	return (flat + Vector3.UP * climb).normalized() * flat.length()

# Accelerate only along the input axis. Steering across existing velocity
# builds modest speed while a held forward input keeps launch momentum.
func _air_accel(flat: Vector3, wish: Vector3, run: float, delta: float) -> Vector3:
	var direction := wish.normalized()
	var room := run * wish.length() - flat.dot(direction)
	if room <= 0:
		return flat
	var limit := maxf(flat.length(), run * 1.4)
	return (flat + direction * minf(room, 29 * delta)).limit_length(limit)

func _recover() -> void:
	var radial := Vector3(position.x, 0, position.z)
	if position.y < -3:
		var safe := radial.limit_length(Grounds.fence-7)
		var ground:float = game.park.ground_height(safe) if "park" in game and game.park else 0.0
		position = safe + Vector3.UP * (ground+2)
		velocity = -radial.normalized() * 8 + Vector3.UP * 7
		_air_jump = 2 if triple_jump else 1
	elif radial.length() > Grounds.rim:
		var normal := radial.normalized()
		_touch_wall(-normal, velocity)
		position += normal * (Grounds.rim - radial.length())
		velocity -= normal * maxf(0, velocity.dot(normal) + 1.5)

func wand_tip() -> Vector3:
	return global_position + Vector3.UP * 1.3 + aim * 0.55

func _camera_step(delta: float, speed: float, at: Vector3) -> void:
	# Ease speed changes before the wall probe so an impact still retracts instantly.
	var ease := 1.0 - exp(-7 * delta)
	_pull = lerpf(_pull, smoothstep(SPEED, 52, speed), ease)
	speed_lines = lerpf(speed_lines, smoothstep(BREAKTHROUGH_SPEED, 52, speed), ease)
	var target := 0.0
	if sliding and is_on_floor():
		var forward := Vector3.FORWARD.rotated(Vector3.UP, _view_yaw)
		var normal := get_floor_normal()
		var slope := atan2(-forward.dot(normal), normal.y)
		target = clampf(slope * 0.62, -0.38, 0.22) * smoothstep(9, 31, speed)
	_slope_pitch = lerpf(_slope_pitch, target, 1.0 - exp(-5 * delta))
	var view := _view_basis()
	var pivot := at + Vector3.UP * CAMERA_PIVOT
	var offset := view * (CAMERA_REST + CAMERA_PULL * _pull)
	_probe.transform = Transform3D(Basis.IDENTITY, pivot)
	_probe.motion = offset
	var hit := get_world_3d().direct_space_state.cast_motion(_probe)
	var safe := hit[0] if not hit.is_empty() else 1.0
	# Contract immediately for walls, ease back out after rounding a corner.
	_boom = minf(safe, _boom + delta * 3.5)
	camera.global_transform = Transform3D(view, pivot + offset * _boom)
	var kick := clampf((speed - 10) * 0.51, 0, 10)
	camera.fov = lerpf(camera.fov, 68 + kick + 6 * _pull, 1.0 - exp(-9 * delta))
	# Keep the reticle clear in tight quarters. Use separate thresholds
	# for entering and leaving the close view to avoid flicker at edges.
	_costume.visible = _boom * offset.length() > (2.05 if _costume.visible else 2.45)

# Clients place remote wizards from snapshots without collision, so
# is_on_floor() never updates for them. Read the terrain instead.
func _on_ground() -> bool:
	if preview or is_on_floor(): return true
	if local or game.kind != "join": return false
	return absf(velocity.y) < 1.0 or position.y-game.park.ground_height(position) < 0.3

func _process(delta: float) -> void:
	if not _costume:
		return
	var part := Engine.get_physics_interpolation_fraction()
	var at := shown(part)
	if local:
		if not game.controls_enabled():
			_clear_edges()
		_camera_step(delta, Vector2(velocity.x, velocity.z).length(), at)
	if not preview and game.paused and game.kind == "solo":
		return
	if not preview:
		var landed := _last_vy < -3.0 and absf(velocity.y) < 0.6
		if landed:
			_effects.burst(global_position, false)
		_last_vy = velocity.y
		_effects.step(delta, velocity, sliding, hp > 0, at)
		if hp < _last_hp:
			_costume.hurt = 1.0
		_last_hp = hp
	var facing := lerp_angle(_from_yaw, yaw, part) if _from.is_finite() else yaw
	_costume.animate(delta, facing, hp <= 0, velocity, _on_ground(), sliding)
	# animate() sets the standing height. Shift the model off the body from there.
	var upright := Vector3.UP
	if sliding and hp > 0 and "park" in game and game.park: upright = game.park.ground_normal(position)
	_lean = _lean.lerp(upright, 1.0 - exp(-12 * delta)).normalized()
	_costume.basis = Basis(Quaternion(Vector3.UP, _lean)) * _costume.basis
	# The capsule rests on its side on a slope. Lower the feet to meet it.
	_costume.position = _lean * _costume.position.y + (Vector3.UP - _lean) * 0.44 + at - position
