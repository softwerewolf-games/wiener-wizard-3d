extends Node3D

const Grounds = preload("res://arena/grounds.gd")
const Paint = preload("res://arena/paint.gd")
const Props = preload("res://arena/props.gd")
const Build = preload("res://combat/build.gd")
const Progress = preload("res://progression.gd")

const LABELS := ["Twin Twists  ·  Split projectiles", "Soda Pop  ·  Third jump", "Flash Fry  ·  Burning dashes"]
const RELIC_INFO := [
	["Twin Twists", "Every wizard's projectiles split in two"],
	["Soda Pop", "Every wizard gains a third jump"],
	["Flash Fry", "Every wizard's dashes leave a trail of fire"],
]
const CHEST_BASE := 12.0
const CHEST_GROWTH := 1.5
const GATE_TICKETS := 25
const GOLD = Color("ffc243")
const TEAL = Color("19c9bd")
const CRIMSON = Color("e03c2f")
const COPPER = Color("d9762b")
const PEPPER = Color("ff6fa8")

var boxes := [] # Backwards-compatible array of relic visual nodes (first 3).
var nodes := [] # Visual MeshInstance3D for every station in grounds.stations.
var game
var collected := 0
var used := PackedByteArray()
var presses_used := 0
var active_shrine := -1
var shrine_progress := 0.0
const BELL_DISCOVERY_RANGE := 42.0
var bell_discovered := false
var boss_countdown := 0.0
var boss_summoned_pos := Vector3.ZERO
var trials := {} # Station index to [Hungries left, how many came].
var orders := 0 # Extra Cooks this stage.
var gate:MeshInstance3D
var gate_open := false
var gate_countdown := 0.0
# Free Gold Chests left by bosses and Rush Bell hordes. Each wizard opens each one once.
var drops := [] # {id, pos, from, taken: peer ids}
var drop_nodes := {} # Drop id to its MeshInstance3D.
var _drop_serial := 0
var _drop_mesh:Mesh
var boss_here := false # Copied from the host, which alone knows a final boss.
var _trial_check := 0
var _beacon_time := 0.0
var _charge_ring:MeshInstance3D
var _charge_puck:MeshInstance3D
var _charge_mat:StandardMaterial3D

func setup(session):
	game = session
	bell_discovered = false
	boxes.clear()
	nodes.clear()
	drop_nodes.clear()
	for child in get_children():
		child.queue_free()
	var meshes := {
		Grounds.STATION_RELIC: _model(Props.chest.bind(Props.GOLD_CHEST,Props.CHEST_TRIM)),
		Grounds.STATION_CHEST: _model(Props.chest.bind(Props.PRIZE_CHEST,Props.CHEST_TRIM)),
		Grounds.STATION_SHRINE: _model(Props.shrine),
		Grounds.STATION_RUSH_BELL: _model(Props.bell.bind(CRIMSON,GOLD)),
		Grounds.STATION_SIZZLE_PRESS: _model(Props.press.bind(COPPER)),
		Grounds.STATION_PEPPER: _model(Props.pepper),
		Grounds.STATION_ORDER: _model(Props.order),
		Grounds.STATION_BOSS_BELL: _model(Props.bell.bind(GOLD,CRIMSON,1.35,true)),
	}
	_drop_mesh = meshes[Grounds.STATION_RELIC]
	var golden := _model(Props.shrine.bind(Props.GOLD))
	var st_list:Array = game.park.grounds.stations
	_reset_used(st_list.size())
	for i in st_list.size():
		var st:Dictionary = st_list[i]
		var node := MeshInstance3D.new()
		node.mesh = golden if is_golden(st) else meshes[st.kind]
		node.position = st.pos
		node.rotation.y = st.yaw
		add_child(node)
		nodes.append(node)
		if st.kind == Grounds.STATION_RELIC:
			boxes.append(node)
		if st.kind == Grounds.STATION_BOSS_BELL:
			gate = MeshInstance3D.new()
			gate.mesh = _model(Props.gate)
			gate.position = st.pos
			gate.rotation.y = st.yaw
			add_child(gate)
	_build_charge_visuals()
	update(collected)
	_refresh_visibility()

