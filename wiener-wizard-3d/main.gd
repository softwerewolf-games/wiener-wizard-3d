extends Node3D

const PORT := 28462
const PLAYER = preload("res://actors/player.gd")
const PARK = preload("res://arena/park.gd")
const DIRECTOR = preload("res://combat/director.gd")
const UI = preload("res://ui/interface.gd")
const STATS = ["hp", "max_hp", "power", "haste", "speed_mult", "level", "xp", "pending", "revive", "hero", "ail"]
const SPAWNS = [-3.0, -1.0, 1.0, 3.0]
const Book = preload("res://combat/spellbook.gd")
const Build = preload("res://combat/build.gd")
const LEVEL_TIMEOUT := 20.0
const RESUME_DELAY := 3.0
const LEVEL_RESUME := 1.0 # Countdown after a level-up, then as long again unhurt.
const REROLL_TIME := 8.0 # Least time left to read rerolled cards.

var colors = [Color("ffb825"),Color("37edce"),Color("fa618d"),Color("b196ff")]
var players := {}
var order := []
var slots := {}
var me := 1
var host := true
var steam = preload("res://net/steam_room.gd").new()
var party := {} # Peer id to seat, name, wizard and readiness. Outlives each run.
var kind := "solo"
var mode := "menu"

var map_seed := 0
var fixed_seed := -1
var draft := {} # plan for the next park
var draft_seed := 0
var draft_task := -1
var squad_level := 0
var squad_xp := 0
var pending_levels := 0
var offer_kind := "level"
var xp_change := 0.0 # Fractions of XP left over from sharing pickups.
var ticket_change := {} # Peer id to fractions of a ticket from bonuses.
var level_pause := false
var level_timer := 0.0
var waiting_level := false
var level_picks := {} # Peer id to the card they took. Empty while they choose.
var rerolls_used := 0
var busy := {} # Host: peer_id -> {"kind": "chest"|"shrine"|"press", "timer": float, "golden": bool}
var busy_peers := [] # Replicated list of peer_ids currently choosing in a personal modal.
var queued_boons := {} # Host: peer_id -> Array[bool] (true = golden) deferred during a squad level-up.
var chest_reveal := {} # Local client: active chest reveal card payload.
var chest_version := 0
var personal_boon := false # Local client: true when choices are from a personal offer.
var team_paused := false
var paused := false
var paused_by := 0
var resume_countdown := 0.0

var revision := 0
var revisions := {}
var elapsed := 0.0
var endless := false
var choices := []
var combat
var park = PARK.new()
var prizes
var ui
var preview
var inputs := {}
var last_input := {}
var targets := {}
var predictions := {}
var frame := 0
var last_frame := -1
var fragments := {}
const PACKET_SIZE := 1080
var invulnerable := {}
var offers := {}
var connection_time := 0.0
var test_flags := OS.get_cmdline_user_args()
var test_clock := 0.0
var max_players_seen := 0
var move_distance := 0.0
var last_pos := Vector3.ZERO
var peak_kills := 0
var peak_level := 0
var peak_height := 0.0

const Progress = preload("res://progression.gd")
var profile = Progress.new()
const RunLog = preload("res://run_log.gd")
var run_log:RunLog # Host only, while a run is being recorded.
var started := false
var debug_run := false
var heat := 0

func _ready():
	if "--bot" in test_flags and "--join" in test_flags:
		profile.apply({"acid_spray":300})
		profile.hero = 1
	elif get_tree().current_scene==self and "--bot" not in test_flags:
		profile.restore()
	add_child(park)
	multiplayer.server_relay = false
	_show_preview()
	ui = UI.new()
	add_child(ui)
	ui.setup(self)
	multiplayer.peer_disconnected.connect(_peer_left)
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(_failed)
	multiplayer.server_disconnected.connect(_failed)
	steam.setup(self)
	for option in test_flags:
		if option in ["--solo","--host","--join"]:
			start_run(option.substr(2))
			break
	if get_tree().current_scene==self and DisplayServer.get_name()!="headless":
		_warm_up()
		if "--bot" not in test_flags: _draft_layout()

func _warm_up():
	var warmup := preload("res://combat/fx/warmup.gd").new()
	add_child(warmup) # Stays, because it keeps the compiled shaders alive.
	warmup.run()

func _process(dt):
	steam.update()
	if run_log and mode=="playing" and not is_frozen(): run_log.frame(dt)

# Only the host sees everything, so only the host records.
func _record():
	var folder := RunLog.folder()
	if not host or run_log or not folder: return
	run_log = RunLog.new(self,folder)
	combat.run_log = run_log

func _stop_recording(result:String):
	if not run_log: return
	run_log.finish(result)
	run_log = null
	if is_instance_valid(combat): combat.run_log = null

func _exit_tree():
	_finish_draft()
	_stop_recording("closed")
	profile.save()
	if steam.active:
		if steam.peer: steam.peer.close()
		steam.stop()

func _show_preview():
	preview = preload("res://ui/preview.gd").new()
	preview.position = Vector3(4,0,22)
	preview.position.y = park.ground_height(preview.position)
	add_child(preview)
	preview.show_crew(profile.hero)

func slot(id:int) -> int:
	return slots.get(id,0)

func is_busy(id:int) -> bool:
	if host: return busy.has(id)
	if id == me: return not chest_reveal.is_empty() or (not choices.is_empty() and personal_boon)
	return id in busy_peers

func all_alive_busy() -> bool:
	var any_alive := false
	for id in order:
		var p = players.get(id)
		if p and p.hp > 0:
			any_alive = true
			if not busy.has(id): return false
	return any_alive

func is_frozen() -> bool:
	return resume_countdown > 0.0 or _waiting_for_players()

func _waiting_for_players() -> bool:
	if team_paused or paused or level_pause:
		return true
	if host:
		return not busy.is_empty() and all_alive_busy()
	return players.size() <= 1 and (not chest_reveal.is_empty() or not choices.is_empty())

func start_run(style:String, address:String=""):
	if mode != "menu": return
	kind = style
	host = style != "join"
	if style != "solo":
		var peer = ENetMultiplayerPeer.new()
		var error = peer.create_server(PORT,3) if host else peer.create_client(address.strip_edges() if not address.strip_edges().is_empty() else "127.0.0.1", PORT)
		if error != OK:
			toast("Cannot open port %s" % PORT if host else "Check the host address")
			return
		multiplayer.multiplayer_peer = peer
	if not host:
		mode = "connecting"
		connection_time = 0
		return
	if style=="solo":
		_begin(_deal_layout())
		_spawn(1,0)
		return
	open_party()
	if "--bot" in test_flags: launch_party()

func _deal_layout() -> Dictionary:
	if fixed_seed >= 0: map_seed = fixed_seed
	elif "--bot" in test_flags: map_seed = 0
	else: return _take_draft()
	return {}

# Drawing a park takes up to a few seconds, so the next one is always being
# drawn in the background. Laying out a finished plan is quick.
func _draft_layout():
	if draft_task>=0: return
	draft_seed = randi_range(1,999999)
	draft_task = WorkerThreadPool.add_task(func(): draft = preload("res://arena/grounds.gd").new(draft_seed).plan(),false,"Draw the next park")

