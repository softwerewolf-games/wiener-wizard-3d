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
var squad_tickets := 0
var squad_level := 0
var squad_xp := 0
var pending_levels := 0
var pending_boons := [] # Charged shrines, true for golden.
var offer_kind := "level"
var ticket_change := 0.0 # Fractions of a ticket from bonuses.
var level_pause := false
var level_timer := 0.0
var waiting_level := false
var level_picks := {} # Peer id to the card they took. Empty while they choose.
var rerolls_used := 0
var team_paused := false
var paused := false
var paused_by := 0
var resume_countdown := 0.0

var browsing := {}
var market := {}
var intermission := false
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
	if get_tree().current_scene==self and DisplayServer.get_name()!="headless": _warm_up()

func _warm_up():
	var warmup := preload("res://combat/fx/warmup.gd").new()
	add_child(warmup) # Stays, because it keeps the compiled shaders alive.
	warmup.run()

func _process(_dt):
	steam.update()

func _exit_tree():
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

func is_frozen() -> bool:
	return team_paused or paused or resume_countdown > 0.0 or level_pause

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
		_deal_layout()
		_begin()
		_spawn(1,0)
		return
	open_party()
	if "--bot" in test_flags: launch_party()

func _deal_layout():
	if fixed_seed >= 0: map_seed = fixed_seed
	elif "--bot" in test_flags: map_seed = 0
	else: map_seed = randi_range(1, 999999)

func _begin():
	debug_run = false
	profile.payout = 0
	heat = profile.heat if host else 0
	squad_tickets = 0
	squad_level = 0
	squad_xp = 0
	pending_levels = 0
	level_pause = false
	level_timer = 0.0
	waiting_level = false
	level_picks = {}
	rerolls_used = 0
	pending_boons.clear()
	offer_kind = "level"
	ticket_change = 0.0
	team_paused = false
	paused = false
	paused_by = 0
	resume_countdown = 0.0
	park.rebuild(map_seed)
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
	intermission = false
	level_pause = false
	level_timer = 0.0
	waiting_level = false
	team_paused = false
	paused = false
	resume_countdown = 0.0
	squad_tickets = 0
	squad_level = 0
	squad_xp = 0
	pending_levels = 0
	browsing.clear()
	market.clear()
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
		if host and id == 1:
			squad_tickets += 2 * ranks[Progress.FLOAT_XP]
	p.build.tickets = squad_tickets
	p.build.wave = mini(20,combat.wave)
	p.triple_jump = bool(prizes.collected & 2)
	if host:
		invulnerable[id] = elapsed + 3.0
		if id != 1:
			p.level = squad_level
			p.xp = squad_xp
			p.power += maxf(0, squad_level - 2) * 0.1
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
	_deal_layout()
	_begin()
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
	_launch.rpc_id(id,map_seed,heat,combat.stage,combat.stage_start,frame)
	_spawn(id,member.slot,member.hero,available,member.ranks)
	if team_paused:
		_sync_pause.rpc_id(id,true,paused_by,0.0)
	if level_pause:
		offers[id] = _deal(players[id])
		level_picks[id] = ""
		_send_level_offer(id, false)
		_share_picks()

@rpc("authority","reliable")
func _launch(layout:int,heat_val:int,stage:int,start:float,tick:int):
	if host or mode!="lobby": return
	map_seed = layout
	_begin()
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
	players[id].queue_free()
	for d in [players,slots,inputs,last_input,targets,invulnerable,offers]: d.erase(id)
	order.erase(id)
	browsing.erase(id)
	revisions.erase(id)
	level_picks.erase(id)
	if level_pause:
		_share_picks()
		_check_level_done()

func controls_enabled() -> bool:
	return mode == "playing" and not is_frozen() and choices.is_empty() and not waiting_level and players.has(me) and players[me].hp > 0

func _refresh_mouse():
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if controls_enabled() else Input.MOUSE_MODE_VISIBLE

func _input(event):
	if (event is InputEventKey and event.is_action_pressed("ui_cancel")) or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_START and event.pressed):
		if mode=="playing" and (level_pause or not choices.is_empty() or waiting_level): return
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

func can_debug_loadout() -> bool:
	return (OS.is_debug_build() or OS.has_feature("internal")) and host and kind=="solo" \
		and mode=="playing" and paused and not level_pause and players.has(me)