func _build_charge_visuals():
	_charge_mat = StandardMaterial3D.new()
	_charge_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_charge_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_charge_mat.albedo_color = Color(TEAL, 0.72)
	_charge_ring = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 4.35
	ring.outer_radius = 4.7
	ring.rings = 28
	ring.ring_segments = 8
	_charge_ring.mesh = ring
	_charge_ring.material_override = _charge_mat
	_charge_ring.visible = false
	add_child(_charge_ring)
	_charge_puck = MeshInstance3D.new()
	var puck := CylinderMesh.new()
	puck.top_radius = 0.62
	puck.bottom_radius = 0.62
	puck.height = 0.28
	puck.radial_segments = 12
	_charge_puck.mesh = puck
	_charge_puck.material_override = _charge_mat
	_charge_puck.visible = false
	add_child(_charge_puck)

func _reset_used(count:int):
	used = PackedByteArray()
	used.resize(ceili(float(maxi(1, count)) / 8.0))
	used.fill(0)

static func is_golden(st:Dictionary) -> bool:
	return st.kind == Grounds.STATION_SHRINE and st.meta == 0

# Powers and chest prices carry through the run. The rest starts over.
func enter_stage():
	_reset_used(game.park.grounds.stations.size())
	active_shrine = -1
	shrine_progress = 0.0
	boss_countdown = 0.0
	trials.clear()
	drops.clear()
	orders = 0
	gate_open = false
	gate_countdown = 0.0
	setup(game)

func _model(draw:Callable) -> Mesh:
	var art := Paint.new()
	art.material = game.park.paint
	draw.call(art)
	return art.bake()

# The prompt and purchase both use the opener's price.
func chest_cost(peer_id:int = 1) -> int:
	var p = game.players.get(peer_id) if game else null
	var opened:int = p.build.chests_opened if p else 0
	var price := roundi(CHEST_BASE * pow(CHEST_GROWTH, opened))
	if game and game.heat>=2: price = roundi(price*(100+Progress.HOT_CHEST_MARKUP)/100.0)
	# Round the discounted price down so even the first rank saves a ticket.
	var discount:int = p.ranks[Progress.COUPONS]*Progress.COUPON_DISCOUNT if p else 0
	return maxi(1,price*(100-discount)/100)

func is_used(index:int) -> bool:
	var byte_idx := index >> 3
	if byte_idx < 0 or byte_idx >= used.size(): return false
	return bool(used[byte_idx] & (1 << (index & 7)))

func _mark_used(index:int):
	var byte_idx := index >> 3
	if byte_idx < 0: return
	if byte_idx >= used.size():
		var old_size := used.size()
		used.resize(byte_idx + 1)
		for k in range(old_size, used.size()): used[k] = 0
	used[byte_idx] |= (1 << (index & 7))

func any_used() -> bool:
	for b in used:
		if b != 0: return true
	return false

func update(mask:int):
	collected = mask
	for p in game.players.values():
		p.triple_jump = bool(mask & 2)
	if game.combat:
		game.combat.twin = bool(mask & 1)

func state() -> Array:
	return [collected, used, presses_used, active_shrine, shrine_progress, boss_countdown, bell_discovered, trials, orders, gate_open, gate_countdown, game.combat.finals_alive(), drops]

func apply_state(data:Array):
	if data.size() < 13: return
	if collected != data[0]:
		update(data[0])
	if data[1] is PackedByteArray:
		used = data[1]
	presses_used = data[2]
	active_shrine = data[3]
	shrine_progress = data[4]
	boss_countdown = data[5]
	bell_discovered = data[6]
	trials = data[7]
	orders = data[8]
	gate_open = data[9]
	gate_countdown = data[10]
	boss_here = data[11]
	drops = data[12]
	_refresh_visibility()