func _take_draft() -> Dictionary:
	_draft_layout()
	_finish_draft()
	map_seed = draft_seed
	return draft

func _finish_draft():
	if draft_task<0: return
	WorkerThreadPool.wait_for_task_completion(draft_task)
	draft_task = -1

func _begin(plan := {}):
	debug_run = false
	profile.payout = 0
	heat = profile.heat if host else 0
	squad_level = 0
	squad_xp = 0
	xp_change = 0.0
	pending_levels = 0
	level_pause = false
	level_timer = 0.0
	waiting_level = false
	level_picks = {}
	rerolls_used = 0
	busy.clear()
	busy_peers.clear()
	queued_boons.clear()
	chest_reveal = {}
	chest_version = 0
	personal_boon = false
	offer_kind = "level"
	ticket_change.clear()
	team_paused = false
	paused = false
	paused_by = 0
	resume_countdown = 0.0
	park.rebuild(map_seed,plan)
	if host and map_seed!=0: _draft_layout()
	park.set_mood(1)
	if is_instance_valid(preview):
		preview.queue_free()
	preview = null
	mode = "playing"
	me = multiplayer.get_unique_id()
	combat = DIRECTOR.new()
	combat.terrain = park.ground_height
	add_child(combat)
	combat.setup(self)
	combat.wave = 1
	if heat==4: combat.spawn_interval = 0.67
	prizes = preload("res://arena/prizes.gd").new()
	combat.add_child(prizes)
	prizes.setup(self)

func _connected():
	if mode != "connecting": return
	me = multiplayer.get_unique_id()
	refresh_seat()

func _failed():
	if mode == "menu": return
	var online = steam.active
	leave()
	toast("Steam connection failed. Check the code and available seats." if online else "Connection lost. Check the host address and UDP port %d." % PORT)

func leave():
	if host and started and mode=="playing": _credit()
	_stop_recording("quit")
	_end_run()
	mode = "menu"
	if kind != "solo" and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	steam.stop()
	party.clear()
	frame = 0
	last_frame = -1
	me = 1
	kind = "solo"
	host = true
	_refresh_mouse()

# Clear the run but keep the party. Frame numbers keep counting up so that late
# packets from the old run are never mistaken for the next one.
func _end_run():
	started = false
	level_pause = false
	level_timer = 0.0
	waiting_level = false
	team_paused = false
	paused = false
	resume_countdown = 0.0
	squad_level = 0
	squad_xp = 0
	xp_change = 0.0
	pending_levels = 0
	busy.clear()
	busy_peers.clear()
	queued_boons.clear()
	chest_reveal = {}
	chest_version = 0
	personal_boon = false
	ticket_change.clear()
	revisions.clear()
	revision = 0
	profile.save()
	for p in players.values(): p.queue_free()
	for d in [players,slots,inputs,last_input,targets,predictions,invulnerable,offers]: d.clear()
	order.clear()
	choices = []
	if is_instance_valid(combat): combat.queue_free()
	combat = null
	prizes = null
	fragments.clear()
	elapsed = 0
	endless = false
	park.set_mood(1)
	if not is_instance_valid(preview): _show_preview()

func _spawn(id:int,index:int,hero:=0,available:=-1,ranks:=PackedByteArray()):
	if players.has(id): return
	var p = PLAYER.new()
	players[id] = p
	slots[id] = index
	order.append(id)
	order.sort_custom(func(a,b): return slot(a)<slot(b))
	add_child(p)
	p.add_to_group("wizard")
	p.setup(self,id,index,id == me)
	p.position = Vector3(SPAWNS[index],park.ground_height(Vector3(SPAWNS[index],0,6))+0.15,6)
	if id==me: p.equip(profile.hero,profile.available())
	else: p.equip(hero,available)
	if id==me: ranks = profile.ranks()
	if ranks.size()==Progress.PRIZES.size():
		p.ranks = ranks
		p.max_hp += 0.6*ranks[Progress.PADDING]
		p.hp = p.max_hp
		p.speed_mult += 0.005*ranks[Progress.RAIL]
		if host:
			p.build.tickets += 2 * ranks[Progress.FLOAT_XP]
	p.triple_jump = bool(prizes.collected & 2)
	if host:
		invulnerable[id] = elapsed + 3.0
		if id != 1:
			p.level = squad_level
			p.xp = squad_xp
			p.power += maxf(0, squad_level - 2) * 0.1
	if run_log: run_log.about("join",id,run_log._wizard(id))
	_refresh_mouse()

func _member(index:int,label:String,hero:int,badges:int,disabled:int,ranks:PackedByteArray) -> Dictionary:
	label = label.strip_escapes().strip_edges().left(20)
	return {"slot":index,"name":label if label else "Player %d"%(index+1),"ready":false,
		"hero":hero if Progress.valid(hero,badges) else 0,"badges":badges,"disabled":disabled,"ranks":ranks}

func open_party():
	me = multiplayer.get_unique_id()
	mode = "lobby"
	refresh_seat()
	_refresh_mouse()

# Tell the party which wizard we bring. Call again after changing it.
func refresh_seat():
	var seat := [steam.player_name(),profile.hero,profile.earned_mask(),profile.disabled,profile.ranks()]
	if host:
		party[1] = _member.callv([0]+seat)
		_share_party()
	else: _request_seat.rpc_id.callv([1]+seat)

@rpc("any_peer","reliable")
func _request_seat(label:String,hero:int,badges:int,disabled:int,ranks:PackedByteArray):
	var id = multiplayer.get_remote_sender_id()
	if not host or mode=="menu": return
	var fresh := not party.has(id)
	if (fresh and party.size()>=4) or ranks.size()!=Progress.PRIZES.size() or Array(ranks).any(func(n): return n>5):
		multiplayer.multiplayer_peer.disconnect_peer(id)
		return
	var index := 0
	if fresh:
		while party.values().any(func(m): return m.slot==index): index += 1
	else: index = party[id].slot
	var member := _member(index,label,hero,badges,disabled,ranks)
	if not fresh: member.ready = party[id].ready
	party[id] = member
	_share_party()
	if not fresh: return
	toast("%s joined the party" % member.name)
	if mode=="playing": _join_run(id)

func _share_party():
	if not host: return
	var rows := []
	for id in party: rows.append([id,party[id].slot,party[id].name,party[id].hero,party[id].ready])
	for id in party:
		if id!=1: _party_state.rpc_id(id,rows,mode=="lobby")

@rpc("authority","reliable")
func _party_state(rows:Array,gathered:bool):
	if host or mode=="menu": return
	party.clear()
	for row in rows: party[row[0]] = {"slot":row[1],"name":row[2],"hero":row[3],"ready":row[4]}
	if mode=="connecting": mode = "lobby"
	elif gathered and mode!="lobby":
		_end_run()
		mode = "lobby"
		refresh_seat() # The run may have unlocked something.
	_refresh_mouse()

func set_ready(want:bool):
	if mode=="lobby" and not host: _set_ready.rpc_id(1,want)

