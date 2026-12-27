extends SceneTree

# The driver advances one normal game tick per frame with --fixed-fps 60.
# All measurements use the monotonic clock, never the synthetic delta.
const SEED := 47173
const WARMUP := 120
const SAMPLES := 360

class Session extends "res://main.gd":
	var population := 0

	func _refresh_mouse():
		pass

	func sound(_cue:String):
		pass

	func award(_amount:int):
		pass

	func boost(id:int, impulse:Vector3):
		players[id].velocity += impulse

	func _test(_dt):
		pass

	func _bot_command(p):
		var cmd = _idle(p)
		var phase = (frame + slot(players.find_key(p))*23)
		cmd.move = Vector2(cos(phase*0.029),sin(phase*0.029))
		cmd.dash = phase%81 == 18
		cmd.jump = phase%97 in [12,35]
		cmd.slide = phase%81 > 64
		p.build.held[2] = Vector2i(int(phase/32)%6,1)
		cmd.aim = Vector3(0,-0.18,-1).normalized().rotated(Vector3.UP,phase*0.014)
		return cmd

	func prepare(scenario:String):
		fixed_seed = 0 # the classic park, or every trial would measure a different one
		start_run("solo")
		test_flags = PackedStringArray(["--bot"])
		combat.wave = 0
		combat.rng.seed = SEED
		combat.next_spawn = INF
		if scenario != "movement":
			var args = OS.get_cmdline_user_args()
			population = int(args[2]) if args.size()>2 else 88
			elapsed = 1020
		if scenario == "squad":
			for i in range(1,4): _spawn(i+1,i)
			prizes.update(7)
		for id in order:
			invulnerable[id] = INF
			players[id].build.rng.seed = SEED+slot(id)
			# Keep two fixed Classics and rotate a third automatically in place of the old aimed cast.
			players[id].build.held = [Vector2i([0,3,4,5][slot(id)],1),Vector2i([1,2,0,4][slot(id)],1),Vector2i(0,1)]
			players[id].haste = 2.75
			players[id].power = 2.0

	func prepare_tick():
		var mobs = population
		var spawn_bill = order.size()==4 and combat.round_number==0
		if spawn_bill: mobs -= 1
		while combat.enemies.size() < mobs:
			var pos = combat._spawn_point(combat.serial,combat.rng.randf_range(9,23))
			combat._spawn(combat.serial%4,pos)
		if spawn_bill: combat._spawn_boss(combat.Rules.BILL,combat._spawn_point(0,18))
		players[me]._view_yaw = (frame+1)*0.014
		for id in order:
			if id == me: continue
			inputs[id] = _bot_command(players[id])
			last_input[id] = [frame,frame]

var game:Session
var scenario:String
var started := 0
var samples := {"frame_us":[], "tick_us":[], "encode_us":[], "packet_bytes":[],
	"enemies":[], "shots":[], "fields":[], "draw_calls":[], "primitives":[]}
var memory_start := 0
var memory_peak := 0
var origin:Vector3
var distance := 0.0
var render := false

var done := false

func _initialize():
	call_deferred("_start")

func _start():
	scenario = OS.get_cmdline_user_args()[0]
	render = DisplayServer.get_name() != "headless"
	if render:
		var dimensions = OS.get_cmdline_user_args()[1].split("x")
		root.size = Vector2i(int(dimensions[0]),int(dimensions[1]))
	if scenario not in ["movement","horde","squad"]:
		push_error("Unknown benchmark")
		quit(1)
		return
	seed(SEED)
	game = Session.new()
	root.add_child(game)
	game.set_physics_process(false)
	game.prepare(scenario)
	origin = game.players[1].position

func _physics_process(delta:float) -> bool:
	if game == null or done: return false
	var now = Time.get_ticks_usec()
	if game.frame >= WARMUP:
		if game.frame == WARMUP: memory_start = OS.get_static_memory_usage()
		else:
			samples.frame_us.append(now-started)
			memory_peak = maxi(memory_peak,OS.get_static_memory_usage())
			if render:
				samples.draw_calls.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
				samples.primitives.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	if game.frame == WARMUP+SAMPLES:
		done = true
		_finish() # Quits once the mixer lets go.
		return false
	started = now
	game.prepare_tick()
	var begin = Time.get_ticks_usec()
	game._physics_process(delta)
	var after = Time.get_ticks_usec()
	var pos = game.players[1].position
	distance += pos.distance_to(origin)
	origin = pos
	if game.frame > WARMUP:
		samples.tick_us.append(after-begin)
		samples.enemies.append(game.combat.enemy_count)
		samples.shots.append(game.combat.shots.size())
		samples.fields.append(game.combat.fields.size())
	if scenario=="squad" and game.frame%4==0:
		var encode_start = Time.get_ticks_usec()
		var packet = game._snapshot_packet(game._snapshot_roster(),game.combat.snapshot())
		var encode_us = Time.get_ticks_usec()-encode_start
		if game.frame > WARMUP:
			samples.encode_us.append(encode_us)
			samples.packet_bytes.append(packet.size())
	return false

func _finish():
	# Canvas stretch changes the logical texture size. Read back once after timing.
	var size = root.get_texture().get_image().get_size() if render else Vector2i.ZERO
	var hardware = {
		"os":OS.get_name(), "os_version":OS.get_version(), "arch":Engine.get_architecture_name(),
		"cpu":OS.get_processor_name(), "threads":OS.get_processor_count(),
		"ram_gib":roundi(OS.get_memory_info().get("physical",0)/1073741824.0),
		"godot":Engine.get_version_info().string, "debug":OS.is_debug_build(),
		"display":DisplayServer.get_name(),
		"gpu":RenderingServer.get_video_adapter_name() if render else "",
		"driver":RenderingServer.get_video_adapter_api_version() if render else "",
		"renderer":RenderingServer.get_current_rendering_method() if render else "",
		"width":int(size.x),"height":int(size.y),
		"vsync":DisplayServer.window_get_vsync_mode() if render else -1,
		"msaa":root.msaa_3d if render else -1
	}
	print("WW_BENCH ",JSON.stringify({
		"hardware":hardware,"scenario":scenario,"warmup":WARMUP,"seed":SEED,
		"players":game.players.size(),"bosses":game.combat.round_number,"kills":game.combat.kills,
		"distance_m":distance,"memory_start":memory_start,"memory_peak":memory_peak,
		"samples":samples
	}))
	if game.ui: await game.ui.audio.finish_playback()
	quit(0)
