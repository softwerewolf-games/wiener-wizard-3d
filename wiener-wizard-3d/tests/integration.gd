extends SceneTree

var errors := 0

# Take the gate twice. Powers and prices carry over, the park does not.
# Anything the warm-up misses freezes the game the first time it is drawn.
func _warm_shaders(game):
	var warmup = load("res://combat/fx/warmup.gd").new()
	game.add_child(warmup)
	await warmup.run()
	var ready:Array = warmup.kept.filter(func(mat): return mat is ShaderMaterial).map(func(mat): return mat.shader.resource_path)
	for folder in ["res://combat/fx/","res://combat/crowd/"]:
		for file in DirAccess.get_files_at(folder):
			if file.ends_with(".gdshader"): check(ready.has(folder+file),"warms "+file)
	check(warmup.kept.any(func(mat): return mat is StandardMaterial3D and mat.vertex_color_use_as_albedo) and game.mode=="menu","warms built-in materials and starts nothing")
	await process_frame
	check(warmup.get_child_count()==0,"warm-up clears away")
	warmup.free()

func _ride_stages(game,bell_idx:int):
	var p = game.players[1]
	var books:int = p.build.tomes.packed()
	check(books!=0,"golden boon added to the loadout")
	var kit := [p.build.held.duplicate(),p.build.loot.size(),p.build.chests_opened,game.prizes.collected]
	for stage in [2,3]:
		game.map_seed = 4711 # Real runs deal a fresh layout. The bot seed does not.
		var layout:int = game.park.current_seed
		game.elapsed += 60.0
		p.hp = 0.0
		check(game.prizes.interact_station(1,bell_idx) and not game.prizes.interact_station(1,bell_idx),"gate leaves once")
		for i in 4: game.prizes.step(1.0, {})
		check(game.combat.stage==stage and game.park.current_seed!=layout and game.prizes.nodes.size()==game.park.grounds.stations.size(),"stage %d rebuilds the park"%stage)
		check(not game.prizes.any_used() and not game.prizes.gate_open and not game.prizes.bell_discovered and game.combat.enemies.is_empty() and game.prizes.drops.is_empty() and game.prizes.drop_nodes.is_empty() and game.combat.stage_time()==0,"stage %d starts over"%stage)
		check(p.hp>0 and p.position.length()<8 and p.velocity==Vector3.ZERO,"the squad lands on the plaza on its feet")
		check(p.build.tomes.packed()==books,"tome slots and ranks persist through the gate")
		check(p.build.held==kit[0] and p.build.chests_opened==kit[2] and game.prizes.collected==kit[3],"builds, powers and prices carry over")
		game.pending_levels = 0
		game.queued_boons.clear()
		game.busy.clear()
		game.chest_reveal = {}
		game.offers.clear()
		game.choices = []
		game.level_pause = false
		game.resume_countdown = 0.0
		var st_list:Array = game.park.grounds.stations
		bell_idx = st_list.find_custom(func(st): return st.kind==game.park.Grounds.STATION_BOSS_BELL)
		if stage==2:
			var gold:int = st_list.find_custom(func(st): return st.kind==game.park.Grounds.STATION_RELIC)
			p.build.tickets = 5000
			var before:int = p.build.loot.size()
			p.ranks[game.Progress.SCRAPS] = 4
			p.build.rng.seed = 6 # A roll of 25 misses the 20% chance at rank four.
			check(game.prizes.interact_station(1,gold) and game.chest_reveal.rarity>=2,"gold chests give rare items once the power is owned")
			check(p.build.loot.size()==before+1 and not game.chest_reveal.has("bonus"),"Good Scraps rank four misses on a roll of 25")
			p.ranks[game.Progress.SCRAPS] = 0
			game.dismiss_chest()
			kit[2] = p.build.chests_opened
		check(game.prizes.interact_station(1,bell_idx),"stage %d bell"%stage)
		game.prizes.step(3.1, {})
		check(game.combat.finals_alive(),"stage %d bosses arrive"%stage)
		for foe in game.combat.enemies.values():
			if foe.final: game.combat._die(foe)

# Rerolls, the timeout pick and what teammates see while they wait.
func _level_offers(game):
	var p = game.players[1]
	var kit = p.build
	var saved := [kit.held.duplicate(),kit.stats.duplicate(),p.power,p.haste,p.speed_mult,p.max_hp,p.hp]
	game._begin_level_up()
	var first:Array = game.choices.duplicate()
	p.build.tickets = 4
	game.trade("reroll")
	check(game.choices==first and p.build.tickets==4 and game.rerolls_left()==5,"reroll refused without enough tickets")
	p.build.tickets = 100
	game.level_timer = 1.0
	var spent := []
	for i in 5:
		var before:Array = game.choices.duplicate()
		spent.append(game.reroll_price())
		var old_revision:int = game.revision
		game.trade("reroll")
		game._act(1,"pick",0,old_revision)
		check(game.offers.has(1) and game.revision>old_revision,"stale pick after reroll rejected")
		check(not game.choices.any(func(card): return before.any(func(old): return old.title==card.title)),"reroll %d deals new cards"%(i+1))
	check(spent==[5,10,15,20,25] and p.build.tickets==25,"each reroll costs 5 more tickets")
	check(game.level_timer>=8.0,"reroll leaves time to read")
	first = game.choices.duplicate()
	p.build.tickets = 100
	game.trade("reroll")
	check(game.choices==first and p.build.tickets==100 and game.rerolls_left()==0,"five rerolls a run")
	game.choose(0)
	game._begin_level_up()
	check(game.rerolls_left()==0,"reroll limit carries across level-ups")
	game.choose(0)
	var spell := {"kind":"spell","upgrade":false}
	var better := {"kind":"spell","upgrade":true}
	var stat := {"kind":"stat"}
	var fusion := {"kind":"fusion"}
	check(game.Build.safe_choice([fusion,spell,stat])==2 and game.Build.safe_choice([spell,better,stat])==1,"timeout avoids new spells and fusions")
	game._begin_level_up()
	game.offers[1] = [{"kind":"spell","code":game.Book.SNOWBALL,"tier":1,"upgrade":false,"title":"New"},
		{"kind":"stat","key":"Regen","amount":1,"title":"Stat"}]
	var size:int = kit.held.size()
	game.level_timer = 0.0
	game.resume_countdown = 0.0
	game._physics_process(0.0)
	check(not game.level_pause and kit.held.size()==size and game.level_picks[1]=="Stat","timeout takes the stat card")
	kit.held = saved[0]
	kit.stats = saved[1]
	p.power = saved[2]
	p.haste = saved[3]
	p.speed_mult = saved[4]
	p.max_hp = saved[5]
	p.hp = saved[6]
	p.build.tickets = 12
	game.resume_countdown = 0.0
	game.invulnerable.clear()