@rpc("any_peer","reliable")
func _set_ready(want:bool):
	var id := multiplayer.get_remote_sender_id()
	if not host or not party.has(id): return
	party[id].ready = want
	_share_party()

func launch_party():
	if not host or mode!="lobby": return
	_begin(_deal_layout())
	_spawn(1,0)
	for id in party:
		if id!=1: _join_run(id)

# The whole party comes back to the lobby, ready for another run.
func return_to_party():
	if not host or kind!="host" or mode not in ["playing","victory","defeat"]: return
	if started and mode=="playing": _credit()
	_end_run()
	mode = "lobby"
	for member in party.values(): member.ready = false
	refresh_seat()
	_refresh_mouse()

func _join_run(id:int):
	var member:Dictionary = party[id]
	var available = Progress.unlocked(member.badges)
	if Progress.count(available & ~member.disabled)>=12: available &= ~member.disabled
	_launch.rpc_id(id,map_seed,park.grounds.plan(),heat,combat.stage,combat.stage_start,frame)
	_spawn(id,member.slot,member.hero,available,member.ranks)
	if team_paused:
		_sync_pause.rpc_id(id,true,paused_by,0.0)
	if level_pause:
		offers[id] = _deal(players[id])
		level_picks[id] = ""
		_send_level_offer(id, false)
		_share_picks()

@rpc("authority","reliable")
func _launch(layout:int,plan:Dictionary,heat_val:int,stage:int,start:float,tick:int):
	if host or mode!="lobby": return
	map_seed = layout
	_begin(plan)
	heat = heat_val
	if stage!=combat.stage:
		combat.enter_stage(stage,start)
		park.set_mood(stage)
	last_frame = maxi(last_frame,tick)
	connection_time = 0.0
	_refresh_mouse()

func _peer_left(id):
	if not host: return
	if party.has(id):
		toast("%s left the party" % party[id].name)
		party.erase(id)
		_share_party()
	if not players.has(id): return
	if run_log: run_log.about("leave",id)
	combat.chains.forget(id)
	players[id].queue_free()
	for d in [players,slots,inputs,last_input,targets,invulnerable,offers]: d.erase(id)
	order.erase(id)
	revisions.erase(id)
	level_picks.erase(id)
	busy.erase(id)
	queued_boons.erase(id)
	ticket_change.erase(id)
	if level_pause:
		_share_picks()
		_check_level_done()

func _wants_capture() -> bool:
	return mode == "playing" and not _waiting_for_players() and choices.is_empty() and chest_reveal.is_empty() and not waiting_level and players.has(me) and players[me].hp > 0

func controls_enabled() -> bool:
	return resume_countdown <= 0.0 and _wants_capture()

func _refresh_mouse():
	# Recapture when the last menu closes. Ignore mouse motion until play resumes.
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if _wants_capture() else Input.MOUSE_MODE_VISIBLE

func _input(event):
	if (event is InputEventKey and event.is_action_pressed("ui_cancel")) or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_START and event.pressed):
		if mode=="playing" and (level_pause or not choices.is_empty() or not chest_reveal.is_empty() or waiting_level): return
		elif mode=="playing":
			request_pause(not (team_paused or paused))
		elif mode in ["connecting","password"]: leave()
		get_viewport().set_input_as_handled()

func request_pause(want:bool):
	if mode != "playing": return
	if host: _set_team_pause(want, slot(me))
	else: _rpc_request_pause.rpc_id(1, want)

@rpc("any_peer","reliable")
func _rpc_request_pause(want:bool):
	if not host or mode != "playing": return
	var id := multiplayer.get_remote_sender_id()
	if players.has(id):
		_set_team_pause(want, slot(id))

func _set_team_pause(want:bool, by_slot:int):
	if want:
		team_paused = true
		paused = true
		paused_by = by_slot
		resume_countdown = 0.0
	else:
		if not team_paused and not paused: return
		team_paused = false
		paused = false
		resume_countdown = RESUME_DELAY
	if kind == "host":
		for id in order:
			if id != 1: _sync_pause.rpc_id(id, team_paused, paused_by, resume_countdown)
	_refresh_mouse()

@rpc("authority","reliable")
func _sync_pause(is_paused:bool, by_slot:int, countdown:float):
	team_paused = is_paused
	paused = is_paused
	paused_by = by_slot
	resume_countdown = countdown
	_refresh_mouse()

func resume():
	request_pause(false)

static func supports_debug_loadout(platform:String,debug:bool,internal:bool) -> bool:
	# Dropbox playtests use the standard Windows release.
	return platform=="Windows" or debug or internal

func can_debug_loadout() -> bool:
	return host and kind=="solo" and mode=="playing" and paused and not level_pause and players.has(me) \
		and supports_debug_loadout(OS.get_name(),OS.is_debug_build(),OS.has_feature("internal"))

# Local only. Never route these edits through trade() or the upgrade RPC.
func debug_loadout(item:bool,code:int,delta:int,tome:=false) -> bool:
	if not can_debug_loadout() or delta not in [-1,1]: return false
	var p = players[me]
	var previous_hp:float = p.hp
	if run_log: run_log.about("debug",me,{"item":item,"tome":tome,"code":code,"change":delta})
	if tome:
		if not p.build.tomes.change(p,code,delta,true): return false
		combat.chains.forget(me)
	elif item:
		if not p.build.debug_item(p,code,delta): return false
	else:
		if not p.build.debug_spell(p,code,delta,combat.automatic.get(me,[])): return false
		if code<0 and delta<0: combat.fusion.cancel(me,-1-code)
	# Removing max health or a Gristle set must not kill a wounded wizard.
	if previous_hp<=0: p.hp = 0.0
	elif p.hp<=0: p.hp = minf(1.0,previous_hp)
	debug_run = true
	return true

func _idle(p) -> Dictionary:
	return {"move":Vector2.ZERO,"aim":p.aim,"jump":false,"dash":false,"slide":false,"cast":0,"interact":false}

