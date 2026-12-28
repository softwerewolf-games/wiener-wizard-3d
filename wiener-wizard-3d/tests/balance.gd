extends SceneTree

# Checks the numbers in the balance folder. Everything the game reads must be
# there, and everything there must be read, so an edit never does nothing.
const Session = preload("res://main.gd")
const Balance = preload("res://combat/balance.gd")
const B = preload("res://combat/spellbook.gd")
const R = preload("res://combat/rules.gd")
const Fusion = preload("res://combat/fusion.gd")
const Build = preload("res://combat/build.gd")
const Report = preload("balance_report.gd")

func _initialize():
	_run.call_deferred()

func _run():
	var game := Session.new()
	root.add_child(game)
	game.set_physics_process(false)
	game.start_run("solo")
	await process_frame
	for hero in Session.Progress.HEROES.size(): Session.Progress.gains(hero)
	for spell in B.SPELLS.size(): _named("spells",B.SPELLS[spell].id,B.SPELLS[spell].title)
	for recipe in Fusion.NAMES.size(): _named("masters",Fusion.NAMES[recipe],Build.RECIPES[recipe][0])
	for id in Build.Tomes.BOOKS.size(): Build.tier_gain(id)
	var kit := Build.new()
	for id in Build.Tomes.BOOKS.size(): for rank in range(1,6): kit.tomes.effect(id,rank,rank-1)
	Balance.problems.append_array(Report.faults())
	for name in Balance.sheets:
		for key in Balance.sheets[name]:
			if not Balance.used.has(name+"/"+key): Balance.problems.append("%s.csv, %s: nothing in the game reads this row"%[name,key])
	for spell in B.SPELLS.size():
		if B.COOLDOWN[spell]<=0: Balance.problems.append("spells.csv, %s: cooldown must be above zero"%B.SPELLS[spell].id)
	for type in R.ENEMIES.size():
		if R.HP[type]<=0 or R.SPEED[type]<=0: Balance.problems.append("enemies.csv, %s: hp and speed must be above zero"%R.ENEMIES[type])
	for rank in range(1,6):
		if Build.Tomes.punches(rank)<1 or Build.Tomes.helping(rank)<1: Balance.problems.append("tomes.csv: loyalty_card/hits and gravy_boat/healing must be at least 1")
	for problem in Balance.problems: push_error(problem)
	if not Balance.problems: print("BALANCE_TEST PASS")
	await game.ui.audio.finish_playback()
	game.queue_free()
	await process_frame
	await process_frame
	quit(1 if Balance.problems else 0)

func _named(sheet:String,key:String,title:String):
	var name:String = Balance.sheet(sheet).get(key,{}).get("name","")
	if name!=title: Balance.problems.append("%s.csv, %s: the game calls this %s, not '%s'"%[sheet,key,title,name])