func _initialize():
	call_deferred("_check_run")

func check(value:bool,message:String):
	if not value:
		push_error(message)
		errors += 1
	else:
		print("PASS ",message)

func _check_run():
	var game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	var profile = game.Progress.new()
	check(profile.count(profile.available())==12 and profile.GATES.size()==51,"mobile starter book")
	var rewards = profile.apply({"poison":250})
	assert("Health Code Violation" in rewards and "The Brat" not in rewards)
	profile.totals = {}
	var bonuses = profile.apply({"hits":300,"still":180})
	assert("Gutter Ball" in bonuses and "Backsplash" in bonuses and "Double Shot" in bonuses)
	for key in profile.BADGES:
		var rule = profile.BADGES[key]
		var counter = rule[1].split(" ")[0]
		profile.totals = {counter:rule[2]-1}
		assert(not profile.earned(key,profile.earned_mask()))
		profile.apply({counter:1 if counter not in ["wave","water"] else rule[2]})
		assert(profile.earned(key,profile.earned_mask()))
	profile.totals = {}
	for spell in game.Book.SPELLS:
		profile.apply({spell.id:500,spell.kind:500})
	profile.apply({"kills":1200,"wave":8,"fire":500,"distance":12000,"boss":1,"water":4,"boiled":10,
		"tickets":5000,"blood":30000,"hits":300,"raised":30})
	profile.apply({"runs":10,"still":180,"wins":1,"wave":10})
	check(profile.count(profile.available())==63,"all playable spells reachable")
	check(profile.HEROES.size()==37,"full roster")
	var starters := {}
	for i in profile.HEROES.size():
		assert(profile.valid(i,profile.earned_mask()))
		var starter:bool = i in [0,1]
		assert(profile.valid(i,0)==starter)
		var row = profile.HEROES[i]
		# Impact damage alone doesn't qualify a setup spell as a solo starter.
		assert(row[1] not in [game.Book.OIL_FLASK,game.Book.BRINE_BOLT],
			"%s starts with %s alone" % [row[0],game.Book.SPELLS[row[1]].title])
		var gate:int = 0 if row[2]=="" else 1 << profile.BADGES.keys().find(row[2])
		assert(profile.valid(i,gate) and profile.available() & (1 << row[1]))
		assert(not starters.has(row[1]),"%s repeats a starter" % row[0])
		starters[row[1]] = row[0]
		assert(game._member(1,"Guest",i,gate,0,profile.ranks()).hero==i)
		assert(game._member(1,"Guest",i,0,0,profile.ranks()).hero==(i if starter else 0))
		profile.hero = i
		profile.record_character({"kills":1})
	assert(starters[game.Book.STORM_RANGED]=="Ash Ketchup")
	assert(starters[game.Book.FLAME_BEAM]=="K-Dog")
	assert(profile.records.size()==37 and profile.records.has("Frank") and profile.records.has("Raw Dog"))
	profile.hero = 0
	profile.finish(20,0,true)
	check(profile.highest()==1 and profile.payout==205,"first clear opens Medium")
	profile.finish(20,0,true)
	check(profile.payout==105,"no duplicate first clear bonus")
	for rank in 5: assert(profile.buy(profile.PADDING))
	check(not profile.buy(profile.PADDING) and profile.totals.tokens==160,"rank cap and rising token prices")
	# A saved profile predating the new effects keeps the same keys and slots.
	profile.totals.merge({"Tip Jar":1,"Loyalty Card":2,"Regulars":3,"Good Scraps":4,"Warm Bun":5})
	profile.hero = profile.HEROES.size()
	profile.path = "user://test-progress-%d.cfg" % OS.get_process_id()
	profile.save()
	var restored = game.Progress.new()
	restored.restore(profile.path)
	check(restored.hero==0 and restored.available()==profile.available(),"unknown hero falls back to starter without losing spells")
	var ranks = restored.ranks()
	check([ranks[11],ranks[12],ranks[13],ranks[14],ranks[17]]==[1,2,3,4,5] and restored.totals.tokens==160,"saved permanent ranks retain their positions and tokens")
	check(restored.totals["Coupon Book"]==2 and not restored.totals.has("Loyalty Card"),"ranks bought under an old name carry over")
	restored.hero = profile.HEROES.size()-1
	restored.save()
	restored.restore(profile.path)
	assert(restored.hero==36 and restored.records["Jerky Jerome"].kills==1)
	check(restored.ranks()[12]==2,"and stay after saving again")
	restored.disabled = 1
	restored.heat = 1
	check(restored.reset_unlocks() and restored.heat==0,"reset clears chosen Heat")
	var reset = game.Progress.new()
	reset.restore(profile.path)
	check(reset.hero==0 and reset.disabled==0 and reset.highest()==0,"starter selection and Heat persist")
	check(reset.earned_mask()==0 and reset.count(reset.available())==12,"reset restores the starter spell pool")
	for key in reset.BADGES: assert(reset.value(key)==0)
	check(reset.records==restored.records and reset.ranks()==ranks and reset.totals.tokens==160,"records and purchases survive reset")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile.path))
	var kit = game.Build.new()
	for code in [0,1,7]: kit.apply_choice(null,{"kind":"spell","code":code})
	check(kit.held.size()==3 and kit.stats.is_empty(),"spells of one school add no hidden bonus")
	game.fixed_seed = 0
	game.start_run("solo")
	await physics_frame
	await physics_frame
	var p = game.players[1]
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_B
	button.pressed = true
	game._input(button)
	check(not game.paused,"dash input does not pause")
	# Verify momentum preservation during level-up pause & team pause + 3s countdown.
	p.velocity = Vector3(18.0, 9.5, -12.0)
	game.award(12)
	check(game.level_pause and game.choices.size()==3 and p.build.tickets>=12,"immediate 1-of-3 co-op level-up pause")
	await physics_frame
	await physics_frame
	check(p.velocity.distance_to(Vector3(18.0, 9.5, -12.0)) < 0.01,"momentum preserved while level-up menu is open")
	game.choose(0)
	check(not game.level_pause and game.choices.is_empty(),"picking 1 of 3 resumes play")
	check(p.velocity.distance_to(Vector3(18.0, 9.5, -12.0)) < 0.5,"momentum preserved when returning from level-up")
	# Play eases back in: a short countdown, then a moment without damage.
	check(is_equal_approx(game.resume_countdown,1.0),"level-up ends in a 1s countdown")
	game.resume_countdown = 0.0
	check(not game.hurt(1,5) and p.hp==p.max_hp,"wizards are safe as play resumes")
	game.invulnerable.clear()
	_level_offers(game)
	# Team-wide pause + 3s countdown preserves momentum and allows aimed toggle.
	p.build.held = [Vector2i(0,5),Vector2i(1,5),Vector2i(2,1),Vector2i(3,1),Vector2i(4,1),Vector2i(5,1)]
	game.request_pause(true)
	check(game.team_paused and game.paused,"team pause active")
	game.trade("aim",3)
	game.trade("aim",1)
	check(p.build.aimed==[3,1],"aim two spells from pause menu")
	game.resume()
	check(not game.paused and game.resume_countdown > 2.5,"unpause starts 3s countdown")
	game.resume_countdown = 0.0
	# Master fusion offered in 1-of-3 level-up when holding two Tier 5 ingredients.
	var fuse_choices:Array = p.build.level_choices(p)
	check(fuse_choices.size()==3 and fuse_choices[0].kind=="fusion" and fuse_choices[0].recipe==0,"master fusion offered in 1-of-3")
	p.build.apply_choice(p, fuse_choices[0])
	check(p.build.held[p.build.aimed[0]]==Vector2i(3,1) and p.build.held[p.build.aimed[1]]==Vector2i(-1,5),"fusion keeps both aimed buttons")
	check(p.build.held.size()==5 and p.build.held.has(Vector2i(-1,5)),"master recipe frees a slot")
	game.request_pause(true)
	game.trade("aim",p.build.aimed[1])
	check(p.build.aimed[1]==-1 and game.paused,"switch to automatic from the pause menu")
	game.resume()
	game.resume_countdown = 0.0
	# Spawn a teammate and test all 5 fairground station types!
	game._spawn(23,1)
	var mate = game.players[23]
	# A remote player can reveal the bell for the entire run, even to late joiners.
	var bell:Vector3
	for station in game.park.grounds.stations:
		if station.kind == game.park.Grounds.STATION_BOSS_BELL: bell = station.pos
	var spawn:Vector3 = mate.position
	mate.position = bell
	mate.hp = 0
	game.prizes.step()
	check(not game.prizes.bell_discovered,"downed players do not reveal the bell")
	mate.hp = mate.max_hp
	game.prizes.step()
	mate.position = spawn
	game.prizes.step()
	check(game.prizes.bell_discovered,"teammate reveals the bell even after moving away")
	var packet:PackedByteArray = game._snapshot_packet({},[])
	var snapshot:Array = bytes_to_var(packet.decompress_dynamic(65536,FileAccess.COMPRESSION_DEFLATE))
	game.prizes.bell_discovered = false
	game.prizes.apply_state(snapshot[4])
	check(game.prizes.bell_discovered,"full snapshot restores squad bell discovery")
	# 1. Relic chests (3 hilltop powers shared, bought from opener's personal tickets/price).
	p.build.tickets = 11
	mate.build.tickets = 20
	p.position = game.prizes.boxes[0].position
	game.prizes.step(1.0/60.0, {1:{"interact":true}})
	check(game.prizes.collected==0 and p.build.tickets==11,"gold chest stays shut without enough personal tickets")
	check(not game.prizes.nearby_prompt(p.position, 1).affordable,"gold chest shows opener's price")
	p.build.tickets = 57
	for _t in 90: game.prizes.step(1.0/60.0, {})
	check(game.prizes.collected==0 and p.build.tickets==57,"standing on an affordable chest never opens it")
	game.prizes.step(1.0/60.0, {1:{"interact":true}})
	check(game.prizes.collected==1 and p.build.tickets==45 and not game.chest_reveal.is_empty(),"interacting with an affordable gold chest buys it and opens reveal")
	game.dismiss_chest()
	check(game.chest_reveal.is_empty() and not game.is_busy(1),"dismissing chest reveal clears busy state")
	for box in game.prizes.boxes.slice(0,3):
		p.position = box.position
		game.prizes.step(1.0/60.0, {1:{"interact":true}})
		if not game.chest_reveal.is_empty(): game.dismiss_chest()
	check(p.build.tickets==0 and game.prizes.chest_cost(1)==41 and game.prizes.chest_cost(23)==12,"chest prices scale independently per player")
	check(game.prizes.boxes.size()==3 and game.prizes.collected == 7 and game.combat.twin and p.triple_jump and mate.triple_jump,"three relic chest powers shared")
	# 2. Individual Prize Chest (costs opener's Tickets, gives ONLY opener an item + reveal, de-targets opener in co-op).
	p.build.tickets = 100
	mate.build.tickets = 100
	var st_list:Array = game.park.grounds.stations
	var chest_idx := -1
	var shrine_idx := -1
	var rush_idx := -1
	var press_idx := -1
	var bell_idx := -1
	for i in st_list.size():
		match st_list[i].kind:
			game.park.Grounds.STATION_CHEST: if chest_idx < 0: chest_idx = i
			game.park.Grounds.STATION_SHRINE: if shrine_idx < 0: shrine_idx = i
			game.park.Grounds.STATION_RUSH_BELL: if rush_idx < 0: rush_idx = i
			game.park.Grounds.STATION_SIZZLE_PRESS: if press_idx < 0: press_idx = i
			game.park.Grounds.STATION_BOSS_BELL: if bell_idx < 0: bell_idx = i
	check(chest_idx>=0 and shrine_idx>=0 and rush_idx>=0 and press_idx>=0 and bell_idx>=0,"all 5 station types placed")
	var before_p_loot:int = p.build.loot.size()
	var before_m_loot:int = mate.build.loot.size()
	check(game.prizes.interact_station(1, chest_idx),"prize chest opened")
	check(p.build.tickets==59 and mate.build.tickets==100 and game.prizes.chest_cost(1)==61 and game.prizes.chest_cost(23)==12,"prize chest charges only opener and scales their price")
	check(not game.prizes.interact_station(1, chest_idx) and p.build.tickets==59,"opened chest cannot be bought twice")
	check(p.build.loot.size()==before_p_loot+1 and mate.build.loot.size()==before_m_loot,"individual prize chest gives item only to opener")
	# While player 1 is viewing the chest reveal, enemies de-target them and target mate instead.
	check(game.is_busy(1) and not game.is_frozen(),"opening chest in co-op sets busy without freezing teammates")
	p.position = Vector3(10, game.park.ground_height(Vector3(10,0,10)), 10)
	mate.position = Vector3(30, game.park.ground_height(Vector3(30,0,10)), 10)
	check(game.combat._nearest(p.position) == 23,"enemies de-target busy wizard and switch to active teammate")
	game.invulnerable.clear()
	check(not game.hurt(1, 20),"busy wizard cannot take damage while opening chest")
	game.dismiss_chest()
	check(not game.is_busy(1) and game.combat._nearest(p.position) == 1,"enemies re-target wizard once chest reveal closes")
	# 3. High-Striker Shrine (boon goes immediately to whoever charged it, not bystanders).
	p.position = st_list[shrine_idx].pos
	mate.position = st_list[shrine_idx].pos + Vector3(25, 0, 0)
	for _t in 130:
		game.prizes.step(1.0/60.0, {})
	check(game.prizes.is_used(shrine_idx) and not game.level_pause and game.is_busy(1) and not game.is_busy(23),"shrine boon goes immediately to whoever charged it")
	check(game.offer_kind=="golden" and game.choices.size()==3 and game.choices.all(func(card): return card.kind=="tome" and card.rarity==2 and card.rank==card.old+2),"golden boon offers three double ranks")
	game._act(1,"pick",0,game.revisions[1])
	check(not game.is_busy(1) and game.choices.is_empty(),"personal shrine boon taken")
	game.resume_countdown = 0.0
	game.invulnerable.clear()
	# 4. Rush Bell (spawns elites + grants rare shared items).
	var mobs_before:int = game.combat.enemies.size()
	check(game.prizes.interact_station(1, rush_idx),"rush bell rung")
	check(game.combat.enemies.size() > mobs_before and game.combat.rush_bonus >= 30.0,"rush bell spawns elite horde and bumps rush")
	var unpaid:int = p.build.loot.size()
	for _t in 10: game.prizes.step(1.0/60.0, {})
	check(game.prizes.trials[rush_idx]==[11,11] and p.build.loot.size()==unpaid,"no prize before the horde falls")
	check("11 Hungries left" in game.prizes.nearby_prompt(Vector3.UP*500, 1).text,"horde progress on the HUD")
	for foe in game.combat.enemies.values():
		if foe.get("trial",-1)==rush_idx: game.combat._die(foe)
	for _t in 10: game.prizes.step(1.0/60.0, {})
	check(game.prizes.trials.is_empty() and p.build.loot.size()==unpaid and game.prizes.drops.size()==1,"clearing the horde drops one chest")
	var drop:Dictionary = game.prizes.drops[0]
	var drop_state:Array = bytes_to_var(var_to_bytes(game.prizes.state()))
	check(drop_state[12]==game.prizes.drops and game.prizes.drop_nodes.size()==1,"the dropped chest is shown and replicated")
	var mate_unpaid:int = mate.build.loot.size()
	var next_price:int = game.prizes.chest_cost(1)
	p.build.tickets = 0
	p.position = drop.pos
	mate.position = drop.pos + Vector3(40,0,0)
	check("Free" in game.prizes.nearby_prompt(p.position,1).text,"the prompt says the chest is free")
	for _t in 90: game.prizes.step(1.0/60.0, {})
	check(p.build.loot.size()==unpaid and game.chest_reveal.is_empty(),"standing on a dropped chest never opens it")
	game.prizes.step(1.0/60.0, {1:{"interact":true}})
	check(p.build.loot.size()==unpaid+1 and game.chest_reveal.rarity>=2 and p.build.tickets==0 and game.prizes.chest_cost(1)==next_price,"a dropped chest gives a rare item and keeps the next price")
	check(game.prizes.drop_nodes.is_empty() and game.prizes.waiting_drops(23).size()==1 and mate.build.loot.size()==mate_unpaid,"it stays for the teammate who has not opened it")
	game.dismiss_chest()
	for _t in 60: game.prizes.step(1.0/60.0, {1:{"interact":true}})
	check(p.build.loot.size()==unpaid+1,"nobody opens a dropped chest twice")
	game.prizes.drops[0].taken.append(23) # No peer is behind this teammate. tests/steam.gd opens one for real.
	p.position = drop.pos + Vector3(60,0,0)
	game.prizes.step(1.0/60.0, {})
	check(game.prizes.drops.is_empty(),"the chest goes once everyone has opened it")
	game.invulnerable.clear()
	# Risk stations.
	var pepper_idx:int = st_list.find_custom(func(st): return st.kind==game.park.Grounds.STATION_PEPPER)
	var order_idx:int = st_list.find_custom(func(st): return st.kind==game.park.Grounds.STATION_ORDER)
	check(game.prizes.interact_station(1,pepper_idx) and game.combat.spice==1,"ghost pepper raises the heat")
	p.build.tickets = 100
	mate.build.tickets = 50
	game.ticket_change.clear()
	game.level_pause = true # Hold the level-up screen.
	for _t in 10: game.award(1)
	game.level_pause = false
	game.pending_levels = 0
	check(p.build.tickets==111 and mate.build.tickets==61,"ten pickups pay eleven tickets to each player with one pepper")
	# A squad meets more enemies, so each pickup pays a smaller share. Fractions carry over.
	p.build.tickets = 0
	mate.build.tickets = 0
	game.combat.spice = 0
	game.ticket_change.clear()
	game.xp_change = 0.0
	game.squad_level = 30
	game.squad_xp = 0
	game.level_pause = true
	game.combat.SQUAD_SPAWNS = 0.5
	for _t in 9: game.award(1)
	game.combat.SQUAD_SPAWNS = 0.0
	check(game.squad_xp==6 and p.build.tickets==6 and mate.build.tickets==6,"nine shared pickups pay a pair as much as six pay one wizard")
	game.level_pause = false
	game.combat.spice = 1
	game.squad_level = 0
	game.squad_xp = 0
	p.build.tickets = 111
	mate.build.tickets = 61
	check(game.prizes.interact_station(1,order_idx) and game.prizes.orders==1,"double order placed")
	# 5. The player picks the gain. Only the host rolls the cost.
	mate.build.held = [Vector2i(game.Book.STONE_SHOT, 1)]
	var old_build = p.build
	p.build = game.Build.new()
	check(not game.prizes.interact_station(1,press_idx),"empty inventory cannot use the press")
	p.build.receive(p,12)
	check(not game.prizes.interact_station(1,press_idx),"one item cannot pay for its own copy")
	p.build.receive(p,12)
	check(not game.prizes.interact_station(1,press_idx),"two identical items cannot be traded")
	p.build.receive(p,8)
	p.build.receive(p,14)
	p.build.rng.seed = 42
	var payments := {}
	for i in 32: payments[p.build.roll_press_payment(12)] = true
	check(payments.size()==2 and 8 in payments and 14 in payments,"random payment can take either other item and protects the chosen stack")
	p.build.remove_item(p,14)
	p.build.remove_item(p,12)
	var power:float = p.power
	var haste:float = p.haste
	check(game.prizes.interact_station(1,press_idx) and game.choices.size()==2,"two different items unlock the press without tickets")
	var first_version:int = game.revision
	game.trade("cancel")
	check(not game.is_busy(1) and not game.prizes.is_used(press_idx),"cancel leaves press available")
	game.prizes.interact_station(1,press_idx)
	game._step_busy_timers(21)
	check(not game.is_busy(1) and p.build.loot==[12,8],"timeout never trades automatically")
	game.prizes.interact_station(1,press_idx)
	game._act(1,"pick",0,first_version)
	check(p.build.loot==[12,8],"stale press input ignored")
	p.build.remove_item(p,12)
	game.choose(1)
	check(not game.prizes.is_used(press_idx) and p.build.loot==[8],"missing payment cancels the trade")
	p.build.receive(p,12)
	game.prizes.interact_station(1,press_idx)
	game.choose(0)
	check(game.choices.is_empty() and p.build.loot==[8,8] and is_equal_approx(p.power,power-0.1) and is_equal_approx(p.haste,haste+0.09),"one choice duplicates the item and removes the other item's effects")
	check(mate.build.held[0].y==1 and game.prizes.is_used(press_idx),"press leaves squad spells alone and cannot be reused")
	for code in p.build.loot.duplicate(): p.build.remove_item(p,code)
	p.build = old_build
	# Mid-run Bill spawn at 3:00 and rare reward on kill.
	game.elapsed = game.combat.BILL_TIMES[0] + 1.0
	game.combat._direct()
	check(game.combat.boss_id >= 0 and game.combat.boss_name == "Bill the Grillmaster","Bill crashes fairground at 3:00")
	var tickets_before_bill:int = p.build.tickets
	game.combat._die(game.combat.enemies[game.combat.boss_id])
	check(p.build.tickets >= tickets_before_bill + 15 and game.prizes.drops.size()==1,"defeating Bill pays tickets and drops a chest")
	# 6. Last Call Bell (open summon for The Cook anytime, with fixed high HP floor).
	game.elapsed = 30.0
	check(game.prizes.interact_station(1, bell_idx),"last call bell rung early")
	check(game.prizes.boss_countdown > 2.5,"last call bell starts 3s arrival countdown")
	game.prizes.step(3.1, {})
	var boss = game.combat.boss_id
	check(game.prizes.nearby_prompt(game.park.grounds.stations[bell_idx].pos).is_empty(),"no summon prompt during the fight")
	check(boss >= 0 and game.combat.boss_name == "The Cook  ×2","Last Call Bell summons The Cook")
	check(game.combat.enemies[boss].full > 4000.0,"The Cook keeps high HP floor even when summoned early")
	game.combat.dash_fire(p.position,1)
	check(game.combat.fields.values().back().radius>0,"burning dash field")
	game.invulnerable.clear()
	mate.position = p.position + Vector3.RIGHT
	mate.build.stats.clear()
	game.hurt(23,999)
	check(mate.hp == 0 and game.mode=="playing","downed teammate")
	for i in 152: game._revives(1.0/60)
	check(mate.hp>0 and mate.revive==0,"proximity revive")
	game._peer_left(23)
	game._credit()
	var before = game.profile.records.Frank.get("kills",0)
	var stone = game.profile.totals.get("stone_shot",0)
	var enemy = game.combat._spawn(0,Vector3.ZERO)
	game.combat._damage(enemy,enemy.hp,Vector3.ZERO,game.Book.STONE_SHOT)
	game.combat._die(enemy)
	game._credit()
	check(game.profile.totals.get("stone_shot")==stone+1 and game.profile.records.Frank.kills==before+1,"lethal spell credited once")
	check(game.order==[1] and game.players.size()==1,"departing player removed")
	check(not game.prizes.interact_station(1,order_idx),"double order closes once the kitchen arrives")
	game.combat._die(game.combat.enemies[boss])
	check(game.mode=="playing" and not game.prizes.gate_open,"the second Cook still stands")
	var hoard:int = game.prizes.drops.size()
	game.combat._die(game.combat.enemies[game.combat.boss_id])
	check(game.mode=="playing" and game.prizes.gate_open and game.prizes.drops.size()==hoard+1 and hoard==2,"stage boss opens the gate and every boss drops a chest")
	_ride_stages(game,bell_idx)
	check(game.mode=="victory" and game.combat.stage==3,"clearing stage three wins the run")
	game.continue_endless()
	check(game.endless and game.mode=="playing","victory into endless overtime")
	game.invulnerable.clear()
	p.build.stats.clear()
	game.hurt(1,999)
	game._revives(0.1)
	check(game.mode=="defeat","last player down ends run")
	game.leave()
	await _warm_shaders(game)
	game.start_run("solo")
	await physics_frame
	await physics_frame
	check(not game.prizes.bell_discovered,"new run hides the bell")
	check(game.players[1].build.tomes.ranks.is_empty(),"new run clears tomes")
	check(not game.endless and game.prizes.collected==0 and game.players[1].level==0,"new run resets powerups")
	check(game.combat.stage==1 and game.combat.spice==0 and game.players[1].build.chests_opened==0,"new run starts at stage one")
	_crowd_contact(game)
	game.leave()
	_surrounded(game,false)
	_surrounded(game,true)
	_permanent_upgrades(game)
	_resume_timing(game)
	_debug_loadout(game)
	# Start with only the wizard's required progress. Their starter may still
	# be locked in the general spell pool.
	for index in profile.HEROES.size():
		game.profile.totals = {}
		var badge = profile.HEROES[index][2]
		if badge!="":
			var rule = profile.BADGES[badge]
			game.profile.apply({rule[1].split(" ")[0]:rule[2]})
		assert(game.profile.valid(index,game.profile.earned_mask()))
		game.profile.hero = index
		game.start_run("solo")
		p = game.players[1]
		assert(not game.debug_run and p.build.loot.is_empty() and p.build.held.size()==1)
		assert(p.build.held[0].x==profile.HEROES[index][1] and p._costume._index==index)
		assert(p.level==0 and p.build.stats.is_empty())
		_check_starter_kill(game,p)
		var gains = profile.gains(index)
		assert(not gains.is_empty() and not profile.growth_text(index).is_empty())
		p.advance_level(1)
		p.advance_level(4)
		p.advance_level(4)
		for stat in gains:
			assert(is_equal_approx(p.build.stats[stat],4*gains[stat]))
		game.leave()
	game.queue_free()
	await process_frame
	await process_frame
	quit(1 if errors else 0)