# Local only. Never route these edits through trade() or the upgrade RPC.
func debug_loadout(item:bool,code:int,delta:int) -> bool:
	if not can_debug_loadout() or delta not in [-1,1]: return false
	var p = players[me]
	var previous_hp:float = p.hp
	if item:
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

	# Handle team-wide pause, 3-second unpause countdown, and co-op level-up pause.
	# Crucially, we NEVER zero velocity or run actor.simulate() while frozen, so 100%
	# of every wizard's air/slide/dash momentum is preserved on resume.
	if team_paused or paused:
		if host and kind == "host":
			frame += 1
			if frame % 4 == 0: _broadcast()
		return
	if resume_countdown > 0.0:
		resume_countdown = maxf(0.0, resume_countdown - dt)
		if resume_countdown <= 0.0:
			_refresh_mouse()
		if host and kind == "host":
			frame += 1
			if frame % 4 == 0: _broadcast()
		return
	if level_pause:
		if host:
			level_timer = maxf(0.0, level_timer - dt)
			if level_timer <= 0.0:
				for id in offers.keys():
					_act(id, "pick", Build.safe_choice(offers[id]), revisions.get(id, 0))
			if kind == "host":
				frame += 1
				if frame % 4 == 0: _broadcast()
		return

	if not started:
		started = true
		_progress({"runs":1,"wave":1})
	frame += 1
	var p = players[me]
	var cmd = p.read_input(dt)
	if not controls_enabled(): cmd = _idle(p)
	elif "--bot" in test_flags: cmd = _bot_command(p)
	if not host:
		_command.rpc_id(1,frame,cmd.move,cmd.aim,cmd.jump,cmd.dash,cmd.slide,cmd.cast,cmd.get("interact",false))
		p.simulate(dt,cmd)
		predictions[frame] = p.position
		predictions.erase(frame-180)
		for id in targets:
			if players.has(id) and id != me:
				players[id].position = players[id].position.lerp(targets[id],minf(1,dt*18))
		return
	elapsed += dt
	inputs[me] = cmd
	for id in order:
		var actor = players[id]
		if not inputs.has(id) or actor.hp <= 0 or (id != me and frame - last_input.get(id,[0,0])[1] > 20):
			inputs[id] = _idle(actor)
		var dash_ready = actor.dash_cooldown <= dt
		var previous = actor.position
		actor.simulate(dt,inputs[id])
		if actor.hp>0:
			var r = actor.ranks
			var regen = 0.4*r[Progress.COOKER]+actor.build.stats.get("Regen",0)*0.1
			if regen: actor.hp = minf(actor.max_hp,actor.hp+dt*regen)
			var moved = Vector2(actor.position.x-previous.x,actor.position.z-previous.z).length()
			actor.deeds.distance = actor.deeds.get("distance",0.0)+moved
			if moved<0.001: actor.deeds.still = actor.deeds.get("still",0.0)+dt
		if (prizes.collected & 4) and dash_ready and actor.dash_cooldown > dt:
			combat.dash_fire(actor.position,actor.power)
	prizes.step(dt, inputs)
	if elapsed >= 22.0 and elapsed - dt < 22.0 and prizes.chests_opened == 0:
		_announce("Loot the fairground, find the Last Call Bell and beat The Cook to reach stage 2!")
	combat.tick(dt,inputs)
	if combat.damage_dealt>0:
		for actor in players.values():
			if actor.hp>0 and actor.ranks[Progress.BITE]:
				actor.hp = minf(actor.max_hp,actor.hp+combat.damage_dealt*0.005*actor.ranks[Progress.BITE])
		combat.damage_dealt = 0.0
	for c in inputs.values():
		c.jump = false
		c.dash = false
		c.cast = 0
		c.interact = false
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
		roster[id] = [slot(id),p.position,p.velocity,p.aim,p.yaw,p.sliding,[p.build.held,squad_tickets,combat.wave,combat.wave_ticks,p.build.loot,p.build.stats,p.build.tray,p.build.aimed],values,last_input.get(id,[0])[0]]
	return roster

