extends Node3D

const Grounds = preload("res://arena/grounds.gd")
const Paint = preload("res://arena/paint.gd")
const Props = preload("res://arena/props.gd")
const Build = preload("res://combat/build.gd")

const LABELS := ["Twin Twists  ·  Split projectiles", "Soda Pop  ·  Third jump", "Flash Fry  ·  Burning dashes"]
const CHEST_BASE := 12.0
const CHEST_GROWTH := 1.5
const PRESS_BASE := 18.0
const PRESS_GROWTH := 1.35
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
var used_mask := 0
var chests_opened := 0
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
var boss_here := false # Copied from the host, which alone knows a final boss.
var _trial_check := 0
var _chest_hold := {} # peer_id -> {idx, time}
var _beacon_time := 0.0

func setup(session):
	game = session
	bell_discovered = false
	boxes.clear()
	nodes.clear()
	for child in get_children():
		child.queue_free()
	var meshes := {
		Grounds.STATION_RELIC: _model(Props.chest.bind(Color("b64819"),GOLD)),
		Grounds.STATION_CHEST: _model(Props.chest.bind(Color("167a8a"),GOLD)),
		Grounds.STATION_SHRINE: _model(Props.shrine),
		Grounds.STATION_RUSH_BELL: _model(Props.bell.bind(CRIMSON,GOLD)),
		Grounds.STATION_SIZZLE_PRESS: _model(Props.press.bind(COPPER)),
		Grounds.STATION_PEPPER: _model(Props.pepper),
		Grounds.STATION_ORDER: _model(Props.order),
		Grounds.STATION_BOSS_BELL: _model(Props.bell.bind(GOLD,CRIMSON,1.35,true)),
	}
	var golden := _model(Props.shrine.bind(Props.GOLD))
	var st_list:Array = game.park.grounds.stations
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
	update(collected)
	_refresh_visibility()

static func is_golden(st:Dictionary) -> bool:
	return st.kind == Grounds.STATION_SHRINE and st.meta == 0

# Powers, chest and press prices carry through the run. The rest starts over.
func enter_stage():
	used_mask = 0
	active_shrine = -1
	shrine_progress = 0.0
	boss_countdown = 0.0
	trials.clear()
	orders = 0
	gate_open = false
	gate_countdown = 0.0
	_chest_hold.clear()
	setup(game)

func _model(draw:Callable) -> Mesh:
	var art := Paint.new()
	art.material = game.park.paint
	draw.call(art)
	return art.bake()

# Gold and Prize Chests share one price, which compounds with every chest opened:
# 12, 18, 27, 41, 61, 91, 137, 205, 308, 461, 692.
func chest_cost() -> int:
	return roundi(CHEST_BASE * pow(CHEST_GROWTH, chests_opened))

func press_cost() -> int:
	return roundi(PRESS_BASE * pow(PRESS_GROWTH, presses_used))

func is_used(index:int) -> bool:
	return bool(used_mask & (1 << index))

func update(mask:int):
	collected = mask
	for p in game.players.values():
		p.triple_jump = bool(mask & 2)
	if game.combat:
		game.combat.twin = bool(mask & 1)

func state() -> Array:
	return [collected, used_mask, chests_opened, presses_used, active_shrine, shrine_progress, boss_countdown, bell_discovered, trials, orders, gate_open, gate_countdown, game.combat.finals_alive()]

func apply_state(data:Array):
	if data.size() < 13: return
	if collected != data[0]:
		update(data[0])
	used_mask = data[1]
	chests_opened = data[2]
	presses_used = data[3]
	active_shrine = data[4]
	shrine_progress = data[5]
	boss_countdown = data[6]
	bell_discovered = data[7]
	trials = data[8]
	orders = data[9]
	gate_open = data[10]
	gate_countdown = data[11]
	boss_here = data[12]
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