func _check_starter_kill(game,p):
	var d = game.combat
	p.position = Vector3(0,0.01,3)
	# Roller Grill needs movement to fire. No second spell, items or allies.
	if p.build.held[0].x==game.Book.ROLLER: p.velocity = Vector3.FORWARD*p.SPEED
	d.next_spawn = INF
	d.rng.seed = 741
	var grunt = d._spawn(d.Rules.GRUNT,p.position+Vector3.FORWARD*3)
	var cmd = game._idle(p)
	for tick in 180:
		game.elapsed += 1.0/60
		d.tick(1.0/60,{1:cmd})
		if grunt.hp<=0: break
	check(grunt.hp<=0,"%s defeats a grunt with the starter alone" % game.Progress.HEROES[p.hero][0])

func _resume_timing(game):
	const DT := 1.0/60.0
	game.start_run("solo")
	game.debug_run = true
	var p = game.players[1]
	var d = game.combat
	d.next_spawn = INF
	d.rng.seed = 47173
	for i in d.MAX_MOBS:
		var e = d._spawn(d.Rules.GRUNT,d._spawn_point(i,12.0+i%7))
		e.wait = 1.0
	var crowd:Array = d.enemies.values()
	d._index_enemies(crowd)
	var warning = crowd[0]
	warning.action = d.Rules.BITE
	warning.wind = 0.5
	for ticks in [180,60]:
		var label := "pause" if ticks==180 else "level-up"
		if ticks==180:
			game.request_pause(true)
			check(not game._wants_capture(),"pause releases the pointer")
			game.resume()
		else:
			game._begin_level_up()
			check(not game._wants_capture(),"level cards release the pointer")
			game.choose(0)
		var start:float = game.elapsed
		var step:int = game.combat.step
		var at:Vector3 = p.position
		var wind:float = warning.wind
		var waits:float = crowd[1].wait
		var positions := crowd.map(func(e): return e.pos)
		p.velocity = Vector3(12,8,-5)
		for i in ticks-1: game._physics_process(DT)
		check(game.is_frozen() and not game.controls_enabled() and game._wants_capture(),label+" prepares the mouse while input stays locked")
		check(p.position==at and game.elapsed==start and game.combat.step==step,label+" holds movement and combat until the final tick")
		check(warning.wind==wind and crowd.map(func(e): return e.pos)==positions,label+" freezes the full crowd and its attack warnings")
		game._physics_process(DT)
		check(game.resume_countdown==0 and game.controls_enabled() and not game.is_frozen(),label+" unlocks controls exactly on tick %d"%ticks)
		check(p.position!=at and game.combat.step==step+1 and is_equal_approx(game.elapsed,start+DT),label+" moves and fights on that same tick without catching up")
		check(is_equal_approx(warning.wind,wind-DT) and is_equal_approx(crowd[1].wait,waits-DT),label+" advances the attack and pursuit timers exactly once")
		var moved := 0
		for i in crowd.size():
			if positions[i]!=crowd[i].pos: moved += 1
		check(moved>0 and crowd.size()==d.enemies.size(),label+" restarts pursuit without replacing the crowd")
	game.leave()