func _physics_process(dt):
	# Remember the last tick, even while play is held, so frames drawn between
	# ticks can blend towards the new one.
	for actor in players.values(): actor.hold()
	if host and combat: combat.hold()
	if "--bot" in test_flags:
		_test(dt)
	if mode in ["connecting","password"] or (mode == "playing" and not players.has(me)):
		connection_time += dt
		if connection_time > (35 if steam.active else 9): _failed()
		return
	if mode != "playing": return

	# Resume on the tick that clears the overlay. Three seconds of 60 Hz
	# subtractions can leave a tiny positive remainder and cost another tick.
	if resume_countdown > 0.0 and not (team_paused or paused):
		resume_countdown = maxf(0.0, resume_countdown - dt)
		if is_zero_approx(resume_countdown): resume_countdown = 0.0
	if team_paused or paused or resume_countdown > 0.0:
		if host and kind == "host":
			frame += 1
			if frame % 4 == 0: _broadcast()
		return
	if level_pause:
		if host:
			level_timer = maxf(0.0, level_timer - dt)
			if level_timer <= 0.0:
				for id in offers.keys():
					_timeout_pick(id)
			if kind == "host":
				frame += 1
				if frame % 4 == 0: _broadcast()
		return
	if offer_kind=="press": level_timer = maxf(0.0,level_timer-dt)
	if host and not busy.is_empty() and all_alive_busy():
		_step_busy_timers(dt)
		if kind == "host":
			frame += 1
			if frame % 4 == 0: _broadcast()
		return
	if not host and players.size() <= 1 and (not chest_reveal.is_empty() or not choices.is_empty()):
		return

	if not started:
		started = true
		_progress({"runs":1,"wave":1})
		_record()
	frame += 1
	var p = players[me]
	var cmd = p.read_input(dt)
	if not controls_enabled(): cmd = _idle(p)
	elif "--bot" in test_flags: cmd = _bot_command(p)
	if not host:
		_command.rpc_id(1,frame,cmd.move,cmd.aim,cmd.jump,cmd.dash,cmd.slide,cmd.cast,cmd.get("interact",false))
		if not is_busy(me):
			p.simulate(dt,cmd)
			predictions[frame] = p.position
			predictions.erase(frame-180)
		for id in targets:
			if players.has(id) and id != me:
				players[id].position = players[id].position.lerp(targets[id],minf(1,dt*18))
		return
	elapsed += dt
	_step_busy_timers(dt)
	inputs[me] = cmd
	for id in order:
		var actor = players[id]
		if busy.has(id):
			inputs[id] = _idle(actor)
			continue
		if not inputs.has(id) or actor.hp <= 0 or (id != me and frame - last_input.get(id,[0,0])[1] > 20):
			inputs[id] = _idle(actor)
		var dash_ready = actor.dash_cooldown <= dt
		var previous = actor.position
		actor.simulate(dt,inputs[id])
		if actor.hp>0:
			var r = actor.ranks
			var regen = 0.4*r[Progress.COOKER]+actor.build.stats.get("Regen",0)*0.1
			if regen: combat.heal(id,dt*regen,true,"regeneration")
			var moved = Vector2(actor.position.x-previous.x,actor.position.z-previous.z).length()
			actor.deeds.distance = actor.deeds.get("distance",0.0)+moved
			if moved<0.001: actor.deeds.still = actor.deeds.get("still",0.0)+dt
		if (prizes.collected & 4) and dash_ready and actor.dash_cooldown > dt:
			combat.dash_fire(actor.position,actor.power,id)
	prizes.step(dt, inputs)
	if elapsed >= 22.0 and elapsed - dt < 22.0 and not players.values().any(func(a): return a.build.chests_opened > 0):
		_announce("Loot the fairground, find the Last Call Bell and beat The Cook to reach stage 2!")
	combat.tick(dt,inputs)
	if combat.damage_dealt>0:
		var spilled:float = combat.gravy.spilled
		for id in players:
			var bite:float = 0.005*players[id].ranks[Progress.BITE]
			if not bite: continue
			combat.heal(id,(combat.damage_dealt-spilled)*bite,true,"Bite Back prize")
			# A gravy blast still feeds its wizard, but not the boat.
			if spilled: combat.heal(id,spilled*bite,false,"Bite Back prize")
		combat.gravy.spilled = 0.0
		combat.damage_dealt = 0.0
	for c in inputs.values():
		c.jump = false
		c.dash = false
		c.cast = 0
		c.interact = false
	if run_log: run_log.tick(dt)
	if mode=="playing": _revives(dt)
	if frame%60==0 or mode!="playing": _credit()
	if kind == "host" and (frame % 4 == 0 or mode != "playing"): _broadcast()

@rpc("any_peer","call_remote","unreliable_ordered",1)
func _command(seq:int,move:Vector2,aim:Vector3,jump:bool,dash:bool,slide:bool,cast:int,interact:bool=false):
	var id = multiplayer.get_remote_sender_id()
	if not host or not players.has(id) or not move.is_finite() or not aim.is_finite() or aim.length_squared()<0.01: return
	if seq <= last_input.get(id,[0,0])[0]: return
	last_input[id] = [seq,frame]
	var prev = inputs.get(id,{})
	inputs[id] = {
		"move":move.limit_length(),
		"aim":aim.normalized(),
		"jump":jump or prev.get("jump",false),
		"dash":dash or prev.get("dash",false),
		"slide":slide,
		"cast":(cast & 3) | prev.get("cast",0),
		"interact":interact or prev.get("interact",false),
	}

func _snapshot_roster() -> Dictionary:
	var roster = {}
	for id in order:
		var p = players[id]
		var values = []
		for field in STATS: values.append(p.get(field))
		var kit = p.build
		var loadout := [kit.held,kit.tickets,combat.wave,combat.wave_ticks,kit.loot,kit.stats,
			p.ranks,kit.aimed,kit.chests_opened,kit.tomes.packed()]
		roster[id] = [slot(id),p.position,p.velocity,p.aim,p.yaw,p.sliding,loadout,values,last_input.get(id,[0])[0]]
	return roster

func _snapshot_packet(roster:Dictionary,world:Array) -> PackedByteArray:
	return var_to_bytes([elapsed,roster,world,endless,prizes.state(),busy.keys(),level_timer,combat.rush_bonus,combat.last_call,combat.stage,combat.stage_start,combat.spice]).compress(FileAccess.COMPRESSION_DEFLATE)

func _broadcast():
	if players.size()<2: return
	var roster = _snapshot_roster()
	var world = combat.snapshot()
	var packet = _snapshot_packet(roster,world)
	var pieces = ceili(float(packet.size())/PACKET_SIZE)
	for id in order:
		if id != 1:
			if mode == "playing":
				for i in pieces:
					_receive.rpc_id(id,frame,i,pieces,packet.slice(i*PACKET_SIZE,(i+1)*PACKET_SIZE))
			else: _settle.rpc_id(id,frame,elapsed,roster,world,mode)

@rpc("authority","reliable")
func _settle(tick,time,roster,world,result):
	if tick < last_frame or not is_instance_valid(combat): return
	_sync(tick,time,roster,world,endless)
	_finish(result)

@rpc("authority","call_remote","unreliable",2)
func _receive(tick:int,idx:int,total:int,part:PackedByteArray):
	if host or tick <= last_frame or not is_instance_valid(combat): return
	for key in fragments.keys():
		if key < tick - 16: fragments.erase(key)
	if not fragments.has(tick): fragments[tick] = {}
	var parts:Dictionary = fragments[tick]
	parts[idx] = part
	if parts.size() != total: return
	var buffer = PackedByteArray()
	for i in total: buffer.append_array(parts[i])
	fragments.erase(tick)
	var data = bytes_to_var(buffer.decompress_dynamic(65536,FileAccess.COMPRESSION_DEFLATE))
	# Snapshots from the last stage can still be in flight.
	if data is Array and data.size() >= 12 and data[9]==combat.stage:
		_sync(tick,data[0],data[1],data[2],data[3])
		prizes.apply_state(data[4])
		busy_peers = data[5] if data[5] is Array else []
		if offer_kind!="press": level_timer = data[6]
		combat.rush_bonus = data[7]
		combat.last_call = data[8]
		combat.stage_start = data[10]
		combat.spice = data[11]