func _process(dt:float):
	_beacon_time += dt
	var st_list:Array = game.park.grounds.stations
	for i in mini(nodes.size(), st_list.size()):
		if not nodes[i].visible: continue
		if st_list[i].kind in [Grounds.STATION_RELIC, Grounds.STATION_CHEST]:
			nodes[i].position.y = st_list[i].pos.y + 0.08 * sin(_beacon_time * 3.0 + i)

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
	var best_shrine_chargers := 0
	for i in st_list.size():
		var st:Dictionary = st_list[i]
		if st.kind == Grounds.STATION_BOSS_BELL and not bell_discovered:
			for p in game.players.values():
				if p.hp > 0 and p.position.distance_squared_to(st.pos) <= BELL_DISCOVERY_RANGE * BELL_DISCOVERY_RANGE:
					bell_discovered = true
					game._announce("Last Call Bell found! Follow the skull.")
					break
		elif st.kind == Grounds.STATION_SHRINE and not is_used(i):
			var chargers := 0
			for p in game.players.values():
				if p.hp <= 0: continue
				if p.position.distance_squared_to(st.pos) <= 22.0 and absf(p.position.y - st.pos.y) < 3.5:
					chargers += 1
			if chargers > best_shrine_chargers:
				best_shrine_chargers = chargers
				best_shrine = i

	if best_shrine >= 0:
		if active_shrine != best_shrine:
			active_shrine = best_shrine
			shrine_progress = 0.0
		var rate := 0.5 + 0.35 * (best_shrine_chargers - 1) # 2.0s solo, ~1.2s duo, ~0.8s squad
		shrine_progress = minf(1.0, shrine_progress + dt * rate)
		if shrine_progress >= 1.0:
			_complete_shrine(active_shrine)
			active_shrine = -1
			shrine_progress = 0.0
	else:
		if active_shrine >= 0:
			shrine_progress = maxf(0.0, shrine_progress - dt * 0.4)
			if shrine_progress <= 0.0:
				active_shrine = -1

	# 3. Check explicit interact [E / X] for Chests, Rush Bells, Sizzle Presses, and Last Call Bell.
	for id in game.order:
		var p = game.players[id]
		if p.hp <= 0: continue
		var cmd:Dictionary = inputs.get(id, {})
		var pressed:bool = cmd.get("interact", false)
		var near_idx := _nearest_interactable(p.position)
		if near_idx < 0:
			_chest_hold.erase(id)
			continue
		var st:Dictionary = st_list[near_idx]
		# Standing on an affordable chest opens it after a moment. Pressing [E] is instant.
		if not pressed and st.kind in [Grounds.STATION_RELIC, Grounds.STATION_CHEST] and game.squad_tickets >= chest_cost() and p.position.distance_squared_to(st.pos) <= 6.25:
			var hold:Dictionary = _chest_hold.get(id, {"idx": near_idx, "time": 0.0})
			if hold.idx != near_idx:
				hold = {"idx": near_idx, "time": 0.0}
			hold.time += dt
			_chest_hold[id] = hold
			if hold.time >= 0.65:
				pressed = true
				_chest_hold.erase(id)
		elif not pressed:
			_chest_hold.erase(id)
		if pressed:
			interact_station(id, near_idx)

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
	if not game.host: return false
	var st_list:Array = game.park.grounds.stations
	if idx < 0 or idx >= st_list.size(): return false
	var st:Dictionary = st_list[idx]
	match st.kind:
		Grounds.STATION_RELIC, Grounds.STATION_CHEST:
			if is_used(idx): return false
			var cost := chest_cost()
			if game.squad_tickets < cost:
				game._notify_peer(peer_id, "Need %d Tickets for %s Chest" % [cost, "Gold" if st.kind == Grounds.STATION_RELIC else "Prize"])
				return false
			game.spend_tickets(cost)
			chests_opened += 1
			if st.kind == Grounds.STATION_RELIC:
				used_mask |= (1 << idx)
				if collected & (1 << st.meta): # Already ours from an earlier stage.
					_grant_shared_items(st.pos, true)
					_refresh_visibility()
					return true
				update(collected | (1 << st.meta))
				game._announce(LABELS[st.meta])
				game.fx([["blast", st.pos + Vector3.UP, st.meta % 3, 4.0]])
			else:
				used_mask |= (1 << idx)
				_grant_shared_items(st.pos, false)
			_refresh_visibility()
			return true
		Grounds.STATION_RUSH_BELL:
			if is_used(idx): return false
			used_mask |= (1 << idx)
			game.combat.trigger_rush_horde(st.pos, idx)
			var count:int = game.combat.trial_left(idx)
			trials[idx] = [count, count]
			game._announce("Rush Bell! Clear the horde to win rare items!")
			game.fx([["blast", st.pos + Vector3.UP, 0, 6.0]])
			_refresh_visibility()
			return true
		Grounds.STATION_SIZZLE_PRESS:
			if is_used(idx): return false
			var cost := press_cost()
			if game.squad_tickets < cost:
				game._notify_peer(peer_id, "Need %d Tickets for Sizzle Press" % cost)
				return false
			game.spend_tickets(cost)
			used_mask |= (1 << idx)
			presses_used += 1
			_apply_sizzle_press(st.pos)
			_refresh_visibility()
			return true
		Grounds.STATION_PEPPER:
			if is_used(idx): return false
			used_mask |= (1 << idx)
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
			used_mask |= (1 << idx)
			orders += 1
			game._announce("Double Order! One more Cook, one more rare item each!")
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