func _permanent_upgrades(game):
	game.start_run("solo")
	game.debug_run = true
	var p = game.players[1]
	var kit = p.build
	var P = game.Progress
	p.ranks = P.new().ranks()
	for rank in 6:
		p.ranks[P.REGULARS] = rank
		for used in game.Build.REROLL_LIMIT:
			assert(game.Build.level_reroll_cost(used,p.ranks)==5*(used+1)-rank)
	kit.tickets = 0
	game._begin_level_up()
	game.trade("reroll")
	check(kit.tickets==0 and game.rerolls_left()==4 and game.reroll_price()==5,"a free first reroll still uses one of five")
	game._timeout_pick(1)
	game.resume_countdown = 0.0
	game._spawn(23,1)
	var mate = game.players[23]
	p.ranks[P.JAR] = 2
	mate.ranks[P.JAR] = 4
	game.combat._die(game.combat._spawn(game.combat.Rules.GRUNT,Vector3.ZERO))
	check(kit.tickets==0 and mate.build.tickets==0,"ordinary kills pay no Tip Jar bonus")
	game.combat.trigger_rush_horde(Vector3.ZERO,7)
	for e in game.combat.enemies.values():
		if e.elite: game.combat._die(e)
	check(kit.tickets==22 and mate.build.tickets==44 and p.deeds.tickets==22,"eleven elites pay each owner at their own rank")
	game.level_pause = true # Accumulate levels without dealing to a mock peer.
	p.ranks[P.BUN] = 2
	mate.ranks[P.BUN] = 5
	p.hp = p.max_hp*0.4
	mate.hp = 0.0
	var starting_power:float = p.power
	var starting_damage:float = kit.stats.get("Damage",0)
	game.award(36)
	check(is_equal_approx(p.power,starting_power+0.03) and kit.stats.Damage==starting_damage+3,"Frank gains 1.5% damage per level before choosing cards")
	game._spawn(24,2,5) # Corndog joins with two levels and no cards.
	var late = game.players[24]
	check(late.level==2 and late.max_hp==102 and late.hp==102 and is_equal_approx(late.power,1.015),"late join receives their own growth")
	late.hp = 0
	check(kit.tickets==58 and mate.build.tickets==80,"36 opening XP pay 36 personal tickets")
	check(p.level==2 and is_equal_approx(p.hp,p.max_hp*0.48) and mate.hp==0,"two levels heal twice and never revive")
	mate.hp = mate.max_hp-1.0
	game.award(game.need(p.level,p))
	check(late.max_hp==103 and late.hp==0 and is_equal_approx(late.power,1.0225),"downed wizards grow without reviving")
	check(mate.hp==mate.max_hp,"Warm Bun stops at maximum health")
	game.level_pause = false
	game.pending_levels = 0
	game._peer_left(24)
	p.ranks[P.COUPONS] = 1
	game.heat = 0
	check(game.prizes.chest_cost(1)==11 and game.prizes.chest_cost(23)==12,"first Loyalty rank discounts only its owner")
	game.heat = 2
	p.ranks[P.COUPONS] = 5
	check(game.prizes.chest_cost(1)==11 and game.prizes.chest_cost(23)==15,"Hot chest markup precedes the personal discount")
	var stations:Array = game.park.grounds.stations
	var chest := stations.find_custom(func(st): return st.kind==game.park.Grounds.STATION_CHEST)
	var gold := stations.find_custom(func(st): return st.kind==game.park.Grounds.STATION_RELIC)
	p.ranks[P.SCRAPS] = 5
	kit.rng.seed = 6 # Bonus roll lands exactly on 25.
	kit.tickets = 11
	check(game.prizes.interact_station(1,chest) and kit.tickets==0 and kit.chests_opened==1,"two prizes cost one discounted chest")
	var reward:Dictionary = game.chest_reveal
	check(kit.loot.size()==2 and reward.has("bonus") and reward.code!=reward.bonus.code and mate.build.loot.is_empty(),"both different items go to the opener")
	game.dismiss_chest()
	game.dismiss_chest()
	check(kit.loot.size()==2 and not game.is_busy(1),"dismissal cannot duplicate either prize")
	kit.rng.seed = 7 # First draw on a new gold power.
	kit.tickets = 200
	check(game.prizes.interact_station(1,gold) and game.chest_reveal.kind=="relic" and game.chest_reveal.has("bonus"),"new gold power can reveal a personal bonus")
	check(game.prizes.collected!=0 and kit.loot.size()==3 and mate.build.loot.is_empty(),"gold still gives the squad its power")
	game.dismiss_chest()
	game._peer_left(23)
	game.leave()