func _sync(tick:int,time:float,roster:Dictionary,world:Array,loop:bool):
	if host or tick <= last_frame or not roster.has(me): return
	last_frame = tick
	elapsed = time
	endless = loop
	if mode == "victory" and loop:
		mode = "playing"
		_refresh_mouse()
	for id in players.keys():
		if not roster.has(id):
			players[id].queue_free()
			players.erase(id)
			slots.erase(id)
			order.erase(id)
			targets.erase(id)
	for id in roster:
		var row = roster[id]
		var fresh = not players.has(id)
		if fresh: _spawn(id,row[0])
		var p = players[id]
		var was_alive = p.hp > 0
		for i in STATS.size(): p.set(STATS[i],row[7][i])
		p.build.held = row[6][0]
		p.build.tickets = row[6][1]
		# Use the host's ranks for the prices shown beside chests and rerolls.
		if row[6][6] is PackedByteArray: p.ranks = row[6][6]
		p.build.aimed = row[6][7]
		combat.wave = row[6][2]
		combat.wave_ticks = row[6][3]
		p.build.loot = row[6][4]
		p.build.stats = row[6][5]
		if row[6].size() > 8: p.build.chests_opened = row[6][8]
		if row[6].size()>9: p.build.tomes.sync(row[6][9])
		if fresh or id != me:
			targets[id] = row[1]
			if fresh: p.position = row[1]
			p.velocity = row[2]
			p.aim = row[3]
			p.yaw = row[4]
			p.sliding = row[5]
		elif not is_frozen():
			if predictions.has(row[8]):
				var offset:Vector3 = row[1] - predictions[row[8]]
				var correction = offset if offset.length()>2.0 else offset * 0.35
				p.position += correction
				for k in predictions:
					if k >= row[8]: predictions[k] += correction
				if offset.length() > 2.0: p.velocity = row[2]
			elif p.position.distance_to(row[1]) > 2.0:
				p.position = row[1]
				p.velocity = row[2]
		if id == me and (fresh or was_alive != (p.hp>0)):
			if not fresh: sound("revive" if p.hp>0 else "down")
			_refresh_mouse()
	combat.apply_snapshot(world)

func boost(id:int,impulse:Vector3):
	if not host or not players.has(id): return
	players[id].velocity += impulse
	if id != 1: _impulse.rpc_id(id,impulse)

@rpc("authority","reliable")
func _impulse(v:Vector3):
	if players.has(me): players[me].velocity += v

func hurt(id:int,amount:float,impulse:Vector3=Vector3.ZERO,grace:float=0.45) -> bool:
	if not host or not players.has(id) or busy.has(id) or elapsed < invulnerable.get(id,0.0): return false
	var p = players[id]
	if p.hp <= 0: return false
	var dodge = 0.005*p.ranks[Progress.APRON]+0.01*p.build.stats.get("Dodge",0)
	if dodge and combat.rng.randf()<minf(0.8,dodge):
		if run_log: run_log._tally(id).dodged += 1
		return false
	amount = maxf(0,(amount+(2 if heat>=1 else 0))*combat.threat()-0.2*p.ranks[Progress.CRUST]-p.build.stats.get("Armour",0))
	p.deeds.hits = p.deeds.get("hits",0)+1
	var before:float = p.hp
	p.hp = maxf(0,p.hp-amount)
	if p.hp<=0 and not p.saved_once and p.ranks[Progress.WIND]:
		p.saved_once = true
		p.hp = p.ranks[Progress.WIND]
	if run_log: run_log.struck(id,before-p.hp,combat.menace)
	combat.arsenal.on_hurt(combat,id,p)
	invulnerable[id] = elapsed + grace+p.ranks[Progress.FEET]/60.0
	if impulse: boost(id,impulse)
	if id == me: sound("hit" if p.hp > 0 else "down")
	if p.hp <= 0:
		_refresh_mouse()
		_announce("Wizard %d down! Stay close to revive." % (slot(id)+1))
	return true

# Ground wears a wizard down without the knockback or grace period of a hit.
# Wizards shrug off half, and resistance adds to that up to 85%.
func scald(id:int,amount:float):
	if not host or not players.has(id) or busy.has(id) or elapsed < invulnerable.get(id,0.0): return
	var p = players[id]
	if p.hp<=0: return
	var before:float = p.hp
	p.hp = maxf(0,p.hp-amount*(1-minf(0.85,0.5+0.01*p.build.stats.get("FireResistance",0))))
	if run_log: run_log.struck(id,before-p.hp,combat.menace,false)
	if p.hp>0: return
	if id==me: sound("down")
	_refresh_mouse()
	_announce("Wizard %d down! Stay close to revive." % (slot(id)+1))

func _revives(dt):
	var survivors = players.values().filter(func(p): return p.hp>0)
	if survivors.is_empty():
		_finish("defeat")
		return
	for p in players.values():
		if p.hp>0: continue
		var near = survivors.any(func(a): return a.position.distance_to(p.position)<4.0)
		p.revive = maxf(0,p.revive+dt*(0.4 if near else -0.25))
		if p.revive >= 1:
			p.revive = 0
			p.hp = p.max_hp*0.55
			invulnerable[players.find_key(p)] = elapsed+3
			if run_log: run_log.about("revived",players.find_key(p))
			_announce("Back on the bun!")
			sound("revive")
			_refresh_mouse()

func tickets_of(id:int) -> int:
	return players[id].build.tickets if players.has(id) else 0

func add_tickets(id:int, amount:int):
	if not players.has(id) or amount <= 0: return
	var p = players[id]
	p.build.tickets += amount
	p.deeds.tickets = p.deeds.get("tickets", 0) + amount

# An elite pays every Tip Jar owner once, regardless of the killing spell.
func on_elite_defeated():
	for id in order:
		var p = players[id]
		add_tickets(id,p.ranks[Progress.JAR]+p.build.stats.get("EliteTickets",0))

func spend_tickets(id:int, amount:int) -> bool:
	if not players.has(id): return false
	var p = players[id]
	if p.build.tickets < amount: return false
	p.build.tickets -= amount
	return true

# Tuned for ~15-20 chunky level-ups across a 12-minute run.
func need(level:int,actor=null) -> int:
	var bonus = 0 if not actor else actor.ranks[Progress.CUP]
	var base = floori(8.0 + level * 5.5 + level * level * 0.45)
	return maxi(4, floori(base / (1.0 + bonus * 0.005)))