func _complete_shrine(idx:int):
	used_mask |= (1 << idx)
	var st:Dictionary = game.park.grounds.stations[idx]
	game.queue_boon(is_golden(st))
	game.fx([["blast", st.pos + Vector3.UP * 1.5, 1, 5.5]])
	_refresh_visibility()

func _step_trials():
	if trials.is_empty(): return
	_trial_check += 1
	if _trial_check % 10: return
	for idx in trials.keys():
		trials[idx][0] = game.combat.trial_left(idx)
		if trials[idx][0] > 0: continue
		trials.erase(idx)
		game._announce("Horde cleared! Rare items for the squad!")
		_grant_shared_items(game.park.grounds.stations[idx].pos, true)

# The last boss of a stage is down. Stay and loot, or take the gate.
func open_gate():
	gate_open = true
	bell_discovered = true
	boss_countdown = 0.0
	var at := gate.position
	for i in 1 + orders: _grant_shared_items(at, true)
	_refresh_visibility()

func _grant_shared_items(pos:Vector3, rare_only:bool):
	for id in game.order:
		var p = game.players[id]
		var code:int = p.build.roll_item(p, rare_only)
		var label:String = p.build.receive(p, code)
		game._notify_peer(id, ("Rare Item: " if rare_only else "Prize Chest: ") + label)
	game.fx([["blast", pos + Vector3.UP, 2, 4.5]])

func _apply_sizzle_press(pos:Vector3):
	for id in game.order:
		var p = game.players[id]
		var msg:String = p.build.upgrade_best_spell(p)
		game._notify_peer(id, "Sizzle Press: " + msg)
	game.fx([["blast", pos + Vector3.UP * 1.2, 0, 5.0]])

func nearby_prompt(pos:Vector3) -> Dictionary:
	var prompt := _station_prompt(pos)
	if prompt.is_empty() and not trials.is_empty():
		var trial:Array = trials.values()[0]
		return {"text": "Rush Bell  ·  %d Hungries left" % trial[0], "ratio": 1.0 - float(trial[0]) / maxi(1, trial[1]), "color": CRIMSON}
	return prompt

func _station_prompt(pos:Vector3) -> Dictionary:
	var st_list:Array = game.park.grounds.stations
	# Active shrine charge takes priority if near it.
	if active_shrine >= 0 and active_shrine < st_list.size():
		var sh:Dictionary = st_list[active_shrine]
		if pos.distance_squared_to(sh.pos) <= 30.0:
			return {"text": "Charging High-Striker...", "ratio": shrine_progress, "color": TEAL}
	var idx := _nearest_interactable(pos)
	if idx < 0:
		# Check nearby uncharged shrine.
		for i in st_list.size():
			var st:Dictionary = st_list[i]
			if st.kind == Grounds.STATION_SHRINE and not is_used(i) and pos.distance_squared_to(st.pos) <= 30.0:
				return {"text": "Stand close to charge the %sHigh-Striker" % ("golden " if is_golden(st) else ""), "ratio": 0.0, "color": TEAL}
		return {}
	var st:Dictionary = st_list[idx]
	match st.kind:
		Grounds.STATION_RELIC:
			var cost := chest_cost()
			return {"text": "[E] Gold Chest  ·  %d Tickets (%s for all)" % [cost, "Rare item" if collected & (1 << st.meta) else "Power"], "affordable": game.squad_tickets >= cost, "color": GOLD}
		Grounds.STATION_CHEST:
			var cost := chest_cost()
			return {"text": "[E] Prize Chest  ·  %d Tickets (Item for all)" % cost, "affordable": game.squad_tickets >= cost, "color": GOLD}
		Grounds.STATION_RUSH_BELL:
			return {"text": "[E] Rush Bell  ·  Beat a horde for Rare Items", "affordable": true, "color": CRIMSON}
		Grounds.STATION_SIZZLE_PRESS:
			var cost := press_cost()
			return {"text": "[E] Sizzle Press  ·  %d Tickets (+1 Spell Tier)" % cost, "affordable": game.squad_tickets >= cost, "color": COPPER}
		Grounds.STATION_PEPPER:
			return {"text": "[E] Ghost Pepper  ·  Tougher crowd, +10% Tickets", "affordable": true, "color": PEPPER}
		Grounds.STATION_ORDER:
			return {"text": "[E] Double Order  ·  +1 Cook, +1 Rare item each", "affordable": true, "color": GOLD}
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