func _refresh_visibility():
	var st_list:Array = game.park.grounds.stations
	for i in mini(nodes.size(), st_list.size()):
		var st:Dictionary = st_list[i]
		if st.kind == Grounds.STATION_BOSS_BELL:
			nodes[i].visible = not gate_open
		else:
			nodes[i].visible = not is_used(i)
	if is_instance_valid(gate): gate.visible = gate_open
	_refresh_drops()

# Each screen shows only the chests its own wizard has yet to open.
func _refresh_drops():
	if drops.is_empty() and drop_nodes.is_empty(): return
	var waiting := waiting_drops(game.me)
	for id in drop_nodes.keys():
		if not waiting.any(func(drop): return drop.id == id):
			drop_nodes[id].queue_free()
			drop_nodes.erase(id)
	for drop in waiting:
		if drop_nodes.has(drop.id): continue
		var node := MeshInstance3D.new()
		node.mesh = _drop_mesh
		node.position = drop.pos
		node.scale = Vector3.ONE * 0.1
		add_child(node)
		drop_nodes[drop.id] = node
		node.create_tween().tween_property(node, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func waiting_drops(peer_id:int) -> Array:
	return drops.filter(func(drop): return peer_id not in drop.taken)

func drop_chest(pos:Vector3, from:String):
	# Two bosses can fall on the same spot. Keep their chests apart.
	for i in 6:
		if not drops.any(func(drop): return Vector2(drop.pos.x-pos.x, drop.pos.z-pos.z).length() < 2.5): break
		pos += Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 6.0) * 3.0
	pos = Vector3(pos.x, 0, pos.z).limit_length(Grounds.spawn_limit)
	pos.y = game.park.ground_height(pos)
	_drop_serial += 1
	drops.append({"id": _drop_serial, "pos": pos, "from": from, "taken": []})
	game.fx([["blast", pos + Vector3.UP, 2, 4.5]])
	_refresh_drops()

func open_drop(peer_id:int, drop:Dictionary) -> bool:
	if not game.host or not game.players.has(peer_id) or peer_id in drop.taken: return false
	drop.taken.append(peer_id)
	# A free chest leaves the price of the next one alone.
	_give_chest(peer_id, _chest_item(game.players[peer_id], true), true, drop.from + "_chest")
	game.fx([["blast", drop.pos + Vector3.UP, 2, 4.5]])
	_refresh_drops()
	return true

func _nearest_drop(pos:Vector3, peer_id:int) -> Dictionary:
	var best := {}
	var best_d2 := 25.0
	for drop in waiting_drops(peer_id):
		var d2 := pos.distance_squared_to(drop.pos)
		if d2 < best_d2 and absf(pos.y - drop.pos.y) < 4.0:
			best_d2 = d2
			best = drop
	return best

# The dropped chest within reach, unless a station is closer.
func _drop_in_reach(pos:Vector3, peer_id:int, station:int) -> Dictionary:
	if drops.is_empty(): return {}
	var drop := _nearest_drop(pos, peer_id)
	if drop.is_empty() or station < 0: return drop
	return drop if pos.distance_squared_to(drop.pos) <= pos.distance_squared_to(game.park.grounds.stations[station].pos) else {}

