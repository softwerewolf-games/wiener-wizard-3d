extends Node3D

const Grounds = preload("res://arena/grounds.gd")
const Paint = preload("res://arena/paint.gd")
const Build = preload("res://combat/build.gd")

const LABELS := ["Twin Twists  ·  Split projectiles", "Soda Pop  ·  Third jump", "Flash Fry  ·  Burning dashes"]
const SHRINE_BUFFS := [
	["MoveSpeed", 12, "Speed Shrine  ·  +12% Move Speed for all!"],
	["AttackSpeed", 12, "Haste Shrine  ·  +12% Attack Speed for all!"],
	["Damage", 15, "Power Shrine  ·  +15% Spell Damage for all!"],
	["MaxHealth", 20, "Hearty Shrine  ·  +20 Max HP for all!"],
	["BlastRadius", 1, "Spread Shrine  ·  +1 Spell Radius for all!"],
	["FluidDepth", 25, "Flood Shrine  ·  +25% Puddle Depth for all!"],
]
const GOLD = Color("ffc243")
const DARK = Color("321c41")
const TEAL = Color("19c9bd")
const CRIMSON = Color("e03c2f")
const COPPER = Color("d9762b")
const CREAM = Color("f4dfb0")

var boxes := [] # Backwards-compatible array of relic visual nodes (first 3).
var nodes := [] # Visual MeshInstance3D for every station in grounds.stations.
var game
var collected := 0
var used_mask := 0
var chests_opened := 0
var presses_used := 0
var active_shrine := -1
var shrine_progress := 0.0
var boss_countdown := 0.0
var boss_summoned_pos := Vector3.ZERO
var _chest_hold := {} # peer_id -> {idx, time}
var _beacon_time := 0.0

func setup(session):
	game = session
	boxes.clear()
	nodes.clear()
	for child in get_children():
		child.queue_free()
	var meshes := {
		Grounds.STATION_RELIC: _mesh_chest(Color("b64819"), GOLD),
		Grounds.STATION_CHEST: _mesh_chest(Color("167a8a"), GOLD),
		Grounds.STATION_SHRINE: _mesh_shrine(),
		Grounds.STATION_RUSH_BELL: _mesh_bell(CRIMSON, GOLD),
		Grounds.STATION_SIZZLE_PRESS: _mesh_press(),
		Grounds.STATION_BOSS_BELL: _mesh_bell(GOLD, CRIMSON, 1.35),
	}
	var st_list:Array = game.park.grounds.stations
	for i in st_list.size():
		var st:Dictionary = st_list[i]
		var node := MeshInstance3D.new()
		node.mesh = meshes[st.kind]
		node.position = st.pos
		node.rotation.y = st.yaw
		add_child(node)
		nodes.append(node)
		if st.kind == Grounds.STATION_RELIC:
			boxes.append(node)
	update(collected)

func _mesh_chest(body_col:Color, trim_col:Color) -> Mesh:
	var art := Paint.new()
	art.box(Vector3(0, 0.78, 0), Vector3(1.9, 1.4, 1.4), body_col)
	art.box(Vector3(0, 0.98, 0), Vector3(2.0, 0.13, 1.5), DARK)
	for side in [-1, 1]:
		art.box(Vector3(side*0.69, 0.78, 0), Vector3(0.18, 1.52, 1.51), trim_col)
		art.box(Vector3(0, 0.88, side*0.74), Vector3(0.42, 0.47, 0.12), trim_col)
		art.box(Vector3(0, 0.88, side*0.81), Vector3(0.12, 0.23, 0.05), DARK)
	return art.bake()

func _mesh_shrine() -> Mesh:
	var art := Paint.new()
	art.pipe(Vector3.ZERO, Vector3.UP * 0.35, 2.2, DARK, 12)
	art.pipe(Vector3.UP * 0.3, Vector3.UP * 0.48, 1.9, TEAL, 12)
	art.box(Vector3(0, 2.8, 0), Vector3(0.9, 5.2, 0.9), CREAM)
	art.box(Vector3(0, 2.8, 0), Vector3(1.05, 1.2, 1.05), TEAL)
	art.oval(Vector3(0, 5.8, 0), Vector3(0.9, 0.9, 0.9), GOLD, 8, 5)
	return art.bake()