func award(amount:int):
	if not host or mode!="playing": return
	sound("pickup")
	var leader = players.get(1)
	var pay:float = amount * combat.stage_value() / combat.crowding()
	for id in order:
		var p = players[id]
		var frac:float = ticket_change.get(id, 0.0) + pay * (1.0 + 0.005 * p.ranks[Progress.TIPS]) * (1.0 + combat.SPICE_TICKETS * combat.spice)
		# Tiny pickups add up, so a small bonus is never rounded away.
		var gained := floori(frac + 0.0001)
		ticket_change[id] = maxf(0.0, frac - gained)
		add_tickets(id, gained)
	xp_change += pay
	var earned := floori(xp_change + 0.0001)
	xp_change = maxf(0.0, xp_change - earned)
	squad_xp += earned
	var leveled := 0
	var req := need(squad_level, leader)
	while squad_xp >= req:
		squad_xp -= req
		squad_level += 1
		leveled += 1
		req = need(squad_level, leader)
	for id in players:
		var p = players[id]
		p.level = squad_level
		p.xp = squad_xp
		# Count earned levels once, even if the player rerolls or times out.
		if leveled>0 and p.hp>0 and p.ranks[Progress.BUN]:
			combat.heal(id,p.max_hp*0.01*Progress.BUN_HEAL*p.ranks[Progress.BUN]*leveled,true,"Warm Bun")
	if leveled > 0:
		pending_levels += leveled
		if not level_pause: _next_offer()

# A charged shrine pays out immediately to each wizard who charged it.
# In co-op, choosing players enter `busy` so enemies peel off to teammates.
func offer_shrine_boon(chargers:Array, golden:bool):
	if not host: return
	for id in chargers:
		if not players.has(id) or players[id].hp <= 0: continue
		if level_pause or busy.has(id):
			var q:Array = queued_boons.get(id, [])
			q.append(golden)
			queued_boons[id] = q
			continue
		_begin_personal_boon(id, golden)

func _begin_personal_boon(id:int, golden:bool):
	if not players.has(id): return
	var reason := "golden" if golden else "boon"
	busy[id] = {"kind": "shrine", "timer": LEVEL_TIMEOUT, "golden": golden}
	offers[id] = players[id].build.boon_choices(golden)
	_send_level_offer(id, false, reason, false, LEVEL_TIMEOUT)
	_refresh_mouse()

func offer_press(id:int,idx:int) -> bool:
	if not host or level_pause or busy.has(id): return false
	for entry in busy.values():
		if entry.get("station",-1) == idx: return false
	var cards:Array = players[id].build.press_choices()
	if cards.size()<2: return false
	busy[id] = {"kind":"press","station":idx,"timer":LEVEL_TIMEOUT}
	offers[id] = cards
	_send_level_offer(id,false,"press",false,LEVEL_TIMEOUT)
	return true

func _press_action(id:int,action:String,index:int):
	if action=="cancel":
		_end_personal_offer(id)
		return
	if action!="pick" or index<0 or index>=offers[id].size(): return
	var target:int = offers[id][index].code
	var payment:int = prizes.finish_press(id,busy[id].station,target)
	_end_personal_offer(id)
	if payment<0: return
	if id==me: _press_result(target,payment)
	elif kind=="host": _press_result.rpc_id(id,target,payment)

@rpc("authority","reliable")
func _press_result(target:int,payment:int):
	if mode=="playing" and is_instance_valid(ui):
		ui.show_press_result(Build.ITEMS[target][0],Build.ITEMS[payment][0])

func _end_personal_offer(id:int):
	offers.erase(id)
	busy.erase(id)
	invulnerable[id] = maxf(invulnerable.get(id, 0.0), elapsed + 1.0)
	_send_level_offer(id, false, "level", false, 0.0)
	_drain_queued_boon(id)
	_refresh_mouse()

func open_chest_reveal(id:int, reward:Dictionary, chest_kind:int):
	if not host or not players.has(id): return
	revisions[id] = revisions.get(id, 0) + 1
	var payload := reward.duplicate()
	payload["chest_kind"] = chest_kind
	payload["version"] = revisions[id]
	busy[id] = {"kind": "chest", "timer": LEVEL_TIMEOUT, "golden": false}
	if id == me:
		_present_chest(payload)
	else:
		_present_chest.rpc_id(id, payload)
	_refresh_mouse()

@rpc("authority","reliable")
func _present_chest(payload:Dictionary):
	if mode != "playing": return
	chest_reveal = payload
	chest_version = int(payload.get("version", 0))
	if not payload.is_empty():
		sound("upgrade")
		if is_instance_valid(ui):
			ui.arm_chest_reveal()
	_refresh_mouse()

func dismiss_chest():
	if chest_reveal.is_empty(): return
	var ver := chest_version
	chest_reveal = {}
	if host: _end_chest(me, ver)
	else: _rpc_dismiss_chest.rpc_id(1, ver)
	_refresh_mouse()

@rpc("any_peer","reliable")
func _rpc_dismiss_chest(version:int):
	if host: _end_chest(multiplayer.get_remote_sender_id(), version)

func _end_chest(id:int, version:int):
	if not host or not players.has(id): return
	if version >= 0 and revisions.get(id, 0) != version: return
	if busy.get(id, {}).get("kind", "") != "chest": return
	busy.erase(id)
	invulnerable[id] = maxf(invulnerable.get(id, 0.0), elapsed + 1.0)
	if id == me: chest_reveal = {}
	else: _present_chest.rpc_id(id, {})
	_drain_queued_boon(id)
	_refresh_mouse()

func _drain_queued_boon(id:int):
	if level_pause or busy.has(id) or not players.has(id): return
	var q:Array = queued_boons.get(id, [])
	if q.is_empty(): return
	var golden:bool = q.pop_front()
	if q.is_empty(): queued_boons.erase(id)
	else: queued_boons[id] = q
	_begin_personal_boon(id, golden)

func _step_busy_timers(dt:float):
	if busy.is_empty(): return
	for id in busy.keys():
		if not players.has(id):
			busy.erase(id)
			continue
		var entry:Dictionary = busy[id]
		entry.timer = maxf(0.0, float(entry.timer) - dt)
		if entry.timer <= 0.0:
			if entry.kind == "chest":
				_end_chest(id, revisions.get(id, 0))
			elif entry.kind == "press":
				_end_personal_offer(id)
			elif offers.has(id):
				_timeout_pick(id)
			else:
				busy.erase(id)

func _next_offer() -> bool:
	if pending_levels > 0:
		pending_levels -= 1
		_begin_level_up()
		return true
	return false

func _deal(p, reason:String = "level", avoid := []) -> Array:
	if reason=="level": return p.build.level_choices(p, avoid)
	return p.build.boon_choices(reason=="golden", avoid)

# Every boss leaves a chest, final or not.
func on_boss_defeated(pos:Vector3):
	if host: prizes.drop_chest(pos,"boss")

func on_bill_defeated(_pos:Vector3):
	if not host: return
	var bonus:int = 15 * combat.stage_value()
	for id in order:
		add_tickets(id, bonus)
		var p = players[id]
		if p.hp <= 0:
			p.hp = p.max_hp * 0.55
			p.revive = 0
	_announce("Bill defeated! +%d Tickets and a free Gold Chest!" % bonus)