func _snapshot_packet(roster:Dictionary,world:Array) -> PackedByteArray:
	return var_to_bytes([elapsed,roster,world,endless,prizes.state(),squad_tickets,level_timer,combat.rush_bonus,combat.last_call,combat.stage,combat.stage_start,combat.spice]).compress(FileAccess.COMPRESSION_DEFLATE)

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
		squad_tickets = data[5]
		level_timer = data[6]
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
		p.build.tray = row[6][6]
		p.build.aimed = row[6][7]
		combat.wave = row[6][2]
		combat.wave_ticks = row[6][3]
		p.build.loot = row[6][4]
		p.build.stats = row[6][5]
		p.build.wave = mini(20,combat.wave)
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
	if not host or not players.has(id) or elapsed < invulnerable.get(id,0.0): return false
	var p = players[id]
	if p.hp <= 0: return false
	var dodge = 0.005*p.ranks[Progress.APRON]+0.01*p.build.stats.get("Dodge",0)
	if dodge and combat.rng.randf()<minf(0.8,dodge): return false
	amount = maxf(0,(amount+(2 if heat>=1 else 0))*combat.threat()-0.2*p.ranks[Progress.CRUST]-p.build.stats.get("Armour",0))
	p.deeds.hits = p.deeds.get("hits",0)+1
	p.hp = maxf(0,p.hp-amount)
	if p.hp<=0 and not p.saved_once and p.ranks[Progress.WIND]:
		p.saved_once = true
		p.hp = p.ranks[Progress.WIND]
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
	if not host or not players.has(id) or elapsed < invulnerable.get(id,0.0): return
	var p = players[id]
	if p.hp<=0: return
	p.hp = maxf(0,p.hp-amount*(1-minf(0.85,0.5+0.01*p.build.stats.get("FireResistance",0))))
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
			_announce("Back on the bun!")
			sound("revive")
			_refresh_mouse()

func spend_tickets(amount:int):
	squad_tickets = maxi(0, squad_tickets - amount)
	for p in players.values():
		p.build.tickets = squad_tickets

# Tuned for ~15-20 chunky level-ups across a 12-minute run.
func need(level:int,actor=null) -> int:
	var bonus = 0 if not actor else actor.ranks[Progress.CUP]
	var base = floori(8.0 + level * 5.5 + level * level * 0.45)
	return maxi(4, floori(base / (1.0 + bonus * 0.005)))

func award(amount:int):
	if not host or mode!="playing": return
	sound("pickup")
	var leader = players.get(1)
	if leader:
		ticket_change += amount * combat.stage_value() * (1.0 + 0.005 * leader.ranks[Progress.TIPS]) * (1.0 + combat.SPICE_TICKETS * combat.spice)
		# Tiny pickups add up, so a small bonus is never rounded away.
		var gained := floori(ticket_change + 0.0001)
		ticket_change = maxf(0.0, ticket_change - gained)
		squad_tickets += gained
		for p in players.values():
			p.build.tickets = squad_tickets
			p.deeds.tickets = p.deeds.get("tickets",0) + gained
	squad_xp += amount * combat.stage_value()
	var leveled := 0
	var req := need(squad_level, leader)
	while squad_xp >= req:
		squad_xp -= req
		squad_level += 1
		leveled += 1
		req = need(squad_level, leader)
	for p in players.values():
		p.level = squad_level
		p.xp = squad_xp
	if leveled > 0:
		pending_levels += leveled
		if not level_pause: _next_offer()

# Solo, a charged shrine pays out on the spot. In co-op it waits for the next
# level-up, so one wizard's detour does not stop everybody else mid-slide.
func queue_boon(golden:bool):
	pending_boons.append(golden)
	if players.size()==1:
		if not level_pause: _next_offer()
	else: _announce("%sHigh-Striker charged! Pick a boon at the next level-up." % ("Golden " if golden else ""))

func _next_offer() -> bool:
	if pending_levels > 0:
		pending_levels -= 1
		_begin_level_up()
	elif not pending_boons.is_empty():
		_begin_level_up("golden" if pending_boons.pop_front() else "boon")
	else: return false
	return true

func _deal(p, avoid := []) -> Array:
	if offer_kind=="level": return p.build.level_choices(p, avoid)
	return p.build.boon_choices(offer_kind=="golden", avoid)

func on_bill_defeated(pos:Vector3):
	if not host: return
	squad_tickets += 15*combat.stage_value()
	for p in players.values():
		p.build.tickets = squad_tickets
		if p.hp <= 0:
			p.hp = p.max_hp * 0.55
			p.revive = 0
	prizes._grant_shared_items(pos, true)
	_announce("Bill defeated! +%d Tickets and rare items for the squad!" % (15*combat.stage_value()))

