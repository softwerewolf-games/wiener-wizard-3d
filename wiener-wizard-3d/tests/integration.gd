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
	game.start_run("solo")
	await physics_frame
	await physics_frame
	var p = game.players[1]
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_B
	button.pressed = true
	game._input(button)
	check(not game.paused,"dash input does not pause")
	game.award(8)
	var clock:float = game.elapsed
	await physics_frame
	await physics_frame
	check(game.elapsed == clock and game.choices.size()==3,"solo upgrade stops the clock")
	game.choose(0)
	check(p.auto_extra == 1 and p.pending == 0,"equip complementary automatic spell")
	check(p.auto_spell==game.Book.STONE_SHOT and not p.usable(game.Book.STORM_RANGED),"Wyatt and locked familiar")
	p._cycle(1)
	check(p._requested()==game.Book.STONE_SHOT,"skip locked pierces")
	p.selected = game.Book.CLEAVE
	p.pending = 1
	game._offer(1)
	game.choose(1)
	check(p.auto_extra==p.selected and p.pending==0,"equip spellbook selection in second auto slot")
	p.level = 1
	game._spawn(23,1)
	var mate = game.players[23]
	for box in game.prizes.boxes:
		p.position = box.position
		game.prizes.step()
	check(game.prizes.collected == 7 and game.combat.twin and p.triple_jump and mate.triple_jump,"three chest powers shared")
	game.combat.dash_fire(p.position,1)
	check(game.combat.fields.values().back().radius>0,"burning dash field")
	game.invulnerable.clear()
	mate.position = p.position + Vector3.RIGHT
	game.hurt(23,110)
	check(mate.hp == 0 and game.mode=="playing","downed teammate")
	for i in 152: game._revives(1.0/60)
	check(mate.hp>0 and mate.revive==0,"proximity revive")
	game._peer_left(23)
	var enemy = game.combat._spawn(0,Vector3.ZERO)
	game.combat._damage(enemy,enemy.hp,Vector3.ZERO,game.Book.STONE_SHOT)
	game.combat._die(enemy)
	game._credit()
	check(game.profile.totals.get("stone_shot")==1 and game.profile.records.Frank.kills==1,"lethal spell credited once")
	check(game.order==[1] and game.players.size()==1,"departing player removed")
	game.win()
	game.continue_endless()
	check(game.endless and game.mode=="playing","victory into endless")
	game.invulnerable.clear()
	game.hurt(1,999)
	game._revives(0.1)
	check(game.mode=="defeat","last player down ends run")
	game.leave()
	game.start_run("solo")
	await physics_frame
	await physics_frame
	check(not game.endless and game.prizes.collected==0 and game.players[1].level==1,"new run resets powerups")
	game.leave()
	game.profile.totals = profile.totals.duplicate()
	for index in profile.HEROES.size():
		game.profile.hero = index
		game.start_run("solo")
		p = game.players[1]
		assert(p.auto_spell==profile.HEROES[index][1] and p._costume._index==index)
		game.award(8)
		assert(game.choices.size()==3 and game.choices[0].spell!=p.auto_spell)
		game.choose(0)
		assert(p.auto_extra>=0 and p.usable(p.auto_extra))
		game.leave()
	game.queue_free()
	await process_frame
	await process_frame
	quit(1 if errors else 0)