func _process(dt:float):
	_beacon_time += dt
	var st_list:Array = game.park.grounds.stations
	for i in mini(nodes.size(), st_list.size()):
		if not nodes[i].visible: continue
		if st_list[i].kind in [Grounds.STATION_RELIC, Grounds.STATION_CHEST]:
			nodes[i].position.y = st_list[i].pos.y + 0.08 * sin(_beacon_time * 3.0 + i)
	for drop in drops:
		if drop_nodes.has(drop.id): drop_nodes[drop.id].position.y = drop.pos.y + 0.08 * sin(_beacon_time * 3.0 + drop.id)
	if is_instance_valid(_charge_ring) and is_instance_valid(_charge_puck):
		var show_charge := active_shrine >= 0 and active_shrine < st_list.size() and not is_used(active_shrine) and shrine_progress > 0.001
		_charge_ring.visible = show_charge
		_charge_puck.visible = show_charge
		if show_charge:
			var sh:Dictionary = st_list[active_shrine]
			var col:Color = GOLD if is_golden(sh) else TEAL
			var pulse := 0.68 + 0.25 * sin(_beacon_time * 8.0)
			_charge_mat.albedo_color = Color(col.lightened(0.25 * shrine_progress), pulse)
			_charge_ring.position = sh.pos + Vector3.UP * (0.28 + 0.06 * sin(_beacon_time * 6.0))
			var ring_scale := lerpf(1.04, 0.88, shrine_progress)
			_charge_ring.scale = Vector3(ring_scale, 1.0, ring_scale)
			_charge_puck.position = sh.pos + Vector3.UP * lerpf(1.2, 5.1, shrine_progress)

func step(dt:float = 1.0/60.0, inputs:Dictionary = {}):
	if not game.host: return
	var st_list:Array = game.park.grounds.stations

	if gate_countdown > 0.0:
		gate_countdown = maxf(0.0, gate_countdown - dt)
		if gate_countdown <= 0.0:
			game.next_stage()
			return
	_step_trials()

	# 1. Tick active Last Call Bell boss countdown.
	if boss_countdown > 0.0:
		var prev_sec := ceili(boss_countdown)
		boss_countdown = maxf(0.0, boss_countdown - dt)
		var next_sec := ceili(boss_countdown)
		if next_sec < prev_sec and next_sec > 0:
			game._announce("The Cook arrives in %d..." % next_sec)
		if boss_countdown <= 0.0:
			game.combat.summon_finals(boss_summoned_pos, orders)

	# 2. Check bell discovery and Shrine charging (stand in ring).
	var best_shrine := -1
	var best_chargers := []
	for i in st_list.size():
		var st:Dictionary = st_list[i]
		if st.kind == Grounds.STATION_BOSS_BELL and not bell_discovered:
			for p in game.players.values():
				if p.hp > 0 and p.position.distance_squared_to(st.pos) <= BELL_DISCOVERY_RANGE * BELL_DISCOVERY_RANGE:
					bell_discovered = true
					game._announce("Last Call Bell found! Follow the skull.")
					break
		elif st.kind == Grounds.STATION_SHRINE and not is_used(i):
			var chargers := []
			for id in game.order:
				var p = game.players[id]
				if p.hp <= 0 or game.is_busy(id): continue
				if p.position.distance_squared_to(st.pos) <= 22.0 and absf(p.position.y - st.pos.y) < 3.5:
					chargers.append(id)
			if chargers.size() > best_chargers.size():
				best_chargers = chargers
				best_shrine = i

	if best_shrine >= 0:
		if active_shrine != best_shrine:
			active_shrine = best_shrine
			shrine_progress = 0.0
		var rate := 0.5 + 0.35 * (best_chargers.size() - 1) # 2.0s solo, ~1.2s duo, ~0.8s squad
		shrine_progress = minf(1.0, shrine_progress + dt * rate)
		if shrine_progress >= 1.0:
			_complete_shrine(active_shrine, best_chargers)
			active_shrine = -1
			shrine_progress = 0.0
	else:
		if active_shrine >= 0:
			shrine_progress = maxf(0.0, shrine_progress - dt * 0.4)
			if shrine_progress <= 0.0:
				active_shrine = -1

	# A dropped chest stays until everyone still here has opened it.
	if not drops.is_empty():
		drops = drops.filter(func(drop): return game.order.any(func(id): return id not in drop.taken))

	# 3. Chests, bells, presses and the rest only ever answer to [E / X].
	for id in game.order:
		var p = game.players[id]
		if p.hp <= 0 or game.is_busy(id) or not inputs.get(id, {}).get("interact", false): continue
		var near_idx := _nearest_interactable(p.position)
		var drop := _drop_in_reach(p.position, id, near_idx)
		if not drop.is_empty():
			open_drop(id, drop)
			continue
		if near_idx < 0: continue
		var st:Dictionary = st_list[near_idx]
		var wallet:int = game.tickets_of(id)
		if interact_station(id, near_idx) and game.run_log and st.kind != Grounds.STATION_SIZZLE_PRESS:
			game.run_log.station(id,st.kind,wallet-game.tickets_of(id))

	_refresh_visibility()