func _mesh_bell(frame_col:Color, bell_col:Color, sc:float = 1.0) -> Mesh:
	var art := Paint.new()
	art.pipe(Vector3.ZERO, Vector3.UP * 0.35 * sc, 2.4 * sc, DARK, 12)
	for side in [-1, 1]:
		art.box(Vector3(side * 1.45 * sc, 2.4 * sc, 0), Vector3(0.42 * sc, 4.8 * sc, 0.42 * sc), frame_col)
	art.box(Vector3(0, 4.7 * sc, 0), Vector3(3.6 * sc, 0.52 * sc, 0.65 * sc), frame_col)
	art.pipe(Vector3(0, 3.0 * sc, 0), Vector3(0, 4.35 * sc, 0), 1.05 * sc, bell_col, 10, 0.45 * sc)
	art.oval(Vector3(0, 2.85 * sc, 0), Vector3.ONE * 0.35 * sc, DARK, 6, 4)
	return art.bake()

func _mesh_press() -> Mesh:
	var art := Paint.new()
	art.box(Vector3(0, 0.9, 0), Vector3(2.2, 1.8, 1.6), DARK)
	art.box(Vector3(0, 1.9, 0), Vector3(2.4, 0.25, 1.8), COPPER)
	art.box(Vector3(0, 2.25, 0), Vector3(1.8, 0.32, 1.25), GOLD)
	for side in [-1, 1]:
		art.box(Vector3(side * 0.95, 2.6, -0.55), Vector3(0.24, 1.2, 0.24), COPPER)
	art.box(Vector3(0, 3.15, -0.55), Vector3(2.1, 0.28, 0.3), CRIMSON)
	return art.bake()

func chest_cost() -> int:
	return 12 + chests_opened * 4

func press_cost() -> int:
	return 18 + presses_used * 6

func is_used(index:int) -> bool:
	return bool(used_mask & (1 << index))

func update(mask:int):
	collected = mask
	for i in boxes.size():
		if is_instance_valid(boxes[i]):
			boxes[i].visible = not (mask & (1 << i))
	for p in game.players.values():
		p.triple_jump = bool(mask & 2)
	if game.combat:
		game.combat.twin = bool(mask & 1)

func state() -> Array:
	return [collected, used_mask, chests_opened, presses_used, active_shrine, shrine_progress, boss_countdown]

func apply_state(data:Array):
	if data.size() < 7: return
	if collected != data[0]:
		update(data[0])
	used_mask = data[1]
	chests_opened = data[2]
	presses_used = data[3]
	active_shrine = data[4]
	shrine_progress = data[5]
	boss_countdown = data[6]
	_refresh_visibility()

func _refresh_visibility():
	var st_list:Array = game.park.grounds.stations
	for i in mini(nodes.size(), st_list.size()):
		var st:Dictionary = st_list[i]
		if st.kind == Grounds.STATION_RELIC:
			nodes[i].visible = not bool(collected & (1 << st.meta))
		elif st.kind == Grounds.STATION_BOSS_BELL:
			nodes[i].visible = true
		else:
			nodes[i].visible = not is_used(i)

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

	# 1. Tick active Last Call Bell boss countdown.
	if boss_countdown > 0.0:
		var prev_sec := ceili(boss_countdown)
		boss_countdown = maxf(0.0, boss_countdown - dt)
		var next_sec := ceili(boss_countdown)
		if next_sec < prev_sec and next_sec > 0:
			game._announce("The Cook arrives in %d..." % next_sec)
		if boss_countdown <= 0.0:
			game.combat.summon_at(game.combat.Rules.COOK, boss_summoned_pos)

	# 2. Check Relic chests (proximity pickup) and Shrine charging (stand in ring).
	var best_shrine := -1
	var best_shrine_chargers := 0
	for i in st_list.size():
		var st:Dictionary = st_list[i]
		if st.kind == Grounds.STATION_RELIC:
			if collected & (1 << st.meta): continue
			for p in game.players.values():
				if p.hp <= 0: continue
				if (p.position + Vector3.UP).distance_squared_to(st.pos + Vector3.UP * 0.78) <= 6.25:
					update(collected | (1 << st.meta))
					game._announce(LABELS[st.meta])
					game.fx([["blast", st.pos + Vector3.UP, st.meta % 3, 4.0]])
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
		# Allow brief stand-to-open on affordable Prize Chests too, or instant press [E].
		if not pressed and st.kind == Grounds.STATION_CHEST and p.position.distance_squared_to(st.pos) <= 6.25:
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
		if st.kind in [Grounds.STATION_RELIC, Grounds.STATION_SHRINE]: continue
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
		Grounds.STATION_CHEST:
			if is_used(idx): return false
			var cost := chest_cost()
			if game.squad_tickets < cost:
				game._notify_peer(peer_id, "Need %d Tickets for Prize Chest" % cost)
				return false
			game.spend_tickets(cost)
			used_mask |= (1 << idx)
			chests_opened += 1
			_grant_shared_chest(st.pos, false)
			_refresh_visibility()
			return true
		Grounds.STATION_RUSH_BELL:
			if is_used(idx): return false
			used_mask |= (1 << idx)
			game.combat.trigger_rush_horde(st.pos)
			_grant_shared_chest(st.pos, true)
			game._announce("Rush Bell! Elite horde incoming — rare items for the squad!")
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
		Grounds.STATION_BOSS_BELL:
			if boss_countdown > 0.0:
				return false
			if game.combat.enemies.has(game.combat.boss_id) and game.combat.enemies[game.combat.boss_id].final:
				game._notify_peer(peer_id, "The Cook is already here!")
				return false
			boss_countdown = 3.0
			boss_summoned_pos = st.pos
			game._announce("Last Call Bell rung! The Cook arrives in 3...")
			game.fx([["blast", st.pos + Vector3.UP * 2.0, 2, 7.0]])
			return true
	return false