func _begin_level_up(reason := "level"):
	# Move any open personal shrine boons into the queue and close chest reveals
	# (items were already granted on open) so the squad level-up takes clean focus.
	for id in busy.keys():
		var entry:Dictionary = busy[id]
		if entry.kind == "shrine":
			var q:Array = queued_boons.get(id, [])
			q.push_front(bool(entry.get("golden", false)))
			queued_boons[id] = q
		elif entry.kind == "chest":
			if id == me: chest_reveal = {}
			else: _present_chest.rpc_id(id, {})
	busy.clear()
	offer_kind = reason
	level_pause = true
	level_timer = LEVEL_TIMEOUT
	offers.clear()
	level_picks = {}
	for id in order:
		offers[id] = _deal(players[id], reason)
		level_picks[id] = ""
		_send_level_offer(id, false, reason, true, level_timer)
	_share_picks()

func _share_picks():
	if kind != "host": return
	for id in order:
		if id != 1: _show_picks.rpc_id(id, level_picks)

@rpc("authority","reliable")
func _show_picks(picks:Dictionary):
	level_picks = picks

func rerolls_left() -> int:
	return Build.REROLL_LIMIT - rerolls_used

func reroll_price() -> int:
	return Build.level_reroll_cost(rerolls_used, players[me].ranks)

func _reroll(id:int):
	var p = players[id]
	var kit = p.build
	if kit.level_rerolls >= Build.REROLL_LIMIT:
		_notify_peer(id, "No rerolls left this run")
		return
	var cost := Build.level_reroll_cost(kit.level_rerolls, p.ranks)
	if tickets_of(id)<cost:
		_notify_peer(id, "Need %d Tickets to reroll" % cost)
		return
	var is_personal:bool = busy.get(id, {}).get("kind", "") == "shrine"
	var reason:String = ("golden" if busy[id].get("golden", false) else "boon") if is_personal else offer_kind
	var next := _deal(p,reason,offers[id])
	if next.all(func(card): return card in offers[id]):
		_notify_peer(id,"No other choices available")
		return
	if not spend_tickets(id,cost): return
	if run_log: run_log.about("reroll",id,{"why":reason,"offer":offers[id].map(RunLog.card),"cost":cost})
	kit.level_rerolls += 1
	offers[id] = next
	if is_personal:
		busy[id].timer = maxf(float(busy[id].timer), REROLL_TIME)
		_send_level_offer(id, false, reason, false, float(busy[id].timer))
	else:
		level_timer = maxf(level_timer, REROLL_TIME)
		_send_level_offer(id, false, reason, true, level_timer)

func _send_level_offer(id:int, is_waiting:bool, reason:String = "", squad_pause:bool = true, timer:float = -1.0):
	revisions[id] = revisions.get(id, 0) + 1
	var pool:Array = offers.get(id, [])
	var kind_str:String = reason if reason else offer_kind
	var t_val:float = timer if timer >= 0.0 else level_timer
	if id == me:
		_present_level(pool, revisions[id], t_val, is_waiting, squad_pause and level_pause, players[id].build.level_rerolls, kind_str)
	else:
		_present_level.rpc_id(id, pool, revisions[id], t_val, is_waiting, squad_pause and level_pause, players[id].build.level_rerolls, kind_str)

@rpc("authority","reliable")
func _present_level(pool:Array, version:int, timer:float, is_waiting:bool, active:bool, rerolled:int, reason:String):
	if mode != "playing": return
	offer_kind = reason
	rerolls_used = rerolled
	level_pause = active
	personal_boon = not active and not pool.is_empty()
	level_timer = timer
	waiting_level = is_waiting
	choices = pool
	revision = version
	if pool:
		sound("upgrade")
		if is_instance_valid(ui):
			ui.arm_choice_lock()
	_refresh_mouse()

func _check_level_done():
	if not offers.is_empty(): return
	if _next_offer(): return
	level_pause = false
	level_timer = 0.0
	resume_countdown = LEVEL_RESUME
	for id in order:
		# Elapsed holds still during the countdown, so this starts when play does.
		invulnerable[id] = maxf(invulnerable.get(id, 0.0), elapsed + LEVEL_RESUME)
		_send_level_offer(id, false, "level", false, 0.0)
		if kind == "host" and id != 1: _sync_pause.rpc_id(id, team_paused, paused_by, resume_countdown)
	for id in order:
		_drain_queued_boon(id)
	_refresh_mouse()

func choose(index:int):
	if index>=0 and index<choices.size(): trade("pick",index)

func trade(action:String,index:=-1):
	if action=="aim" and players.has(me) and not players[me].build.can_aim(index):
		var kit = players[me].build
		var known = index>=0 and index<kit.held.size()
		toast("Two spells are already aimed" if known and Build.aimable(kit.held[index]) else "This spell always casts itself")
		return
	if host: _act(me,action,index,revision)
	else: _select.rpc_id(1,action,index,revision)

@rpc("any_peer","reliable")
func _select(action:String,index:int,version:int):
	if host: _act(multiplayer.get_remote_sender_id(),action,index,version)

func _timeout_pick(id:int):
	var pick := Build.safe_choice(offers[id])
	if pick<0:
		# No safe selection in this hand. Only the host timeout can do this.
		offers[id] = [Build.Tomes.instant(0)]
		pick = 0
	if run_log: run_log.late = true
	_act(id,"pick",pick,revisions.get(id,0))

func _act(id,action:String,index:int,version:int):
	if mode!="playing" or not players.has(id): return
	var p = players[id]
	if action=="aim": # Allowed from the pause menu anytime.
		p.build.toggle_aim(index)
		return
	if revisions.get(id,0)!=version: return
	if offers.has(id):
		if busy.get(id,{}).get("kind")=="press":
			_press_action(id,action,index)
			return
		if action=="reroll":
			_reroll(id)
			return
		if action!="pick" or index<0 or index>=offers[id].size(): return
		var item = offers[id][index]
		p.build.apply_choice(p, item)
		if run_log:
			var shrine:bool = busy.get(id,{}).get("kind","")=="shrine"
			run_log.picked(id,offers[id],index,("golden" if busy[id].golden else "boon") if shrine else offer_kind)
		if busy.get(id, {}).get("kind", "") == "shrine":
			_end_personal_offer(id)
			return
		offers.erase(id)
		level_picks[id] = item.title
		if offers.is_empty():
			_check_level_done()
		else:
			_send_level_offer(id, true, offer_kind, true, level_timer)
			_share_picks()

func _finish(result):
	if not debug_run and not endless and mode=="playing":
		profile.finish(mini(20,combat.wave),heat,result=="victory",combat.stage-1)
		if result=="defeat": profile.record_character({"deaths":1})
	_stop_recording(result)
	mode = result
	team_paused = false
	paused = false
	resume_countdown = 0.0
	level_pause = false
	waiting_level = false
	choices = []
	offers.clear()
	busy.clear()
	busy_peers.clear()
	queued_boons.clear()
	chest_reveal = {}
	personal_boon = false
	_refresh_mouse()

func win():
	if not host or endless or mode!="playing": return
	if combat.stage<combat.STAGES:
		var bonus:int = prizes.GATE_TICKETS*combat.stage_value()
		for id in order: add_tickets(id, bonus)
		_rally()
		prizes.open_gate()
		if run_log: run_log.note("cleared",{"stage":combat.stage})
		_announce("Stage %d cleared! +%d Tickets. Loot up, then take the gate!" % [combat.stage,bonus])
		return
	combat.record("wins")
	_finish("victory")