func _debug_loadout(game):
	check(game.supports_debug_loadout("Windows",false,false),"Windows releases include the loadout editor")
	for platform in ["macOS","Linux"]:
		assert(not game.supports_debug_loadout(platform,false,false))
		assert(game.supports_debug_loadout(platform,true,false))
		assert(game.supports_debug_loadout(platform,false,true))
	game.start_run("solo")
	var p = game.players[1]
	var kit = p.build
	var d = game.combat
	var totals:Dictionary = game.profile.totals.duplicate(true)
	var records:Dictionary = game.profile.records.duplicate(true)
	assert(not game.debug_loadout(false,0,1))
	game.request_pause(true)
	assert(game.can_debug_loadout())
	game.level_pause = true
	assert(not game.can_debug_loadout())
	game.level_pause = false
	game.kind = "host"
	assert(not game.debug_loadout(false,0,1))
	game.kind = "solo"
	assert(not game.debug_loadout(false,-7,1) and not game.debug_loadout(true,-1,1))
	assert(not game.debug_loadout(false,0,5) and not game.debug_run)
	assert(game.debug_loadout(false,kit.held[0].x,-1) and kit.held.is_empty())
	for tier in 5: assert(game.debug_loadout(false,0,1))
	assert(not game.debug_loadout(false,0,1) and kit.held==[Vector2i(0,5)])
	assert(game.debug_loadout(false,1,1) and kit.stats.is_empty())
	kit.toggle_aim(1)
	d.automatic[1] = [0.45,0.25]
	for tier in 5: assert(game.debug_loadout(false,0,-1))
	check(kit.aimed==[0,-1] and d.automatic[1]==[0.25] and kit.stats.is_empty(),"debug tiers preserve other aim and cooldown")
	for recipe in game.Build.RECIPES.size():
		assert(game.debug_loadout(false,-1-recipe,1))
		assert(not game.debug_loadout(false,-1-recipe,1))
		assert(d.fusion.cast(1,p,recipe,p.position,1.0))
	check(kit.held.size()==7 and kit.held[0]==Vector2i(1,1) and d.fields and d.fusion.reactions,"all six debug masters cast without consuming ingredients")
	for recipe in game.Build.RECIPES.size(): assert(game.debug_loadout(false,-1-recipe,-1))
	check(d.fields.is_empty() and d.fusion.reactions.is_empty() and kit.stats.is_empty(),"removing debug masters clears constructs and pending chains")
	kit.add(p,"Damage",8)
	var original_power:float = p.power
	for code in game.Build.ITEMS.size():
		for count in 9: assert(game.debug_loadout(true,code,1))
		assert(not game.debug_loadout(true,code,1))
		for count in 9: assert(game.debug_loadout(true,code,-1))
		assert(not game.debug_loadout(true,code,-1))
	check(kit.loot.is_empty() and kit.stats=={"Damage":8} and is_equal_approx(p.power,original_power),"debug item limits and removal preserve unrelated stats")
	assert(game.debug_loadout(true,7,1))
	p.hp = 2
	assert(game.debug_loadout(true,7,-1) and p.hp>0)
	game._progress({"kills":500})
	game.combat.stage = 3
	game.win()
	game._credit()
	check(game.profile.totals==totals and game.profile.records==records and game.profile.payout==0,"debug edits stop permanent progression and payouts")
	game.leave()