func _complete_shrine(idx:int):
	used_mask |= (1 << idx)
	var st:Dictionary = game.park.grounds.stations[idx]
	var buff:Array = SHRINE_BUFFS[(idx + game.park.current_seed) % SHRINE_BUFFS.size()]
	for id in game.order:
		var p = game.players[id]
		p.build.add(p, buff[0], buff[1])
	game._announce(buff[2])
	game.fx([["blast", st.pos + Vector3.UP * 1.5, 1, 5.5]])
	_refresh_visibility()

func _grant_shared_chest(pos:Vector3, rare_only:bool):
	for id in game.order:
		var p = game.players[id]
		var code:int = p.build.roll_item(p, rare_only)
		var label:String = p.build.receive(p, code)
		game._notify_peer(id, ("Rare Chest: " if rare_only else "Prize Chest: ") + label)
	game.fx([["blast", pos + Vector3.UP, 2, 4.5]])

func _apply_sizzle_press(pos:Vector3):
	for id in game.order:
		var p = game.players[id]
		var msg:String = p.build.upgrade_best_spell(p)
		game._notify_peer(id, "Sizzle Press: " + msg)
	game.fx([["blast", pos + Vector3.UP * 1.2, 0, 5.0]])

func nearby_prompt(pos:Vector3) -> Dictionary:
	var st_list:Array = game.park.grounds.stations
	# Active shrine charge takes priority if near it.
	if active_shrine >= 0 and active_shrine < st_list.size():
		var sh:Dictionary = st_list[active_shrine]
		if pos.distance_squared_to(sh.pos) <= 30.0:
			return {"text": "Charging High-Striker Shrine...", "ratio": shrine_progress, "color": TEAL}
	var idx := _nearest_interactable(pos)
	if idx < 0:
		# Check nearby uncharged shrine.
		for i in st_list.size():
			var st:Dictionary = st_list[i]
			if st.kind == Grounds.STATION_SHRINE and not is_used(i) and pos.distance_squared_to(st.pos) <= 30.0:
				return {"text": "Stand close to charge High-Striker Shrine", "ratio": 0.0, "color": TEAL}
		return {}
	var st:Dictionary = st_list[idx]
	match st.kind:
		Grounds.STATION_CHEST:
			var cost := chest_cost()
			return {"text": "[E] Prize Chest  ·  %d Tickets (Item for all)" % cost, "affordable": game.squad_tickets >= cost, "color": GOLD}
		Grounds.STATION_RUSH_BELL:
			return {"text": "[E] Rush Bell  ·  Spawn Elites for Rare Items", "affordable": true, "color": CRIMSON}
		Grounds.STATION_SIZZLE_PRESS:
			var cost := press_cost()
			return {"text": "[E] Sizzle Press  ·  %d Tickets (+1 Spell Tier)" % cost, "affordable": game.squad_tickets >= cost, "color": COPPER}
		Grounds.STATION_BOSS_BELL:
			if boss_countdown > 0.0:
				return {"text": "Last Call! The Cook arrives in %d..." % ceili(boss_countdown), "affordable": true, "color": GOLD}
			return {"text": "[E] Last Call Bell  ·  Summon The Cook", "affordable": true, "color": GOLD}
	return {}
