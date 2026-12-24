extends Node3D

const PORT := 28462
const PLAYER = preload("res://actors/player.gd")
const PARK = preload("res://arena/park.gd")
const DIRECTOR = preload("res://combat/director.gd")
const UI = preload("res://ui/interface.gd")
const STATS = ["hp", "max_hp", "power", "haste", "speed_mult", "level", "xp", "pending", "revive", "hero", "ail"]
const SPAWNS = [-3.0, -1.0, 1.0, 3.0]
const Book = preload("res://combat/spellbook.gd")
var colors = [Color("ffb825"),Color("37edce"),Color("fa618d"),Color("b196ff")]
var players := {}
var order := []
var slots := {}
var me := 1
var host := true
var steam = preload("res://net/steam_room.gd").new()
var lobby_count := 1
var kind := "solo"
var mode := "menu"
const Build = preload("res://combat/build.gd")
var browsing := {}
var market := {}
var intermission := false
var revision := 0
var revisions := {}
var elapsed := 0.0
var endless := false
var paused := false
var choices := []
var combat
var park = PARK.new()
var prizes
var ui
var preview
var menu_camera: Camera3D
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
var heat := 0

# Draw the world in chunky pixels of about the same apparent size on every
# display. Whole-number scaling keeps them square. The HUD stays sharp.
func _pixelate():
	var view := get_viewport()
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_NEAREST
	view.scaling_3d_scale = 1.0/maxi(1,roundi(get_window().size.y/450.0))

func _ready():
	_pixelate()
	get_window().size_changed.connect(_pixelate)
	if "--bot" in test_flags and "--join" in test_flags:
		profile.apply({"acid_spray":300})
		profile.hero = 1
	elif get_tree().current_scene==self and "--bot" not in test_flags:
		profile.restore()
	add_child(park)
	multiplayer.server_relay = false
	menu_camera = Camera3D.new()
	add_child(menu_camera)
	menu_camera.position = Vector3(10,6,17)
	menu_camera.look_at(Vector3(1,3,-7))
	menu_camera.fov = 48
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

func _process(_dt):
	steam.update()

func _exit_tree():
	profile.save()
	if steam.active:
		if steam.peer: steam.peer.close()
		steam.stop()

func _show_preview():
	menu_camera.current = true
	preview = PLAYER.new()
	add_child(preview)
	preview.setup(self,1,0,false)
	preview.hero = profile.hero
	preview.position = Vector3(9,0,6)
	preview.yaw = PI + 0.2
	preview.aim = Vector3(0.2,0,1).normalized()

func slot(id:int) -> int:
	return slots.get(id,0)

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
	_begin()
	_spawn(1,0)
	_refresh_mouse()

func _begin():
	profile.payout = 0
	heat = profile.heat if host else 0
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
	_begin()
	if steam.active: mode = "lobby"
	_request_seat.rpc_id(1,profile.hero,profile.earned_mask(),profile.disabled,profile.ranks())

func _failed():
	if mode == "menu": return
	var online = steam.active
	leave()
	toast("Steam connection failed. Check the code and available seats." if online else "Connection lost. Check the host address and UDP port %d." % PORT)

func leave():
	if host and started and mode=="playing": _credit()
	started = false
	intermission = false
	browsing.clear()
	market.clear()
	revisions.clear()
	revision = 0
	profile.save()
	mode = "menu"
	paused = false
	if kind != "solo" and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	steam.stop()
	lobby_count = 1
	for p in players.values(): p.queue_free()
	for d in [players,slots,inputs,last_input,targets,predictions,invulnerable,offers]: d.clear()
	order.clear()
	choices = []
	if is_instance_valid(combat): combat.queue_free()
	combat = null
	frame = 0
	last_frame = -1
	fragments.clear()
	me = 1
	kind = "solo"
	host = true
	elapsed = 0
	endless = false
	if not is_instance_valid(preview): _show_preview()
	_refresh_mouse()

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
	p.position = Vector3(SPAWNS[index],0.15,6)
	if id==me: p.equip(profile.hero,profile.available())
	else: p.equip(hero,available)
	if id==me: ranks = profile.ranks()
	if ranks.size()==Progress.PRIZES.size():
		p.ranks = ranks
		p.max_hp += 0.6*ranks[Progress.PADDING]
		p.hp = p.max_hp
		p.speed_mult += 0.005*ranks[Progress.RAIL]
		p.build.tickets = 2*ranks[Progress.FLOAT_XP]
	p.build.wave = mini(20,combat.wave)
	p.triple_jump = bool(prizes.collected & 2)
	if host:
		invulnerable[id] = elapsed + 3.0
		if id != 1:
			var veteran = players[1]
			p.level = veteran.level
			p.xp = veteran.xp
			p.pending = mini(veteran.level,3)
			p.power += maxf(0, veteran.level - 4) * 0.1
	_refresh_mouse()

