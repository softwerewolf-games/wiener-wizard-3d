extends SceneTree

var errors := 0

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
	check(profile.count(profile.available())==12 and profile.GATES.size()==49,"mobile starter book")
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
	check(profile.count(profile.available())==61,"all playable spells reachable")
	profile.apply({"runs":10,"still":180,"wins":1,"wave":10})
	check(profile.HEROES.size()==5,"full roster")
	for i in profile.HEROES.size():
		assert(profile.valid(i,profile.earned_mask()))
		assert(profile.valid(i,0)==(i==0))
		assert(profile.available() & (1 << profile.HEROES[i][1]))
	profile.finish(20,0,true)
	check(profile.highest()==1 and profile.payout==205,"first clear opens Medium")
	profile.finish(20,0,true)
	check(profile.payout==105,"no duplicate first clear bonus")
	for rank in 5: assert(profile.buy(profile.PADDING))
	check(not profile.buy(profile.PADDING) and profile.totals.tokens==160,"rank cap and rising token prices")
	profile.hero = 5
	profile.path = "user://test-progress-%d.cfg" % OS.get_process_id()
	profile.save()
	var restored = game.Progress.new()
	restored.restore(profile.path)
	check(restored.hero==0 and restored.available()==profile.available(),"retired hero falls back to starter without losing spells")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile.path))
	var kit = game.Build.new()
	kit.held = [Vector2i(0,1),Vector2i(1,1)]
	kit.update_sets(null)
	check(kit.stats.BurnDamage==2,"two flame set")
	kit.held.pop_back()
	kit.update_sets(null)
	check(kit.stats.is_empty(),"selling removes set bonuses")
	game.start_run("solo")
	await physics_frame
	await physics_frame
	var p = game.players[1]
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_B
	button.pressed = true
	game._input(button)
	check(not game.paused,"dash input does not pause")
	game.award(12)
	check(p.pending==1 and not game.choices and p.build.tickets==9,"queue upgrades during combat")
	game.trade("open")
	check(not game.market,"no mid-wave shop")
	game.combat._drop(Vector3.ZERO,game.combat.Rules.XP,5)
	game.combat.wave_ticks = 1
	game._wave_step()
	check(p.build.tray==400,"missed tickets spill to tray")
	check(game.choices.size()==4 and game.intermission,"wave ends before upgrade")
	var keys = {}
	for choice in game.choices: keys[choice.key] = true
	check(keys.size()==4,"four distinct perks")
	var perk = game.choices[1]
	game.choose(1)
	check(p.build.stats[perk.key]==perk.amount and p.pending==0,"level bonus")
	check(game.market.stock.size()==4,"open shop after perks")
	p.build.tickets = 100
	game.trade("lock",1)
	var locked = p.build.stock[1].duplicate()
	game.trade("roll")
	check(locked==p.build.stock[1] and p.build.tickets==96,"reroll price and lock")
	p.build.stock[0] = {"code":game.Book.STONE_SHOT,"tier":1,"price":7,"locked":false}
	p.build.held.append(Vector2i(game.Book.STONE_SHOT,2))
	game.trade("buy",0)
	game.trade("buy",0)
	check(Vector2i(game.Book.STONE_SHOT,3) in p.build.held and p.build.tickets==89,"merge cascades and sold offers stay sold")
	p.build.stock[2] = {"item":true,"code":7,"price":10,"locked":false}
	var health = p.max_hp
	game.trade("buy",2)
	check(p.build.loot==[7] and p.max_hp==health+14 and p.build.tickets==79,"item purchase")
	p.build.held = [Vector2i(0,5),Vector2i(1,5),Vector2i(2,1),Vector2i(3,1),Vector2i(4,1),Vector2i(5,1)]
	game.trade("aim",3)
	game.trade("aim",1)
	check(p.build.aimed==[3,1] and game.market.aimed==[3,1],"aim two spells from the shop")
	game.trade("fuse",0)
	check(p.build.held[p.build.aimed[0]]==Vector2i(3,1) and p.build.held[p.build.aimed[1]]==Vector2i(-1,5),"fusion keeps both aimed buttons")
	check(p.build.held.size()==5 and p.build.held.has(Vector2i(-1,5)),"master recipe frees a slot")
	game.trade("close")
	check(game.combat.wave==2 and not game.market,"wave resumes")
	game.paused = true
	game.trade("aim",p.build.aimed[1])
	check(p.build.aimed[1]==-1 and game.paused and not game.market,"switch to automatic from the pause menu")
	game.paused = false
	var tray = p.build.tray
	var face = p.build.face_value(p.ranks)
	p.build.collect(4,p.ranks)
	check(p.build.tray==tray-face,"future pickups draw a 25 percent bonus")
	game.combat.wave = 10
	game.combat.wave_ticks = 1
	game._wave_step()
	check(game.combat.boss_id>=0 and not game.intermission,"Bill blocks the break")
	game.combat._die(game.combat.enemies[game.combat.boss_id])
	game._wave_step()
	check(game.market.stock[1]==locked,"lock survives wave")
	game.trade("close")
	game.combat.wave = 20
	game.combat.wave_ticks = 1
	game._wave_step()
	var boss = game.combat.boss_id
	check(boss>=0 and game.combat.boss_name=="The Cook","automatic final boss")
	p.level = 0
	game._spawn(23,1)
	var mate = game.players[23]
	for box in game.prizes.boxes.slice(0,3):
		p.position = box.position
		game.prizes.step()
	check(p.build.loot==[7] and not mate.build.loot and game.prizes.boxes.size()==3 and game.prizes.collected == 7 and game.combat.twin and p.triple_jump and mate.triple_jump,"three chest powers shared")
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
	game.combat._die(game.combat.enemies[boss])
	check(game.mode=="victory","Cook ends wave 20")
	game.continue_endless()
	game.trade("close")
	check(game.endless and game.mode=="playing","victory into endless")
	game.invulnerable.clear()
	p.build.stats.clear()
	game.hurt(1,999)
	game._revives(0.1)
	check(game.mode=="defeat","last player down ends run")
	game.leave()
	game.start_run("solo")
	await physics_frame
	await physics_frame
	check(not game.endless and game.prizes.collected==0 and game.players[1].level==0,"new run resets powerups")
	game.leave()
	game.profile.totals = profile.totals.duplicate()
	for index in profile.HEROES.size():
		game.profile.hero = index
		game.start_run("solo")
		p = game.players[1]
		assert(p.build.held[0].x==profile.HEROES[index][1] and p._costume._index==index)
		game.leave()
	game.queue_free()
	await process_frame
	await process_frame
	quit(1 if errors else 0)