func _crowd_contact(game):
	const DT = 1.0/60
	var p = game.players[1]
	var d = game.combat
	var cmd = game._idle(p)
	cmd.aim = Vector3.FORWARD
	cmd.move = Vector2.UP
	var line := Vector3(0,0,3)
	var front = d._spawn(d.Rules.GRUNT,line)
	for side in [-1,1]: d._spawn(d.Rules.GRUNT,line+Vector3.RIGHT*side*1.1)
	for i in 50: d._spawn(d.Rules.GRUNT,Vector3(i-25,0,-30))
	d._index_enemies(d.enemies.values())
	game.invulnerable.clear()
	var hp:float = p.hp
	for speed in [0.0,31.0]:
		p.position = line+Vector3(0,0.01,2.25)
		p.velocity = Vector3.FORWARD*speed
		cmd.slide = speed>0
		for i in 14:
			cmd.dash = speed==0 and i==0
			p.simulate(DT,cmd)
		check(absf(p.position.z-line.z-1.0)<0.02 and absf(p.velocity.z)<0.1,"front row stops a %s" % ("dash" if speed==0 else "31 m/s slide"))
	check(p.hp==hp,"body contact alone cannot deal damage")
	front.action = d.Rules.BITE
	d._attack(front)
	check(p.hp<hp,"a blocked wizard is in bite range")
	p.position = line+Vector3(0,2.2,1.5)
	p.velocity = Vector3.FORWARD*26
	for i in 7: p.simulate(DT,cmd)
	check(p.position.z<line.z-1 and front.push==Vector3.ZERO,"a jump clears the front row without a shove")
	# Run through several rows with real steering and knockback, without help from spells.
	p.build.held.clear()
	p.position = line+Vector3(0,0.01,2.25)
	p.velocity = Vector3.FORWARD*42
	var left = d._spawn(d.Rules.BRUTE,line+Vector3(-0.6,0,-2))
	var right = d._spawn(d.Rules.CHARGER,line+Vector3(0.6,0,-2))
	d._index_enemies(d.enemies.values())
	for i in 14:
		p.simulate(DT,cmd)
		d.tick(DT,{1:cmd})
	check(p.position.z<line.z-6 and -p.velocity.z>41,"a fast slide carries through multiple rows")
	check(absf(front.pos.x)>1 and left.pos.x<-1 and right.pos.x>1,"regular enemies part to both sides of the slide")