func _nearest_interactable(pos:Vector3) -> int:
	var st_list:Array = game.park.grounds.stations
	var best := -1
	var best_d2 := 25.0 # 5.0 m radius
	for i in st_list.size():
		var st:Dictionary = st_list[i]
		if st.kind == Grounds.STATION_SHRINE: continue
		if st.kind != Grounds.STATION_BOSS_BELL and is_used(i): continue
		var d2 := pos.distance_squared_to(st.pos)
		if d2 < best_d2 and absf(pos.y - st.pos.y) < 4.0:
			best_d2 = d2
			best = i
	return best

func interact_station(peer_id:int, idx:int) -> bool:
	if not game.host or not game.players.has(peer_id): return false
	var st_list:Array = game.park.grounds.stations
	if idx < 0 or idx >= st_list.size(): return false
	var st:Dictionary = st_list[idx]
	var p = game.players[peer_id]
	match st.kind:
		Grounds.STATION_RELIC, Grounds.STATION_CHEST:
			if is_used(idx): return false
			var cost := chest_cost(peer_id)
			if not game.spend_tickets(peer_id, cost):
				game._notify_peer(peer_id, "Need %d Tickets for %s Chest" % [cost, "Gold" if st.kind == Grounds.STATION_RELIC else "Prize"])
				return false
			p.build.chests_opened += 1
			_mark_used(idx)
			_grant_personal_chest(peer_id,st)
			_refresh_visibility()
			return true
		Grounds.STATION_RUSH_BELL:
			if is_used(idx): return false
			_mark_used(idx)
			game.combat.trigger_rush_horde(st.pos, idx)
			var count:int = game.combat.trial_left(idx)
			trials[idx] = [count, count]
			game._announce("Rush Bell! Clear the horde for a free Gold Chest!")
			game.fx([["blast", st.pos + Vector3.UP, 0, 6.0]])
			_refresh_visibility()
			return true
		Grounds.STATION_SIZZLE_PRESS:
			if is_used(idx): return false
			return game.offer_press(peer_id,idx)
		Grounds.STATION_PEPPER:
			if is_used(idx): return false
			_mark_used(idx)
			game.combat.spice += 1
			game._announce("Ghost Pepper! Tougher crowd, +10% Tickets for the rest of the run!")
			game.fx([["blast", st.pos + Vector3.UP, 0, 5.0]])
			_refresh_visibility()
			return true
		Grounds.STATION_ORDER:
			if is_used(idx) or gate_open: return false
			if boss_countdown > 0.0 or game.combat.finals_alive():
				game._notify_peer(peer_id, "Too late, the kitchen is already here!")
				return false
			_mark_used(idx)
			orders += 1
			game._announce("Double Order! One more Cook, one more free Gold Chest!")
			game.fx([["blast", st.pos + Vector3.UP, 2, 5.0]])
			_refresh_visibility()
			return true
		Grounds.STATION_BOSS_BELL:
			if gate_open:
				if gate_countdown > 0.0: return false
				gate_countdown = 3.0
				game._announce("Leaving for stage %d in 3..." % (game.combat.stage + 1))
				game.fx([["blast", st.pos + Vector3.UP * 2.0, 2, 7.0]])
				return true
			if boss_countdown > 0.0:
				return false
			if game.combat.finals_alive():
				game._notify_peer(peer_id, "The Cook is already here!")
				return false
			bell_discovered = true
			boss_countdown = 3.0
			boss_summoned_pos = st.pos
			game._announce("Last Call Bell rung! The Cook arrives in 3...")
			game.fx([["blast", st.pos + Vector3.UP * 2.0, 2, 7.0]])
			return true
	return false