@rpc("authority","reliable")
func _set_heat(value:int):
	heat = value

@rpc("any_peer","reliable")
func _request_seat(hero:int,badges:int,disabled:int,ranks:PackedByteArray):
	var id = multiplayer.get_remote_sender_id()
	if not host or players.has(id): return
	if mode not in ["playing","lobby"] or players.size() >= 4:
		multiplayer.multiplayer_peer.disconnect_peer(id)
		return
	for i in 4:
		if not slots.values().has(i):
			if not Progress.valid(hero,badges): hero = 0
			var available = Progress.unlocked(badges)
			if Progress.count(available & ~disabled)>=12: available &= ~disabled
			if ranks.size()!=Progress.PRIZES.size() or Array(ranks).any(func(n): return n>5):
				multiplayer.multiplayer_peer.disconnect_peer(id)
				return
			_set_heat.rpc_id(id,heat)
			_spawn(id,i,hero,available,ranks)
			if steam.active:
				if mode=="lobby": _update_lobby()
				else: _launch.rpc_id(id)
			# A late Steam peer must enter play before receiving its catch-up cards.
			if intermission: _prepare_break(id)
			toast("Wizard %d joined!" % (i+1))
			return

func _update_lobby():
	lobby_count = order.size()
	for id in order:
		if id!=1: _seats.rpc_id(id,lobby_count)

@rpc("authority","reliable")
func _seats(count:int):
	lobby_count = count

func launch_lobby():
	if not host or mode!="lobby": return
	for id in order:
		if id!=1: _launch.rpc_id(id)
	_launch()

@rpc("authority","reliable")
func _launch():
	if mode!="lobby": return
	mode = "playing"
	connection_time = 0.0
	_refresh_mouse()

func _peer_left(id):
	if not host or not players.has(id): return
	players[id].queue_free()
	for d in [players,slots,inputs,last_input,targets,invulnerable,offers]: d.erase(id)
	order.erase(id)
	browsing.erase(id)
	revisions.erase(id)
	if mode=="lobby": _update_lobby()
	if intermission: _advance_if_ready()
	toast("A wizard left the run")

func controls_enabled() -> bool:
	return mode == "playing" and not market and not paused and choices.is_empty() and players.has(me) and players[me].hp > 0

func _refresh_mouse():
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if controls_enabled() else Input.MOUSE_MODE_VISIBLE

func _input(event):
	if (event is InputEventKey and event.is_action_pressed("ui_cancel")) or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_START and event.pressed):
		if mode=="playing" and market: return
		elif mode=="playing" and not choices:
			paused = not paused
			_refresh_mouse()
		elif mode in ["connecting","password","lobby"]: leave()
		get_viewport().set_input_as_handled()

func resume():
	paused = false
	_refresh_mouse()

func _idle(p) -> Dictionary:
	return {"move":Vector2.ZERO,"aim":p.aim,"jump":false,"dash":false,"slide":false,"cast":0}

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
	if host and intermission:
		if kind=="host":
			frame += 1
			if frame%4==0: _broadcast()
		return
	if mode!="playing" or market or choices or (kind=="solo" and paused): return
	if not started:
		started = true
		_progress({"runs":1,"wave":1})
	frame += 1
	var p = players[me]
	var cmd = p.read_input(dt)
	if not controls_enabled(): cmd = _idle(p)
	elif "--bot" in test_flags: cmd = _bot_command(p)
	if not host:
		_command.rpc_id(1,frame,cmd.move,cmd.aim,cmd.jump,cmd.dash,cmd.slide,cmd.cast)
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
	prizes.step()
	if elapsed >= 22.0 and elapsed - dt < 22.0 and prizes.collected == 0:
		_announce("Gold chests grant rare powers to the whole squad.")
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
	if mode=="playing": _revives(dt)
	if mode=="playing": _wave_step()
	if frame%60==0 or mode!="playing": _credit()
	if kind == "host" and (frame % 4 == 0 or mode != "playing"): _broadcast()