# Keep the starter auto-cast, body blocking and hit impulses active. The same
# crowd should punish staying put but leave time for a jump and dash.
func _surrounded(game,escape:bool):
	const DT = 1.0/60
	game.start_run("solo")
	var p = game.players[1]
	var d = game.combat
	var center := Vector3(0,0.01,3)
	p.position = center
	game.invulnerable.clear()
	d.next_spawn = INF
	d.rng.seed = 741
	for ring in range(1,5):
		var count := 6*ring
		for i in count:
			var offset := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/count)*1.15*ring
			var grunt = d._spawn(d.Rules.GRUNT,center+offset)
			grunt.wait = 0.0
	var cmd = game._idle(p)
	for tick in 240:
		if escape and tick>=30:
			cmd.move = Vector2.UP
			cmd.jump = tick in [30,49]
			cmd.dash = tick==47
		game.elapsed += DT
		p.simulate(DT,cmd)
		d.tick(DT,{1:cmd})
		if tick==14: check(p.hp==p.max_hp-8,"ready grunts land one shared opening hit within 250 ms")
		if p.hp<=0: break
	if escape:
		check(p.hp>0 and p.position.distance_to(center)>10,"a jump and dash escape the ring after the first bite")
	else:
		check(p.hp==0 and game.elapsed>=1.5,"a surrounded starter has a short escape window before falling within four seconds")
	game.leave()