func _begin_level_up(reason := "level"):
	offer_kind = reason
	level_pause = true
	level_timer = LEVEL_TIMEOUT
	offers.clear()
	level_picks = {}
	for id in order:
		offers[id] = _deal(players[id])
		level_picks[id] = ""
		_send_level_offer(id, false)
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
	if squad_tickets < cost:
		_notify_peer(id, "Need %d Tickets to reroll" % cost)
		return
	spend_tickets(cost)
	kit.level_rerolls += 1
	offers[id] = _deal(p, offers[id])
	level_timer = maxf(level_timer, REROLL_TIME)
	_send_level_offer(id, false)

func _send_level_offer(id:int, is_waiting:bool):
	revisions[id] = revisions.get(id, 0) + 1
	var pool:Array = offers.get(id, [])
	if id == me:
		_present_level(pool, revisions[id], level_timer, is_waiting, level_pause, players[id].build.level_rerolls, offer_kind)
	else:
		_present_level.rpc_id(id, pool, revisions[id], level_timer, is_waiting, level_pause, players[id].build.level_rerolls, offer_kind)

@rpc("authority","reliable")
func _present_level(pool:Array, version:int, timer:float, is_waiting:bool, active:bool, rerolled:int, reason:String):
	if mode != "playing": return
	offer_kind = reason
	rerolls_used = rerolled
	level_pause = active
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
		_send_level_offer(id, false)
		if kind == "host" and id != 1: _sync_pause.rpc_id(id, team_paused, paused_by, resume_countdown)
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

func _act(id,action:String,index:int,version:int):
	if mode!="playing" or not players.has(id): return
	var p = players[id]
	if action=="aim": # Allowed from the pause menu anytime.
		p.build.toggle_aim(index)
		return
	if revisions.get(id,0)!=version: return
	if offers.has(id):
		if action=="reroll":
			_reroll(id)
			return
		if action!="pick" or index<0 or index>=offers[id].size(): return
		var item = offers[id][index]
		p.build.apply_choice(p, item)
		offers.erase(id)
		level_picks[id] = item.title
		if offers.is_empty():
			_check_level_done()
		else:
			_send_level_offer(id, true)
			_share_picks()

func _finish(result):
	if not debug_run and not endless and mode=="playing":
		profile.finish(mini(20,combat.wave),heat,result=="victory",combat.stage-1)
		if result=="defeat": profile.record_character({"deaths":1})
	market = {}
	browsing.clear()
	mode = result
	team_paused = false
	paused = false
	resume_countdown = 0.0
	level_pause = false
	waiting_level = false
	choices = []
	offers.clear()
	_refresh_mouse()

func win():
	if not host or endless or mode!="playing": return
	if combat.stage<combat.STAGES:
		var bonus:int = prizes.GATE_TICKETS*combat.stage_value()
		squad_tickets += bonus
		for p in players.values(): p.build.tickets = squad_tickets
		_rally()
		prizes.open_gate()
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
	_rally()
	for item in combat.drops.values():
		if item.type==combat.Rules.XP: award(item.amount)
	var stage:int = combat.stage+1
	var layout := 0 if map_seed==0 else randi_range(1,999999)
	if kind=="host":
		for id in order:
			if id!=1: _enter_stage.rpc_id(id,stage,layout,elapsed,frame)
	_enter_stage(stage,layout,elapsed,frame)
	for id in order: invulnerable[id] = elapsed+3.0
	if not level_pause: _next_offer()

# Everyone rebuilds the park from the seed and lands back on the plaza.
@rpc("authority","reliable")
func _enter_stage(stage:int,layout:int,time:float,tick:int):
	if mode!="playing": return
	map_seed = layout
	park.rebuild(map_seed)
	park.set_mood(stage)
	combat.enter_stage(stage,time)
	prizes.enter_stage()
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
		if choices: choose(0)
		if frame % 3600 == 0 or mode != "playing":
			print("MARATHON ", [mode,elapsed,combat.kills,combat.round_number,combat.boss_name,players[me].hp,players[me].level,players[me].power,players[me].haste])
		if mode != "playing" or elapsed > 1200:
			get_tree().quit(0 if mode == "victory" else 1)
		return
	max_players_seen = maxi(players.size(),max_players_seen)
	if not choices.is_empty(): choose(0)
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
		var ok = move_distance>10 and peak_height>1 and peak_level>=1 and peak_kills>0 and (kind=="solo" or max_players_seen==4) and (host or last_frame>100)
		set_physics_process(false)
		leave()
		# Fixed-FPS bots can finish while Godot's real-time mixer still owns a WAV.
		await ui.audio.finish_playback()
		get_tree().quit(0 if ok else 1)