func _complete_shrine(idx:int, chargers:Array):
	_mark_used(idx)
	var st:Dictionary = game.park.grounds.stations[idx]
	if game.run_log: for id in chargers: game.run_log.station(id,st.kind,0)
	game.offer_shrine_boon(chargers, is_golden(st))
	game.fx([["blast", st.pos + Vector3.UP * 1.5, 1, 5.5]])
	_refresh_visibility()

func _chest_item(p,rare:bool,exclude:=-1) -> Dictionary:
	var code:int = p.build.roll_item(p,rare,exclude)
	p.build.receive(p,code)
	var item := Build.item_info(code)
	item.count = p.build.loot.count(code)
	return item

func _grant_personal_chest(peer_id:int,st:Dictionary):
	var p = game.players[peer_id]
	var gold:bool = st.kind==Grounds.STATION_RELIC
	var reward:Dictionary
	var first_item := -1
	var new_power:bool = gold and not (collected & (1 << st.meta))
	if new_power:
		update(collected | (1 << st.meta))
		var info:Array = RELIC_INFO[st.meta]
		reward = {"kind":"relic","code":st.meta,"rarity":3,"title":info[0],"description":info[1]}
		game._announce(LABELS[st.meta])
	else:
		# An already owned gold power pays a rare item instead.
		reward = _chest_item(p,gold)
		first_item = reward.code
	_give_chest(peer_id,reward,gold,"gold_chest" if gold else "chest",first_item)
	game.fx([["blast",st.pos+Vector3.UP,st.meta%3 if new_power else 2,4.0 if new_power else 4.5]])

func _give_chest(peer_id:int,reward:Dictionary,gold:bool,from:String,first_item:int=reward.code):
	var p = game.players[peer_id]
	# One personal roll per chest. Grant both before showing the reveal.
	var chance:int = p.ranks[Progress.SCRAPS]*Progress.SCRAPS_CHANCE
	if chance>0 and p.build.rng.randi_range(1,100)<=chance:
		reward.bonus = _chest_item(p,false,first_item)
	if game.run_log: game.run_log.about("item",peer_id,{"from":from,"got":[reward.title]+([reward.bonus.title] if reward.has("bonus") else [])})
	game.open_chest_reveal(peer_id,reward,Grounds.STATION_RELIC if gold else Grounds.STATION_CHEST)

func _step_trials():
	if trials.is_empty(): return
	_trial_check += 1
	if _trial_check % 10: return
	for idx in trials.keys():
		trials[idx][0] = game.combat.trial_left(idx)
		if trials[idx][0] > 0: continue
		trials.erase(idx)
		game._announce("Horde cleared! It dropped a free Gold Chest!")
		drop_chest(game.combat.fallen.get(idx, game.park.grounds.stations[idx].pos), "elite")
		game.combat.fallen.erase(idx)

# The last boss of a stage is down. Stay and loot, or take the gate.
func open_gate():
	gate_open = true
	bell_discovered = true
	boss_countdown = 0.0
	_refresh_visibility()

func finish_press(id:int,idx:int,target:int) -> int:
	if not game.host or is_used(idx): return -1
	var p = game.players[id]
	var payment:int = p.build.roll_press_payment(target)
	if payment<0 or not p.build.remove_item(p,payment): return -1
	p.build.receive(p,target)
	_mark_used(idx)
	presses_used += 1
	_refresh_visibility()
	if game.run_log:
		game.run_log.station(id,Grounds.STATION_SIZZLE_PRESS,0)
		game.run_log.about("item",id,{"from":"sizzle_press","got":[Build.ITEMS[target][0]],"spent":Build.ITEMS[payment][0]})
	var pos:Vector3 = game.park.grounds.stations[idx].pos
	game.fx([["blast", pos + Vector3.UP * 1.2, 0, 5.0]])
	return payment