@rpc("any_peer","call_remote","unreliable_ordered",1)
func _command(seq:int,move:Vector2,aim:Vector3,jump:bool,dash:bool,slide:bool,cast:int):
	var id = multiplayer.get_remote_sender_id()
	if not host or not players.has(id) or not move.is_finite() or not aim.is_finite() or aim.length_squared()<0.01: return
	if seq <= last_input.get(id,[0,0])[0]: return
	last_input[id] = [seq,frame]
	var prev = inputs.get(id,{})
	inputs[id] = {"move":move.limit_length(),"aim":aim.normalized(),"jump":jump or prev.get("jump",false),"dash":dash or prev.get("dash",false),"slide":slide,"cast":(cast & 3) | prev.get("cast",0)}

func _snapshot_roster() -> Dictionary:
	var roster = {}
	for id in order:
		var p = players[id]
		var values = []
		for field in STATS: values.append(p.get(field))
		roster[id] = [slot(id),p.position,p.velocity,p.aim,p.yaw,p.sliding,[p.build.held,p.build.tickets,combat.wave,combat.wave_ticks,p.build.loot,p.build.stats,p.build.tray,p.build.aimed],values,last_input.get(id,[0])[0]]
	return roster

func _snapshot_packet(roster:Dictionary,world:Array) -> PackedByteArray:
	return var_to_bytes([elapsed,roster,world,endless,prizes.collected]).compress(FileAccess.COMPRESSION_DEFLATE)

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
	if tick < last_frame or mode == "menu": return
	_sync(tick,time,roster,world,endless)
	_finish(result)

@rpc("authority","call_remote","unreliable",2)
func _receive(tick:int,idx:int,total:int,part:PackedByteArray):
	if host or tick <= last_frame or mode == "menu": return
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
	if data is Array and data.size() == 5:
		_sync(tick,data[0],data[1],data[2],data[3])
		if prizes.collected != data[4]: prizes.update(data[4])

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
		elif predictions.has(row[8]):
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

func hurt(id:int,amount:float,impulse:Vector3=Vector3.ZERO) -> bool:
	if not host or not players.has(id) or elapsed < invulnerable.get(id,0.0): return false
	var p = players[id]
	if p.hp <= 0: return false
	var dodge = 0.005*p.ranks[Progress.APRON]+0.01*p.build.stats.get("Dodge",0)
	if dodge and combat.rng.randf()<minf(0.8,dodge): return false
	amount = maxf(0,amount+(2 if heat>=1 else 0)-0.2*p.ranks[Progress.CRUST]-p.build.stats.get("Armour",0))
	p.deeds.hits = p.deeds.get("hits",0)+1
	p.hp = maxf(0,p.hp-amount)
	if p.hp<=0 and not p.saved_once and p.ranks[Progress.WIND]:
		p.saved_once = true
		p.hp = p.ranks[Progress.WIND]
	combat.arsenal.on_hurt(combat,id,p)
	invulnerable[id] = elapsed + 0.45+p.ranks[Progress.FEET]/60.0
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

func need(level:int,actor=null) -> int:
	var bonus = 0 if not actor else actor.ranks[Progress.CUP]
	var base = floori((8+level*4)*Build.wage(mini(20,combat.wave))/100.0)
	return maxi(1,floori(base/(1+bonus*0.005)))

func award(amount:int):
	if not host or mode!="playing": return
	sound("pickup")
	for id in order:
		var p = players[id]
		var paid = p.build.collect(amount,p.ranks)
		p.deeds.tickets = p.deeds.get("tickets",0)+paid
		p.xp += amount
		while p.xp>=need(p.level,p):
			p.xp -= need(p.level,p)
			p.level += 1
			p.pending += 1

func _wave_step():
	if combat.wave==0: return
	if combat.wave_ticks>0:
		combat.wave_ticks -= 1
		if combat.wave_ticks>0: return
		if combat.wave==10 or (endless and combat.wave%10==5):
			combat.summon(combat.Rules.BILL)
		elif combat.wave%10==0:
			combat.summon()
	if combat.boss_id<0: _break_for_shop()