# Downed wizards get back up.
func _rally():
	for id in order:
		var p = players[id]
		if p.hp>0: continue
		p.hp = p.max_hp*0.55
		p.revive = 0
		invulnerable[id] = elapsed+3.0
	_refresh_mouse()

func next_stage():
	if not host or mode!="playing" or combat.stage>=combat.STAGES: return
	# Station indices belong to the old park. Abandon any unconfirmed trades.
	for id in busy.keys():
		if busy[id].kind=="press": _end_personal_offer(id)
	_rally()
	for item in combat.drops.values():
		if item.type==combat.Rules.XP: award(item.amount)
	var stage:int = combat.stage+1
	var plan := {}
	if map_seed!=0: plan = _take_draft()
	var layout := map_seed
	if kind=="host":
		for id in order:
			if id!=1: _enter_stage.rpc_id(id,stage,layout,plan,elapsed,frame)
	_enter_stage(stage,layout,plan,elapsed,frame)
	for id in order: invulnerable[id] = elapsed+3.0
	if not level_pause: _next_offer()

# Everyone rebuilds the park from the host's plan and lands back on the plaza.
@rpc("authority","reliable")
func _enter_stage(stage:int,layout:int,plan:Dictionary,time:float,tick:int):
	if mode!="playing": return
	if run_log: run_log.sample() # Keep the last stage out of the next one.
	map_seed = layout
	park.rebuild(map_seed,plan)
	if host and map_seed!=0: _draft_layout()
	park.set_mood(stage)
	combat.enter_stage(stage,time)
	prizes.enter_stage()
	if run_log: run_log.note("stage",{"stage":stage,"park":layout})
	predictions.clear()
	fragments.clear()
	if not host: last_frame = maxi(last_frame,tick)
	for id in order:
		var p = players[id]
		var x:float = SPAWNS[slot(id)]
		p.position = Vector3(x,park.ground_height(Vector3(x,0,6))+0.15,6)
		p.velocity = Vector3.ZERO
		if targets.has(id): targets[id] = p.position
		p.hold()
	last_pos = Vector3.ZERO
	resume_countdown = RESUME_DELAY
	toast("Stage %d" % stage)
	sound("boss")
	_refresh_mouse()

# Send only deltas earned while seated. Reliable delivery precedes the final snapshot.
func _credit():
	if not combat: return
	combat.deeds.wave = mini(20,combat.wave)
	for id in order:
		var delta = combat.deeds.duplicate()
		delta.merge(players[id].deeds)
		players[id].deeds.clear()
		if id==me: _progress(delta)
		elif kind=="host": _progress.rpc_id(id,delta)
	combat.deeds.clear()

@rpc("authority","reliable")
func _progress(delta:Dictionary):
	if debug_run: return
	var rewards = profile.apply(delta)
	profile.record_character(delta)
	if rewards:
		toast("Unlocked  ·  "+", ".join(rewards))
	if rewards or delta.has("runs") or delta.has("wins") or mode!="playing" or frame%600==0:
		profile.save()

func continue_endless():
	if host and mode == "victory":
		mode = "playing"
		endless = true
		for p in players.values():
			p.hp = p.max_hp
			p.revive = 0
		for id in party: # Anyone who joined during the results.
			if not players.has(id): _join_run(id)
		_record()
		_announce("Overtime! Keep zooming — ring the Last Call Bell again anytime.")
		_refresh_mouse()

func fx(data:Array):
	_effect(data)
	if kind == "host" and players.size()>1:
		for i in range(0,data.size(),10):
			_effect.rpc(data.slice(i,i+10))

@rpc("authority","call_remote","unreliable",3)
func _effect(data:Array):
	if is_instance_valid(combat): combat.effect(data)

func sound(cue:String):
	if is_instance_valid(ui): ui.play_sound(cue)

func toast(message:String):
	if is_instance_valid(ui): ui.show_message(message)

func _notify_peer(id:int, message:String):
	if id == me: toast(message)
	elif kind == "host": _notice.rpc_id(id, message)

func _announce(message):
	toast(message)
	if kind=="host": _notice.rpc(message)

@rpc("authority","reliable")
func _notice(message:String): toast(message)

func _bot_command(p):
	var c = _idle(p)
	c.move = Vector2(cos(test_clock*1.4),sin(test_clock*1.4))
	c.aim = Vector3(0,-0.15,-1).normalized()
	c.jump = frame%98==12
	c.dash = frame%100==35
	c.slide = frame%100>80
	c.cast = 3
	c.interact = frame%120==60
	return c

func _test(dt):
	test_clock += dt
	if "--marathon" in test_flags:
		if not chest_reveal.is_empty(): dismiss_chest()
		if choices: choose(0)
		if frame % 3600 == 0 or mode != "playing":
			print("MARATHON ", [mode,elapsed,combat.kills,combat.round_number,combat.boss_name,players[me].hp,players[me].level,players[me].power,players[me].haste])
		if mode != "playing" or elapsed > 1200:
			get_tree().quit(0 if mode == "victory" else 1)
		return
	max_players_seen = maxi(players.size(),max_players_seen)
	if not chest_reveal.is_empty(): dismiss_chest()
	if choices and players.has(me):
		var tome := choices.find_custom(func(card): return card.kind=="tome")
		choose(tome if tome>=0 and players[me].build.tomes.ranks.is_empty() else 0)
	if players.has(me):
		var p = players[me]
		if kind=="join" and frame%30==0 and p.build.aimed[0]<0: trade("aim",0)
		if last_pos != Vector3.ZERO: move_distance += p.position.distance_to(last_pos)
		last_pos = p.position
		peak_height = maxf(peak_height,p.position.y)
		peak_level = maxi(peak_level,p.level)
		peak_kills = maxi(peak_kills,combat.kills)
	if "--capture" in test_flags and frame in [105,300,520]:
		get_viewport().get_texture().get_image().save_png("user://%s-%s.png" % [kind,frame])
	if kind=="join" and last_frame>100 and players.has(me):
		assert(players[me].hero==1 and players[me]._costume._index==1)
		for peer in players:
			if peer!=1: assert(players[peer].hero==1)
	if kind=="join" and test_clock>30 and players.has(me): assert(players[me].build.aimed[0]>=0)
	if test_clock > (39.0 if host else 34.0+slot(me)*0.6):
		print("TEST_SUMMARY ",[kind,mode,me,max_players_seen,move_distance,peak_height,peak_level,peak_kills,last_frame])
		var has_book:bool = players.has(me) and not players[me].build.tomes.ranks.is_empty()
		print("TEST_TOMES ",players[me].build.tomes.ranks if has_book else {})
		var ok = has_book and move_distance>10 and peak_height>1 and peak_level>=1 and peak_kills>0 and (kind=="solo" or max_players_seen==4) and (host or last_frame>100)
		set_physics_process(false)
		leave()
		# Fixed-FPS bots can finish while Godot's real-time mixer still owns a WAV.
		await ui.audio.finish_playback()
		get_tree().quit(0 if ok else 1)