func nearby_prompt(pos:Vector3, peer_id:int = 1) -> Dictionary:
	var prompt := _station_prompt(pos, peer_id)
	if prompt.is_empty() and not trials.is_empty():
		var trial:Array = trials.values()[0]
		return {"text": "Rush Bell  ·  %d Hungries left" % trial[0], "ratio": 1.0 - float(trial[0]) / maxi(1, trial[1]), "color": CRIMSON}
	return prompt

func _station_prompt(pos:Vector3, peer_id:int = 1) -> Dictionary:
	var st_list:Array = game.park.grounds.stations
	var wallet:int = game.tickets_of(peer_id)
	# Active shrine charge takes priority if near it.
	if active_shrine >= 0 and active_shrine < st_list.size():
		var sh:Dictionary = st_list[active_shrine]
		if pos.distance_squared_to(sh.pos) <= 30.0:
			var label := "Charging Golden High-Striker..." if is_golden(sh) else "Charging High-Striker..."
			return {"text": label, "ratio": shrine_progress, "color": GOLD if is_golden(sh) else TEAL}
	var idx := _nearest_interactable(pos)
	if not _drop_in_reach(pos, peer_id, idx).is_empty():
		return {"text": "[E] Gold Chest  ·  Free rare item", "affordable": true, "color": GOLD}
	if idx < 0:
		# Check nearby uncharged shrine.
		for i in st_list.size():
			var st:Dictionary = st_list[i]
			if st.kind == Grounds.STATION_SHRINE and not is_used(i) and pos.distance_squared_to(st.pos) <= 30.0:
				return {"text": "Stand close to charge the %sHigh-Striker" % ("golden " if is_golden(st) else ""), "ratio": 0.0, "color": GOLD if is_golden(st) else TEAL}
		return {}
	var st:Dictionary = st_list[idx]
	match st.kind:
		Grounds.STATION_RELIC:
			var cost := chest_cost(peer_id)
			return {"text": "[E] Gold Chest  ·  %d Tickets (%s)" % [cost, "Rare item" if collected & (1 << st.meta) else "Squad Power"], "affordable": wallet >= cost, "color": GOLD}
		Grounds.STATION_CHEST:
			var cost := chest_cost(peer_id)
			return {"text": "[E] Prize Chest  ·  %d Tickets" % cost, "affordable": wallet >= cost, "color": GOLD}
		Grounds.STATION_RUSH_BELL:
			return {"text": "[E] Rush Bell  ·  Beat a horde for a free Gold Chest", "affordable": true, "color": CRIMSON}
		Grounds.STATION_SIZZLE_PRESS:
			if not game.players[peer_id].build.can_press():
				return {"text":"Sizzle Press  ·  Need two different items", "affordable":false, "color":COPPER}
			return {"text":"[E] Sizzle Press  ·  Duplicate one, lose another at random", "affordable":true, "color":COPPER}
		Grounds.STATION_PEPPER:
			return {"text": "[E] Ghost Pepper  ·  Tougher crowd, +10% Tickets", "affordable": true, "color": PEPPER}
		Grounds.STATION_ORDER:
			return {"text": "[E] Double Order  ·  +1 Cook, +1 free Gold Chest", "affordable": true, "color": GOLD}
		Grounds.STATION_BOSS_BELL:
			if gate_countdown > 0.0:
				return {"text": "Leaving in %d..." % ceili(gate_countdown), "affordable": true, "color": TEAL}
			if gate_open:
				return {"text": "[E] Go to stage %d" % (game.combat.stage + 1), "affordable": true, "color": TEAL}
			if boss_countdown > 0.0:
				return {"text": "Last Call! The Cook arrives in %d..." % ceili(boss_countdown), "affordable": true, "color": GOLD}
			if game.combat.finals_alive() if game.host else boss_here: return {}
			return {"text": "[E] Last Call Bell  ·  Summon The Cook", "affordable": true, "color": GOLD}
	return {}