func _break_for_shop():
	intermission = true
	for drop in combat.drops.values():
		if drop.type==combat.Rules.XP:
			for p in players.values(): p.build.tray += drop.amount*p.build.face_value(p.ranks)
	for group in [combat.enemies,combat.shots,combat.fields,combat.drops,combat.cells,combat.automatic]:
		group.clear()
	combat.ground.reset()
	combat.enemy_count = 0
	combat.arsenal.last_hit.clear()
	for id in order: _prepare_break(id)

func _prepare_break(id):
	players[id].build.settle_wave(players[id],heat)
	if players[id].pending: _offer(id)
	else: _open_shop(id)

func _open_shop(id):
	var p = players[id]
	p.build.open(p)
	browsing[id] = true
	_show_build(id)

func _advance_if_ready():
	if browsing or offers: return
	intermission = false
	combat.wave += 1
	combat.wave_ticks = 1800
	combat.next_spawn = elapsed+40.0/60.0
	for id in order:
		var p = players[id]
		p.build.wave = mini(20,combat.wave)
		var share = (0.125 if heat<3 else 0.0)+0.005*p.ranks[Progress.BUN]
		p.hp = minf(p.max_hp,maxf(1,p.hp+p.max_hp*share))
		p.revive = 0
		_show_build(id)
	_refresh_mouse()

func _offer(id):
	browsing.erase(id)
	offers[id] = players[id].build.levels()
	_show_build(id)

func _show_build(id):
	revisions[id] = revisions.get(id,0)+1
	var pool = offers.get(id,[])
	var view = players[id].build.view(players[id]) if browsing.has(id) else ({"waiting":true} if intermission and not pool else {})
	if id==me: _present(pool,view,revisions[id])
	else: _present.rpc_id(id,pool,view,revisions[id])

@rpc("authority","reliable")
func _present(pool:Array,view:Dictionary,version:int):
	if mode=="victory" and (pool or view):
		mode = "playing"
		endless = true
	if mode!="playing": return
	paused = false
	choices = pool
	market = view
	revision = version
	if pool: sound("upgrade")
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
	if mode!="playing" or not players.has(id) or revisions.get(id,0)!=version: return
	var p = players[id]
	if action=="aim": # Also allowed from the pause menu, mid-wave.
		p.build.toggle_aim(index)
		if browsing.has(id): _show_build(id)
		return
	if offers.has(id):
		if action!="pick" or index<0 or index>=offers[id].size(): return
		var item = offers[id][index]
		p.build.add(p,item.key,item.amount)
		p.pending -= 1
		offers.erase(id)
		if p.pending:
			_offer(id)
			return
		_open_shop(id)
		return
	elif browsing.has(id):
		if action=="close":
			browsing.erase(id)
			_advance_if_ready()
			if not intermission: return
		else: p.build.transact(p,action,index)
	else: return
	_show_build(id)

func _finish(result):
	if not endless and mode=="playing":
		profile.finish(mini(20,combat.wave),heat,result=="victory")
		if result=="defeat": profile.record_character({"deaths":1})
	market = {}
	browsing.clear()
	mode = result
	paused = false
	choices = []
	offers.clear()
	_refresh_mouse()

func win():
	if host and not endless and mode=="playing":
		combat.record("wins")
		_finish("victory")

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
		_break_for_shop()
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
	return c

func _test(dt):
	test_clock += dt
	if market and not market.has("waiting"): trade("close")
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
	if kind=="join" and test_clock>30 and players.has(me): assert(players[me].build.aimed[0]==0)
	if test_clock > (39.0 if host else 34.0+slot(me)*0.6):
		print("TEST_SUMMARY ",[kind,mode,me,max_players_seen,move_distance,peak_height,peak_level,peak_kills,last_frame])
		var ok = move_distance>10 and peak_height>1 and peak_level>=1 and combat.wave>=2 and peak_kills>0 and (kind=="solo" or max_players_seen==4) and (host or last_frame>100)
		set_physics_process(false)
		leave()
		# Fixed-FPS bots can finish while Godot's real-time mixer still owns a WAV.
		await ui.audio.finish_playback()
		get_tree().quit(0 if ok else 1)
