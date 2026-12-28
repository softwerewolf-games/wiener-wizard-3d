extends SceneTree

# Records a short run and checks that the file says what happened.
const RunLog = preload("res://run_log.gd")
const R = preload("res://combat/rules.gd")
var errors := 0

func _initialize():
	_run.call_deferred()

func check(ok:bool,message:String):
	if ok: return
	push_error(message)
	errors += 1

func _run():
	check(RunLog.folder()=="","ordinary runs are not recorded")
	var game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.fixed_seed = 0
	game.start_run("solo")
	await process_frame
	game.started = true
	var folder := ProjectSettings.globalize_path("user://test-runs-%d"%OS.get_process_id())
	game.run_log = RunLog.new(game,folder)
	var log = game.run_log
	var d = game.combat
	var p = game.players[1]
	d.run_log = log
	d.next_spawn = INF
	game.elapsed = 10.0
	game.invulnerable.clear()

	# Exact numbers, one of each.
	var foe = d._spawn(R.BRUTE,Vector3(5,0,5))
	foe.hp = 100.0
	d._damage(foe,30.0,Vector3.ZERO,game.Book.CLEAVE,1)
	d._drain(foe,10.0,"poison","",1)
	d.blame = "Gravy Boat"
	d._damage(foe,80.0,Vector3.ZERO,game.Book.GRISTLE_AURA,1)
	d.blame = ""
	d._die(foe)
	d.menace = {"type":R.BILL,"action":R.WAVE}
	check(game.hurt(1,25.0),"the hit lands")
	var lost:float = p.max_hp-p.hp
	d.heal(1,10.0,true,"heart")
	d.heal(1,500.0,true,"heart")
	d._spawn_boss(R.BILL,Vector3(6,0,6))
	d.enemies[d.boss_id].hp = 0.0
	game.elapsed += 12.0
	d._die(d.enemies[d.boss_id])
	game.offers[1] = [{"kind":"spell","code":game.Book.CLEAVE,"tier":1,"upgrade":false,"title":""},{"kind":"tome","code":0,"rank":1,"old":0,"extra":false,"title":""}]
	game._act(1,"pick",0,game.revisions.get(1,0))
	game.level_pause = false
	game.pending_levels = 0
	log.tick(5.0)
	check(log._lines.is_empty() or log._task>=0,"samples are written while playing")

	# Then real play, with everything a build can do.
	p.build.held = [Vector2i(game.Book.CLEAVE,5),Vector2i(game.Book.ACID_SPRAY,5),Vector2i(game.Book.GRISTLE_AURA,5),Vector2i(-1,5),Vector2i(game.Book.ARC_LIGHTNING,5)]
	for tome in [1,2,11,13]: p.build.tomes.change(p,tome,5)
	p.ranks[game.Progress.BITE] = 1
	p.max_hp = 5000.0
	p.hp = 2500.0
	d.next_spawn = 0.0
	seed(1)
	d.rng.seed = 47173
	p.build.rng.seed = 47173
	for i in 900:
		if game.choices: game.choose(0)
		if game.chest_reveal: game.dismiss_chest()
		game.resume_countdown = 0.0
		game._physics_process(1.0/60)
	var path:String = log.path
	game._finish("victory")
	check(game.run_log==null and d.run_log==null,"recording stops with the run")

	var lines := []
	for text in FileAccess.get_file_as_string(path).split("\n",false):
		var line = JSON.parse_string(text)
		check(line is Dictionary and line.has("e") and line.has("t"),"every line stands alone")
		lines.append(line)
	check(lines[0].e=="start" and lines[0].version==1 and lines[-1].e=="end" and lines[-1].result=="victory","start and end")
	var samples := lines.filter(func(l): return l.e=="sample")
	check(samples.size()>=4,"a sample every five seconds")
	var first = samples[0].wizards[0]
	check(first.dealt=={"Cleave":30.0,"poison":10.0,"Gravy Boat":60.0} and first.wasted==20,"damage by source: %s"%[first.dealt])
	check(first.took.size()==1 and absf(first.took["bill wall_of_fire"]-lost)<0.1,"damage taken by cause")
	check(absf(first.healed.heart-lost)<0.1 and absf(first.spare_healing-510+lost)<0.2,"healing used and spare")
	check(samples[0].killed.brute==1 and samples[0].spawned.brute==1,"arrivals and kills")
	var down = lines.filter(func(l): return l.e=="boss_down")[0]
	check(down.seconds==12.0 and down.hp>0,"boss time")
	var pick = lines.filter(func(l): return l.e=="pick")[0]
	check(pick.offer==["spell: Cleave new","tome: %s 1"%RunLog._tome(0)] and pick.took==0 and "Cleave 1" in pick.spells,"choices and the build after them")
	var later := {}
	var healed := {}
	for sample in samples.slice(1):
		for key in sample.wizards[0].dealt: later[key] = later.get(key,0.0)+sample.wizards[0].dealt[key]
		for key in sample.wizards[0].healed: healed[key] = healed.get(key,0.0)+sample.wizards[0].healed[key]
	check(later.size()>=3 and "poison" in later and not later.has("") and not healed.has("") and healed.has("Bite Back prize"),"real play names its sources: %s %s"%[later.keys(),healed.keys()])
	check(lines.filter(func(l): return l.e=="error").is_empty(),"no script errors")
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(folder)
	if not errors: print("RECORDING_TEST PASS")
	await game.ui.audio.finish_playback()
	game.queue_free()
	await process_frame
	await process_frame
	quit(1 if errors else 0)
