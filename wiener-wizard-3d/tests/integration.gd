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
	for i in 6: assert(profile.valid(i,profile.earned_mask()))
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
	check(restored.hero==5 and restored.available()==profile.available(),"profile round trip")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile.path))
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
	check(p.pending==1 and game.choices.size()==4 and p.build.tickets==9,"level grants four spell choices and tickets")
	for choice in game.choices: assert(p.usable(choice.spell))
	game.choose(1)
	check(p.build.held.size()==2 and p.pending==0,"learn a second auto spell")
	game.trade("open")
	check(game.market.stock.size()==4 and game.market.stock.all(func(row): return row.code>=0),"spell-only shop")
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
	game.trade("close")
	check(not game.market,"close spell shop")
	p.build.held = [Vector2i(0,5),Vector2i(1,5),Vector2i(2,1),Vector2i(3,1),Vector2i(4,1),Vector2i(5,1)]
	game.trade("open")
	game.trade("fuse",0)
	check(p.build.held.size()==5 and p.build.held.has(Vector2i(-1,5)),"master recipe frees a slot")
	game.trade("close")
	p.position = game.prizes.GRILL
	game._summon(1)
	check(game.combat.boss_id<0,"summon locked early")
	game.elapsed = 599.99
	await physics_frame
	await physics_frame
	check(game.combat.wave==20 and game.elapsed>=600,"continuous survival through unlock time")
	p.position = Vector3.RIGHT*15
	game._summon(1)
	check(game.combat.boss_id<0,"no automatic boss or remote summon")
	p.position = game.prizes.GRILL
	var interact := InputEventKey.new()
	interact.pressed = true
	interact.keycode = KEY_E
	game._input(interact)
	var boss = game.combat.boss_id
	game._summon(1)
	check(boss>=0 and game.combat.boss_id==boss,"summon once at the grill")
	p.level = 0
	game._spawn(23,1)
	var mate = game.players[23]
	for box in game.prizes.boxes.slice(0,3):
		p.position = box.position
		game.prizes.step()
	check(p.build.loot.size()==3 and mate.build.loot==p.build.loot and game.prizes.collected == 7 and game.combat.twin and p.triple_jump and mate.triple_jump,"three chest powers shared")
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
	check(game.mode=="victory","summoned Cook ends survival")
	game.continue_endless()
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
	game.profile.apply({"necromancy":60,"blood":30000})
	game.profile.hero = 5
	game.start_run("solo")
	p = game.players[1]
	check(p.max_hp==88 and p.build.held[1].x==game.Book.NECROMANCY,"Meatmancer two-spell start")
	game.leave()
	game.queue_free()
	await process_frame
	await process_frame
	quit(1 if errors else 0)
