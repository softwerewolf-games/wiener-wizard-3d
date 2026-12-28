# Run headless, or add -- --out=<folder> with a display for player-camera captures.
extends SceneTree

const Build = preload("res://combat/build.gd")
const B = preload("res://combat/spellbook.gd")
const R = preload("res://combat/rules.gd")
const T = Build.Tomes
const DT := 1.0/60.0
const TRIALS := 1000

class Session extends "res://main.gd":
	func _refresh_mouse(): pass
	func sound(_cue): pass
	func award(_amount:int): pass
	func boost(id:int,impulse:Vector3): players[id].velocity += impulse

var game:Session
var d
var p
var folder := ""
var failed := false
var steady := 0.0

func _initialize():
	_run.call_deferred()

func check(ok:bool,label:String):
	if ok: return
	failed = true
	push_error(label)

func _run():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
			DirAccess.make_dir_recursive_absolute(folder)
	seed(47173)
	game = Session.new()
	root.add_child(game)
	game.set_physics_process(false)
	game.fixed_seed = 0
	game.start_run("solo")
	game.debug_run = true
	p = game.players[1]
	d = game.combat
	d.set_process(false)
	p.position = Vector3(0,0,6)
	p.hold()
	await process_frame
	_deals()
	_mixed()
	_caps()
	_ownership()
	_engines()
	_speed()
	_staff()
	_loyalty()
	_leftovers()
	_works()
	_tiers()
	_heft()
	_gravy()
	_builds()
	_plague()
	_buffet()
	_streak()
	if folder: await _cards()
	game.ui.hide()
	game._spawn(2,1)
	game.players[2].position = Vector3(30,0,0)
	for element in [R.SNOW,R.FIRE,R.SHOCK]:
		for books in 4: await _reaction(element,books,true)
		await _reaction(element,3,false)
	_limits()
	game._peer_left(2)
	check(d.chains.flights.is_empty(),"departing caster cancels flights")
	_stress([T.SIZE,T.CHAIN,T.DIP,T.HASTE],[B.BRINE_BOLT,B.ARC_LIGHTNING,B.OIL_FLASK,B.FIREBOLT,B.SNOWBALL,B.STONE_SHOT],true)
	_stress([T.LEFTOVERS,T.WORKS,T.CHAIN,T.HASTE],[B.ACID_SPRAY,B.ROT_AURA,B.ROT_BOMB,B.FLAME_BEAM,B.STICKY_BOUNCE,B.ARC_LIGHTNING],true)
	_stress([T.GRAVY,T.HEALTH,T.LOYALTY,T.CHAIN],[B.GRISTLE_AURA,B.GRISTLE_SWEEP,B.GRISTLE_ON_HIT,B.BLOOD_PRICE,B.SNOWBALL,B.STONE_SHOT],true)
	_stress([T.STAFF,T.LOYALTY,T.HASTE,T.SPEED],[B.STORM_RANGED,B.FLAME_RANGED,B.SENTRY,B.RICOCHET,B.FLAME_ON_HIT,B.FROST_AURA],false)
	await game.ui.audio.finish_playback()
	game.queue_free()
	await process_frame
	await process_frame
	if not failed: print("TOME_TEST PASS")
	quit(1 if failed else 0)

func _deals():
	for hero in game.Progress.HEROES.size():
		var row = game.Progress.HEROES[hero]
		var mask := game.Progress.unlocked(0 if row[2]=="" else 1 << game.Progress.BADGES.keys().find(row[2]))
		var has_engine := T.ENGINES.values().any(func(spells): return row[1] in spells)
		var partner := [0,0]
		var drops := [0,0]
		var repeats := 0
		var errors := 0
		for i in TRIALS:
			var roller := game.PLAYER.new()
			roller.equip(hero,mask)
			var kit = roller.build
			kit.rng.seed = i
			for rare in 2:
				var code:int = kit.roll_item(roller,rare==1)
				if code in [8,12,13]: drops[rare] += 1
				if code==26:
					if B.SPELLS[row[1]].kind not in ["Beam","Orbit","Summon","Deployable","Drift","Trap"]: errors += 1
				elif code in Build.KEYED and row[1] not in Build.KEYED[code]: errors += 1
				if not kit.item_eligible(code,roller,kit._item_sources()) or (rare and Build.item_rarity(code)<2) or code==11: errors += 1
			kit.rng.seed = i
			var hand:Array = kit.level_choices(roller)
			var replay := Build.new()
			replay.held = kit.held.duplicate()
			replay.rng.seed = i
			if hand!=replay.level_choices(roller): errors += 1
			var card = hand[2]
			if card.kind!="tome": errors += 1
			elif has_engine:
				if card.code not in T.ENGINES or not T.matches(kit,card.code): errors += 1
			elif card.code not in [T.SIZE,T.CHAIN]: errors += 1
			kit.apply_choice(roller,card)
			var next:Array = kit.level_choices(roller)
			if next[2].code==card.code and next[2].rank==2: repeats += 1
			var third:Array = kit.level_choices(roller)
			if third[2].code==card.code or third[2].code not in [T.SIZE]+T.ENGINES.keys(): errors += 1
			if hand[1].code in kit.partners(): partner[0] += 1
			elif next[1].code in kit.partners(): partner[1] += 1
			elif kit.partners().any(roller.usable): errors += 1
			if not roller.usable(hand[1].code) or not roller.usable(next[1].code): errors += 1
			roller.free()
		print("DEALS ",game.Progress.HEROES[hero][0]," seeds=",TRIALS," partner first/second=",partner,
			" next rank=",repeats," power/haste/crit normal/rare=",drops," errors=",errors)
		check(errors==0 and repeats==TRIALS,"Starter deals for hero %d"%hero)

func _reset_build():
	p.build = Build.new()
	p.max_hp = 100.0
	p.hp = p.max_hp
	p.power = 1.0
	p.haste = 1.0
	p.speed_mult = 1.0

func _mixed():
	_reset_build()
	var kit = p.build
	kit.held = [Vector2i(B.STONE_SHOT,1)]
	var allowed:int = p.allowed
	p.allowed = (1<<B.SNOWBALL) | (1<<B.CLEAVE)
	kit.rng.seed = 47
	for i in 4:
		var hand:Array = kit.level_choices(p)
		check(hand[1].code in [B.SNOWBALL,B.CLEAVE],"enabled spells only")
	p.allowed = allowed
	game._begin_personal_boon(1,false)
	game._timeout_pick(1)
	check(kit.tomes.ranks.is_empty() and kit.stats.Damage==6 and not game.busy,"timeout takes a bonus without filling a slot")
	for id in [T.SIZE,T.HASTE,T.POWER,T.DIP]:
		kit.tomes.change(p,id,1)
		var hand:Array = kit.boon_choices(false)
		if kit.tomes.ranks.size()<4:
			check(hand.any(func(c): return c.upgrade) and hand.any(func(c): return not c.upgrade),"mixed shrine")
	var seen := {}
	for i in 2:
		var hand:Array = kit.level_choices(p)
		for c in hand:
			if c.kind=="tome": seen[c.code] = true
		kit.level_choices(p,hand)
	check(seen.size()==4 and not kit.tomes.pending,"four pending first upgrades in two new hands")
	kit.tomes.change(p,T.SIZE,4)
	kit.tickets = 100
	game._begin_personal_boon(1,false)
	game.trade("reroll")
	check(kit.tickets==100 and not kit.level_rerolls,"three remaining upgrades reroll for free when identical")
	game._timeout_pick(1)
	check(kit.tomes.ranks.values().has(2),"timeout prefers an owned rank")
	kit.held = [Vector2i(B.BRINE_BOLT,1),Vector2i(B.ARC_LIGHTNING,1),Vector2i(B.STONE_SHOT,1)]
	var sources:Dictionary = kit._item_sources()
	for i in TRIALS:
		var code:int = kit.roll_item(p,i%2==0)
		check(code not in [0,1,4,11,20,21,22,23,25,26],"mixed drops need working triggers")
	check(kit.item_eligible(24,p,sources),"eligible wet targeting item")
	kit.stats.CritChance = 100
	check(not kit.item_eligible(13,p,sources),"no crit after cap")
	print("MIXED enabled spells, four pending reoffers, shrine timeouts, no reroll charge, 1000 drops")

func _caps():
	_reset_build()
	var kit = p.build
	kit.rng.seed = 12
	kit.held = [Vector2i(0,5),Vector2i(3,5),Vector2i(4,5),Vector2i(6,5),Vector2i(7,5),Vector2i(8,5)]
	kit.receive(p,12)
	var before:float = p.power
	for id in [T.POWER,T.CHAIN,T.SIZE,T.HEALTH]:
		check(kit.tomes.change(p,id,4),"four separate books")
	check(not kit.tomes.change(p,T.DIP,1) and kit.held.size()==6,"no fifth book")
	check(kit.tomes.change(p,T.POWER,-4) and is_equal_approx(p.power,before),"tome removal preserves loot")
	kit.tomes.change(p,T.POWER,4)
	var replica := T.new()
	replica.sync(kit.tomes.packed())
	check(replica.ranks.keys()==kit.tomes.ranks.keys() and replica.ranks==kit.tomes.ranks,"four ordered books round-trip")
	for count in 4:
		var boon:Array = kit.boon_choices(true)
		var card = boon[0]
		check(boon.size()==3 and card.kind=="tome" and card.extra and card.rank==5,"clipped gold rank compensated")
		var old:int = kit.stats.Damage
		kit.apply_choice(p,card)
		check(kit.stats.Damage==old+6+(8 if card.code==T.POWER else 0) and kit.apply_choice(p,card)=="","stale rank rejected")
	var full:Array = kit.level_choices(p)
	var other:Array = kit.level_choices(p,full)
	check(full.size()==3 and other.size()==3 and full.all(func(c): return c.kind=="stat" and c not in other),"finite exhausted reroll")
	for id in [1,23,24,25]:
		kit.receive(p,id)
		check(not kit.item_eligible(id,p,kit._item_sources()),"no duplicate targeting rule")
	p.hp = 0.0
	kit.receive(p,7)
	check(p.hp==0,"max health never revives")
	p.hp = p.max_hp
	print("CAPS six spells, four tomes, clipped gold, exhausted reroll, independent stacks")

func _ownership():
	_reset_build()
	game._spawn(2,1)
	var mate = game.players[2]
	mate.position = Vector3(30,0,0)
	p.build.tomes.change(p,T.DIP,3)
	var e = d._spawn(R.BRUTE,Vector3.ZERO)
	d._damage(e,10,e.pos,B.CLEAVE,2)
	d._damage(e,10,e.pos,B.STONE_SHOT,1)
	d._damage(e,10,e.pos,B.STONE_SHOT,1)
	check(is_equal_approx(e.full-e.hp,32.7),"Double Dip counts a teammate's hit, and each hit strengthens the next")
	for i in 5: d._damage(e,10,e.pos,B.STONE_SHOT,1)
	e.hp = e.full
	d._damage(e,10,e.pos,B.STONE_SHOT,1)
	check(is_equal_approx(e.full-e.hp,14.5),"Double Dip stops growing after five hits")
	e.hp = e.full
	game.elapsed += 2.1
	for i in 2: d._damage(e,10,e.pos,B.STONE_SHOT,1)
	check(is_equal_approx(e.full-e.hp,20.9),"Double Dip starts over after two seconds")
	e.hp = e.full
	p.build.tomes.change(p,T.CHAIN,5)
	var near = d._spawn(R.GRUNT,Vector3.RIGHT)
	var far = d._spawn(R.GRUNT,Vector3.RIGHT*4)
	d._damage(e,150,e.pos,B.CLEAVE,1)
	d.chains.step()
	check(near.hp<=0 and far.hp==far.full and not d.chains.flights and not d.chains.triggers,"kill splash cannot recurse")
	d.step += d.chains.RECOVERY
	var victim = d._spawn(R.GRUNT,Vector3.RIGHT*9)
	var witness = d._spawn(R.BRUTE,Vector3.RIGHT*10)
	victim.ice = 2.0
	d.arsenal._hit(d,1,B.STONE_SHOT,victim,p.position,1.0,40)
	d.chains.step()
	check(witness.hp<witness.full and not d.chains.flights,"lethal shatter splashes without a jump target")
	var state:Array = bytes_to_var(game._snapshot_packet(game._snapshot_roster(),d.snapshot()).decompress_dynamic(65536,FileAccess.COMPRESSION_DEFLATE))
	game.host = false
	p.build = Build.new()
	game._sync(9,state[0],state[1],state[2],state[3])
	check(p.build.tomes.ranks=={T.DIP:3,T.CHAIN:5} and mate.build.tomes.ranks.is_empty(),"peer receives ranked loadout without applying bonuses twice")
	game.host = true
	game._peer_left(2)
	d.enter_stage(1,game.elapsed)
	check(not d.chains.ready and not d.chains.flights,"reset transient hits on stage transition")
	print("OWNERSHIP expiry, co-op combo, nonrecursive splash, compressed roster")

func _shot(label:String):
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(label+".png"))

func _cards():
	_reset_build()
	p.equip(0,game.profile.available())
	p.build.rng.seed = 38
	game._begin_level_up()
	await _shot("first-pick")
	p.build.held = [Vector2i(B.SNOWBALL,3),Vector2i(B.STONE_SHOT,2),Vector2i(B.CLEAVE,1),
		Vector2i(B.BRINE_BOLT,2),Vector2i(B.ARC_LIGHTNING,1),Vector2i(B.FIREBOLT,1)]
	for code in [2,3,6,7,9,13,19,20,21,24]: p.build.receive(p,code)
	for id in [T.CHAIN,T.SIZE,T.DIP,T.HASTE]: p.build.tomes.change(p,id,2)
	game._begin_level_up()
	await _shot("mid-run")
	game.choices = [[B.CLEAVE,2,true],[B.BACKSPLASH,5,true],[B.ARC_LIGHTNING,1,false]].map(func(c): return {"kind":"spell",
		"code":c[0],"tier":c[1],"upgrade":c[2],"rarity":clampi(c[1]-1,0,3),"title":"","description":B.TOP_TIPS[c[0]] if c[1]==5 else B.hint(c[0])[1]})
	await _shot("spells")
	var wordy := B.TOP_TIPS.keys()
	wordy.sort_custom(func(a,b): return B.TOP_TIPS[a].length()>B.TOP_TIPS[b].length())
	game.choices = wordy.slice(0,3).map(func(code): return {"kind":"spell","code":code,"tier":5,"upgrade":true,"rarity":3,"title":"","description":B.TOP_TIPS[code]})
	await _shot("tier-five")
	p.build.held[5] = Vector2i(B.STORM_RANGED,1)
	game.choices = [T.SPEED,T.STAFF,T.LOYALTY].map(func(id): return p.build.tomes._card(id,p.build,false,false))
	await _shot("engines")
	game.choices = [T.DIP,T.CHAIN,T.CRIT].map(func(id): return p.build.tomes._card(id,p.build,false,false))
	await _shot("basics")
	game.choices = [T.WORKS,T.LOYALTY,T.LEFTOVERS].map(func(id): return p.build.tomes._card(id,p.build,true,false))
	p.build.tomes.ranks = {T.GRAVY:2,T.HEALTH:1,T.LEFTOVERS:2}
	game.choices = [T.HEALTH,T.GRAVY,T.LEFTOVERS].map(func(id): return p.build.tomes._card(id,p.build,false,false))
	await _shot("payoffs")
	p.build.held[5] = Vector2i(B.FIREBOLT,1)
	game.choices = []
	game.offers.clear()
	game.level_pause = false
	game.paused = true
	await _shot("loadout")
	for code in Build.ITEMS.size():
		if code not in p.build.loot: p.build.receive(p,code)
	await _shot("full-loadout")
	game.paused = false

# A teammate primes identical pools. The second gap leaves the nearest
# edge puddle beyond 10 m, inside the 12.4 m combined reach. Hold
# formation so damage, status and field ticks see the same crowd each time.
func _reaction(element:int,books:int,prepared:bool):
	d.enter_stage(1,game.elapsed)
	d.events.clear()
	_reset_build()
	var kit = p.build
	var opener:int = {R.SNOW:B.SNOWBALL,R.FIRE:B.OIL_FLASK,R.SHOCK:B.BRINE_BOLT}[element]
	var finisher:int = {R.SNOW:B.STONE_SHOT,R.FIRE:B.FIREBOLT,R.SHOCK:B.ARC_LIGHTNING}[element]
	kit.held = [Vector2i(opener,1),Vector2i(finisher,1)]
	if books&1: kit.tomes.change(p,T.SIZE,3)
	if books&2: kit.tomes.change(p,T.CHAIN,3)
	var packs := []
	var label:String = ["fire","","","shock","shatter"][element]+"-"+["base","size","chain","both"][books]
	if not prepared: label += "-dry"
	var capture:bool = folder!="" and prepared and books in [0,3]
	var gap := 11.0 if element==R.SNOW else 13.5
	for x in [-9,0,gap]:
		var pack := []
		for shift in [Vector2.ZERO,Vector2(0,-1.6),Vector2(0,1.6),Vector2(1.4,-0.8),Vector2(1.4,0.8),Vector2(1.4,2.4),Vector2(0,3.6)]:
			var mob = d._spawn(R.GRUNT,Vector3(x+shift.x,0,-5+shift.y))
			mob.wait = 90.0
			pack.append(mob)
		packs.append(pack)
	if prepared:
		for pack in packs:
			d._impact(opener,pack[0].pos,1.0,-4)
			if element==R.SNOW:
				for e in pack:
					if e.ice>0: d.encase(e)
	for mob in d.enemies.values():
		mob.full = 500.0
		mob.hp = mob.full
		mob.push = Vector3.ZERO
	d.events.clear()
	var origin:Vector3 = packs[0][0].pos
	if capture:
		for i in 45: d.parade.draw_frame(DT)
		await _shot(label+"-ready")
	match element:
		R.FIRE: d._impact(R.FIRE,origin,1,-3)
		R.SHOCK: d._chain(p,p.position+Vector3.UP,packs[0][0],1.0,{},1)
		R.SNOW: d.arsenal._hit(d,1,B.STONE_SHOT,packs[0][0],p.position,1.0,28)
	var reached := 0
	var last := 0
	for tick in 38:
		d.chains.step()
		for f in d.fields.values(): d._field_step(f,DT)
		for e in d.enemies.values():
			var place = e.pos
			d._enemy_step(e,DT)
			e.pos = place
		var count := 0
		for pack in packs:
			if pack.any(func(e): return e.hp<e.full): count += 1
		if count>reached:
			reached = count
			last = tick
		if capture:
			d.effect(d.events)
			d.parade.draw_frame(DT)
			if tick in [2,11,20]: await _shot(label+"-"+str(tick))
		d.events.clear()
		game.elapsed += DT
		d.step += 1
	var unique := 0
	var farthest := 0.0
	for e in d.enemies.values():
		if e.hp<e.full:
			unique += 1
			farthest = maxf(farthest,e.pos.distance_to(origin))
	print("REACTION %s groups=%d unique=%d farthest=%.2fm last=%.2fs"%[label,reached,unique,farthest,last*DT])
	check(reached==([1,1,2,3][books] if prepared else 1),label+" reaches expected groups")
	check(not d.chains.flights and not d.chains.triggers,label+" chain ends")

func _limits():
	d.enter_stage(1,game.elapsed)
	_reset_build()
	var mate = game.players[2]
	mate.build.tomes.change(mate,T.CHAIN,3)
	var boss = d._spawn(R.COOK,Vector3.RIGHT*8)
	var point := Vector3.ZERO
	boss.oil = 2.0
	d.ground.pour(R.GREASE,point,2.5,1.0,4.0)
	d._impact(R.FIRE,point,1.0,1)
	d.chains.step()
	check(d.chains.flights.is_empty(),"a teammate's book cannot upgrade my aimed cast")
	d.ground.pour(R.GREASE,point,2.5,1.0,4.0)
	# An enemy carrying fresh oil can also start the combo.
	var target = d._spawn(R.BRUTE,point)
	target.oil = 1.0
	d._impact(R.FIRE,point,1.0,2)
	d.chains.step()
	check(d.chains.flights.size()==1 and boss.hp==boss.full,"aimed combo starts in flight")
	d.chains.start(2,R.FIRE,B.FIREBOLT,point,24.0)
	check(not d.chains.triggers,"same-caster recovery")
	d.step += d.chains.TRAVEL
	d.chains.step()
	check(is_equal_approx(boss.full-boss.hp,12.0) and boss.push==Vector3.ZERO,"boss takes one reduced hit without knockback")
	d.step += d.chains.RECOVERY
	boss.ice = 1.0
	d.chains.start(2,R.SNOW,B.STONE_SHOT,point,28.0)
	d.chains.step()
	check(d.chains.flights.size()==1,"next sequence starts after recovery")
	print("LIMITS aimed ownership, delayed boss damage, recovery")

func _stress(books:Array,spells:Array,chaining:bool):
	d.enter_stage(1,game.elapsed)
	d.next_spawn = INF
	d.rng.seed = 47173
	for i in range(1,4):
		if not game.players.has(i+1): game._spawn(i+1,i)
	d.automatic.clear()
	for id in game.order:
		var wizard = game.players[id]
		wizard.build = Build.new()
		wizard.haste = 1.0
		for book in books: wizard.build.tomes.change(wizard,book,5)
		for spell in spells: wizard.build.held.append(Vector2i(spell,3))
		game.invulnerable[id] = INF
	var peak := 0
	var most := Vector2i.ZERO
	var crew := 0
	var samples := []
	var active := 0
	for i in 240:
		while d.enemies.size()<88:
			d._spawn(R.GRUNT,d._spawn_point(d.serial,d.rng.randf_range(9,23)))
		game.elapsed += DT
		var start := Time.get_ticks_usec()
		d.tick(DT,{})
		samples.append(Time.get_ticks_usec()-start)
		if d.chains.flights: active += 1
		most = most.max(Vector2i(d.shots.size(),d.fields.size()))
		for id in game.order: crew = maxi(crew,_crew(id).size())
		if i%4==0: peak = maxi(peak,game._snapshot_packet(game._snapshot_roster(),d.snapshot()).size())
		check(d.chains.flights.size()<=8,"bounded flights")
	samples.sort()
	print("TOME_STRESS four wizards / 88 enemies / rank 5 ","chains" if chaining else "crew and cards"," tick_p95_ms=",samples[227]/1000.0," peak_bytes=",peak," flight_ticks=",active," shots/fields=",most," crew=",crew)
	check((active>0 or not chaining) and d.kills>0,"moving crowd exercises combo logic")
	check(most.x<=d.MAX_SHOTS and most.y<=d.MAX_FIELDS,"shot and field limits hold")
	check(chaining or (crew>3 and crew<=d.Arsenal.CREW_SQUAD+3),"extra hands stop near the squad limit")

func _crew(id:=1) -> Array:
	return d.fields.values().filter(func(f): return f.type>=d.Arsenal.OBJECT and f.get("owner",-1)==id and B.SPELLS[f.type-d.Arsenal.OBJECT].kind in ["Summon","Deployable"])

func _clean(spells:=[],book:=-1,rank:=1):
	d.enter_stage(1,game.elapsed)
	d.next_spawn = INF
	d.automatic.clear()
	d.events.clear()
	_reset_build()
	p.position = Vector3(0,0,6)
	p.velocity = Vector3.ZERO
	for slot in spells: p.build.held.append(slot if slot is Vector2i else Vector2i(slot,1))
	if book>=0: p.build.tomes.change(p,book,rank)

func _beat():
	game.elapsed += DT
	d.tick(DT,{})
	d.events.clear()

# A body too tough to die, held still.
func _post(pos:Vector3,hp:=1e6) -> Dictionary:
	var e = d._spawn(R.BRUTE,pos)
	e.hp = hp
	e.full = hp
	e.stuck = 1e6
	return e

func _engines():
	var kit := Build.new()
	for id in [T.GRAVY,T.LEFTOVERS]: kit.tomes.ranks[id] = 5
	for id in [T.HEALTH,T.SIZE]: kit.tomes.ranks[id] = 1
	var copy := T.new()
	copy.sync(kit.tomes.packed())
	check(copy.ranks==kit.tomes.ranks and copy.ranks.keys()==kit.tomes.ranks.keys(),"books past the eighth round-trip")
	# Two matching spells call for their engine within two fresh hands.
	for case in [[T.STAFF,B.STORM_RANGED,B.SENTRY],[T.SPEED,B.CLEAVE,B.ROT_AURA],[T.LOYALTY,B.RICOCHET,B.FLAME_ON_HIT],
		[T.LEFTOVERS,B.ACID_SPRAY,B.ROT_BOMB],
		[T.GRAVY,B.BLOOD_PRICE,B.GRISTLE_ON_HIT],[T.GRAVY,B.GRISTLE_AURA,B.GRISTLE_SWEEP]]:
		var missed := 0
		for i in TRIALS:
			kit = Build.new()
			kit.rng.seed = i
			kit.held = [Vector2i(case[1],1),Vector2i(case[2],1)]
			var seen := false
			for hand in 2: seen = kit.level_choices(null).any(func(c): return c.kind=="tome" and c.code==case[0]) or seen
			if not seen: missed += 1
		check(missed==0,"%s offered for a matching pair, missed %d"%[T.BOOKS[case[0]][0],missed])
	kit = Build.new()
	kit.held = [Vector2i(B.STONE_SHOT,1)]
	check(not kit.tomes._available(kit,T.STAFF) and kit.tomes._available(kit,T.LOYALTY),"no staff to hire without an ally spell")
	kit.held = [Vector2i(B.STORM_RANGED,1)]
	check(kit.tomes._available(kit,T.STAFF) and not kit.tomes._available(kit,T.LOYALTY),"no loyalty card without a spell to give away")
	kit.held = [Vector2i(B.STONE_SHOT,1),Vector2i(B.SNOWBALL,1)]
	check(not kit.tomes._available(kit,T.LEFTOVERS) and kit.tomes._available(kit,T.WORKS),"leftovers need a burn or poison")
	kit.held = [Vector2i(B.ROT_AURA,1)]
	check(kit.tomes._available(kit,T.LEFTOVERS) and not kit.tomes._available(kit,T.WORKS),"the works need two statuses")
	check(not kit.tomes._available(kit,T.GRAVY),"no gravy without a spell that heals")
	print("ENGINES packing, early offers, eligibility")

func _speed():
	_clean([B.STONE_SHOT])
	var e = _post(Vector3(0,0,-14))
	p.velocity = Vector3(0,0,-38)
	d._cast_step(1,p,DT,{})
	var shot = d.shots.values()[0]
	check(shot.vel.length()>70 and is_equal_approx(shot.power,1.0),"shots leave a surfing wizard behind, without the tome's power")
	_clean([B.STONE_SHOT])
	_post(Vector3(0,0,26))
	p.velocity = Vector3(0,0,-38)
	d._cast_step(1,p,DT,{})
	check(is_equal_approx(d.shots.values()[0].vel.length(),36.0),"shots fired backwards keep their speed")
	for case in [[9.0,1,1.0],[38.0,1,1.174],[38.0,5,1.87],[60.0,5,1.99]]:
		_clean([B.STONE_SHOT],T.SPEED,case[1])
		_post(Vector3(0,0,-14))
		p.velocity = Vector3.RIGHT*case[0]
		d._cast_step(1,p,DT,{})
		check(is_equal_approx(d.shots.values()[0].power,case[2]),"power at %d m/s, rank %d"%[case[0],case[1]])
	p.velocity = Vector3.ZERO
	game.elapsed += 0.5
	d._pace(1,p)
	check(d.momentum(1,p)>1.9,"a landing keeps the speed")
	game.elapsed += 0.5
	d._pace(1,p)
	check(d.momentum(1,p)==1.0,"standing still loses it")
	# A pulse reaches everybody passed since the last one.
	for rank in 2:
		for spell in [B.ROT_AURA,B.CLEAVE]:
			_clean([spell])
			if rank: p.build.tomes.change(p,T.SPEED,1)
			_post(Vector3(0,0,-19))
			p.position = Vector3(0,0,6)
			d._cast_step(1,p,DT,{})
			var passed = _post(Vector3(2,0,-1))
			var wide = _post(Vector3(9,0,-1))
			game.elapsed += 0.4
			p.position = Vector3(0,0,-9)
			d.automatic.clear()
			d._cast_step(1,p,DT,{})
			check((passed.hp<passed.full)==(rank==1) and wide.hp==wide.full,"%s covers the stretch only with the tome"%B.SPELLS[spell].title)
	p.velocity = Vector3.ZERO
	print("SPEED shots, power, coasting, swept pulses")

func _staff():
	for rank in [0,1,5]:
		_clean([B.STORM_RANGED])
		if rank: p.build.tomes.change(p,T.STAFF,rank)
		p.haste = 1.5
		_post(Vector3(0,0,-4))
		d._cast_step(1,p,DT,{})
		var crew := _crew()
		check(crew.size()==1+T.staff(rank),"rank %d fills the crew in one cast"%rank)
		d.automatic.clear()
		d._cast_step(1,p,DT,{})
		check(_crew().size()==crew.size(),"and no further")
		for i in 40: for f in crew: d.arsenal.step(d,f,DT)
		for a in crew:
			for b in crew: check(is_same(a,b) or a.pos.distance_to(b.pos)>0.8,"allies keep apart")
		var wait:float = 0.75/(1.5*(1+0.15*rank) if rank else 1.0)
		crew[0].tick = 0.0
		d.arsenal.step(d,crew[0],DT)
		check(is_equal_approx(crew[0].tick,wait),"allies share cast speed only with the tome")
	_clean([Vector2i(B.NECROMANCY,1)],T.STAFF,5)
	_post(Vector3(0,0,-4))
	d.ground.pour(R.BLOOD,p.position,1.2,1.0,12.0)
	d._cast_step(1,p,DT,{})
	check(_crew().size()==1,"one pool raises one sausage")
	_clean([Vector2i(B.SENTRY,1)],T.STAFF,5)
	_post(Vector3(0,0,-4))
	for i in 5:
		d.automatic.clear()
		d._cast_step(1,p,DT,{})
	check(_crew().size()==6,"carts replace the oldest past the limit")
	print("STAFF full crews, spacing, shared haste, blood, limits")

func _loyalty():
	_clean([B.STONE_SHOT,B.ROT_AURA,B.STORM_RANGED],T.LOYALTY,1)
	var e = _post(Vector3(0,0,-4))
	for i in 7:
		d._damage(e,1,e.pos,B.STONE_SHOT,1)
		d.loyalty.step()
		d.step += 1
	check(e.toxic==0 and is_equal_approx(d.loyalty.cards[1],7),"seven punches wait")
	d._damage(e,1,e.pos,B.STONE_SHOT,1)
	d.loyalty.step()
	check(e.toxic>0 and d.loyalty.cards[1]<0.01 and d.events.any(func(v): return v[0]=="ticket"),"the eighth casts the other spell, which adds no punches")
	# The next turn skips the familiar, and what it throws stays free.
	d.step += 60
	d.loyalty.cards[1] = 7.5
	d._damage(e,1,e.pos,B.ROT_AURA,1)
	d.loyalty.step()
	check(d.shots.is_empty(),"an aura hit is worth less than a shot")
	d.loyalty.cards[1] = 8.0
	d.step += 1
	d._damage(e,1,e.pos,B.ROT_AURA,1)
	d.loyalty.step()
	check(d.shots.size()==1 and d.shots.values()[0].free and is_equal_approx(d.shots.values()[0].power,1.0),"free shot at full power")
	var before:float = d.loyalty.cards[1]
	var hp:float = e.hp
	d._index_enemies(d.enemies.values())
	for i in 20: for shot in d.shots.values(): d._fly(shot,DT)
	check(e.hp<hp and d.loyalty.cards[1]==before and not d.loyalty.active,"free shot lands without punching")
	_clean([B.FLAME_ON_HIT],T.LOYALTY,5)
	e = _post(Vector3(0,0,-4))
	d.loyalty.cards[1] = 6.0
	d._damage(e,1,e.pos,B.FLAME_ON_HIT,1)
	d.loyalty.step()
	d._index_enemies(d.enemies.values())
	for i in 6: for shot in d.shots.values(): d._fly(shot,DT)
	check(d.shots.size()>0 and d.shots.values().all(func(s): return s.free),"a lone spell repeats, and its shards stay free")
	_clean([B.FLAME_BOMB,B.STONE_SHOT],T.LOYALTY,1)
	for i in 40: d._damage(_post(Vector3(i*0.1,0,-4)),1,Vector3.ZERO,B.FLAME_BOMB,1)
	check(is_equal_approx(d.loyalty.cards[1],2.0),"a crowd is worth two punches at most")
	d.step += 1
	var body = _post(Vector3(0,0,-4))
	d._damage(body,1,body.pos,-1,1)
	d._drain(body,5,"fire")
	check(is_equal_approx(d.loyalty.cards[1],2.0),"statuses and bursts add none")
	print("LOYALTY punches, turns, no recursion, crowd limit")

# Every way a status can start should name the wizard behind it.
func _leftovers():
	var ways := {
		"direct hit":[B.ACID_SPRAY,"toxic_by"],"aura":[B.ROT_AURA,"toxic_by"],"fire bomb":[B.FLAME_BOMB,"burn_by"],
		"familiar":[B.ROT_RANGED,"toxic_by"],"beam":[B.FLAME_BEAM,"burn_by"],"cheese":[B.NACHO_PUMP,"burn_by"],
		"lightning":[B.ARC_LIGHTNING,"jolt_by"],
	}
	for way in ways:
		_clean([ways[way][0]])
		var e = _post(Vector3(0,0,1))
		for i in 150: _beat()
		check(e[ways[way][1]]==1 and d.culprit==-1,"%s names its wizard"%way)
	# Puddles keep their owner, and lightning belongs to whoever sent it.
	_clean()
	d.culprit = 1
	d.ground.pour(R.ACID,Vector3.ZERO,1.5,1.0,4.0)
	d.culprit = 2
	d.ground.electrify(Vector3.ZERO,1.0,1.0,1.0)
	d.culprit = -1
	var wader = _post(Vector3.ZERO)
	for i in 30: _beat()
	check(wader.toxic_by==1 and wader.jolt_by==2,"poured acid and a teammate's charge stay apart")
	_clean()
	d.ground._drop(R.ACID,Vector3.ZERO,1.2,0.6,3.0,true)
	wader = _post(Vector3.ZERO)
	for i in 30: _beat()
	check(wader.toxic>0 and wader.toxic_by==-1,"enemy spit belongs to nobody")
	d.culprit = 2
	d.poison(wader,1.0,50.0)
	d.culprit = 1
	d.poison(wader,3.0,8.0)
	check(wader.toxic_by==2 and wader.venom==50.0,"the stronger dose keeps its owner")
	d.culprit = -1
	# Extra damage, and only on the owner's own statuses.
	for case in [[0,1,8.0],[1,1,9.6],[5,1,16.0],[5,2,8.0]]:
		_clean()
		if case[0]: p.build.tomes.change(p,T.LEFTOVERS,case[0])
		var e = _post(Vector3.ZERO)
		e.toxic = 9.0
		e.venom = 8.0
		e.toxic_by = case[1]
		for i in 60: _beat()
		check(absf(e.full-e.hp-case[2])<0.3,"rank %d status damage"%case[0])
	# A dying body feeds its nearest neighbours, weaker each time.
	for rank in [0,1,5]:
		_clean()
		if rank: p.build.tomes.change(p,T.LEFTOVERS,rank)
		var e = _post(Vector3.ZERO,0.01)
		for i in 9: _post(Vector3.RIGHT.rotated(Vector3.UP,i*TAU/9)*4)
		e.toxic = 3.0
		e.venom = 20.0
		e.toxic_by = 1
		_beat()
		var sick = d.enemies.values().filter(func(m): return m.toxic>0)
		check(sick.size()==T.heirs(rank),"rank %d reaches %d bodies, not %d"%[rank,T.heirs(rank),sick.size()])
		check(sick.all(func(m): return is_equal_approx(m.venom,20*T.share(rank)) and m.toxic_by==1),"heirs get a weaker dose under the same name")
	# Oil doubles a fresh burn. A handed-on burn must not double again.
	_clean([],T.LEFTOVERS,5)
	var line := []
	for i in 12:
		var e = _post(Vector3(i*1.5-9,0,0),30.0)
		e.oil = 60.0
		line.append(e)
	line[0].burn = 3.0
	line[0].heat = 40.0
	line[0].burn_by = 1
	var hottest := 0.0
	for i in 600:
		_beat()
		for e in d.enemies.values(): hottest = maxf(hottest,e.heat)
	check(hottest<=40.0,"handed-on fire never gets hotter")
	# In an endless crowd of frail bodies the gas each one lets out keeps
	# going, book or not. Whatever is stronger than that has to fade.
	for rank in [0,5]:
		_clean()
		if rank: p.build.tomes.change(p,T.LEFTOVERS,rank)
		var source = _post(Vector3.ZERO,1.0)
		source.toxic = 3.0
		source.venom = 60.0
		source.toxic_by = 1
		var strong := 0
		for i in 1800:
			while d.enemies.size()<40: _post(Vector3(d.rng.randf_range(-4,4),0,d.rng.randf_range(-4,4)),1.0)
			_beat()
			if d.enemies.values().any(func(e): return e.toxic>0 and e.venom>6.0): strong = i
		print("OUTBREAK rank ",rank," stronger than gas for ",snappedf(strong*DT,0.1),"s, still gassy ",d.enemies.values().any(func(e): return e.toxic>0))
		check(rank==0 or strong<1500,"an outbreak fades to gas even in an endless crowd")
	# A status kill splashes for Chain Reaction, once.
	for books in [[T.CHAIN],[T.LEFTOVERS],[T.CHAIN,T.LEFTOVERS]]:
		_clean()
		for book in books: p.build.tomes.change(p,book,1)
		var e = _post(Vector3.ZERO,0.01)
		var near = _post(Vector3.RIGHT*1.5)
		e.burn = 2.0
		e.heat = 20.0
		e.burn_by = 1
		_beat()
		check((near.full-near.hp>30)==(books.size()==2) and not d.chains.flights,"status kills splash only with both books")
	print("LEFTOVERS ownership, damage, heirs, fading, splash")

func _works():
	for kinds in 5:
		_clean([B.STONE_SHOT],T.WORKS,3)
		var e = _post(Vector3.ZERO)
		for status in ["toxic","burn","goo","shock"].slice(0,kinds): e[status] = 5.0
		d._damage(e,100,Vector3.BACK,B.STONE_SHOT,1)
		check(absf(e.full-e.hp-100*(1+0.18*kinds))<0.2,"%d statuses add %d%%"%[kinds,18*kinds])
		check(d.events.any(func(v): return v[0]=="works")==(kinds>=3),"three statuses show")
		var before:float = e.hp
		d._damage(e,100,Vector3.BACK,B.STONE_SHOT,2)
		check(absf(before-e.hp-100)<0.2,"only for the wizard with the book")
	_clean([],T.WORKS,5)
	var e = _post(Vector3.ZERO)
	e.ice = 5.0
	e.cube = 5.0
	check(d.statuses.count(e)==1,"chilled and frozen are one status")
	print("WORKS distinct statuses, owner only, flourish")

# The upgrade card promises these numbers for every ordinary spell.
func _tiers():
	_clean()
	var step:float = d.cast_power(1,p,3)-d.cast_power(1,p,2)
	check(is_equal_approx(step,0.45),"a tier adds 45% of base power")
	_clean([Vector2i(B.STONE_SHOT,1),Vector2i(B.STONE_SHOT,2)])
	_post(Vector3(0,0,-4))
	d._cast_step(1,p,DT,{})
	check(is_equal_approx(d.automatic[1][0]/d.automatic[1][1],1.1),"and 10% cast speed")
	# Backsplash casts itself, so it has to apply its own tier.
	for tier in [1,3,5]:
		_clean([Vector2i(B.BACKSPLASH,tier)])
		d.arsenal.retaliation.clear()
		d.arsenal.on_hurt(d,1,p)
		check(d.shots.size()==(16 if tier==5 else 8) and d.shots.values().all(func(s): return is_equal_approx(s.power,1+0.45*(tier-1)) and s.tier==tier),"backsplash power at tier %d"%tier)
		check(is_equal_approx(d.arsenal.retaliation[1]-game.elapsed,B.cooldown(B.BACKSPLASH,1+0.1*(tier-1))),"backsplash speed at tier %d"%tier)
	d.arsenal.retaliation.clear()
	var plain := range(B.SPELLS.size()).filter(func(code): return not B.TOP_TIPS.has(code))
	check(plain==[B.DISCUS,B.SQUEEZE_BOTTLE,B.NECROMANCY],"every spell that changes at tier 5 says how")
	for tier in [3,4]:
		_clean([Vector2i(B.SKEWER,tier)])
		var card:Dictionary = p.build._roll_spell_card(p,{},true,false)
		check(card.tier==tier+1 and (card.description==B.TOP_TIPS[B.SKEWER])==(tier==4),"only the last upgrade describes tier 5")
	print("TIERS card text matches power and speed")

func _heft():
	for case in [[0,60,1.0],[1,0,1.06],[1,40,1.26],[5,0,1.3]]:
		_clean([B.STONE_SHOT])
		if case[0]: p.build.tomes.change(p,T.HEALTH,case[0])
		p.build.add(p,"MaxHealth",case[1])
		check(is_equal_approx(d.cast_power(1,p,1),case[2]),"rank %d and %d other health"%[case[0],case[1]])
	var frail := game.PLAYER.new()
	frail.equip(2,game.profile.available())
	frail.build.tomes.change(frail,T.HEALTH,1)
	check(frail.max_hp==98 and is_equal_approx(d.heft(frail),1.06),"a frail hero counts from their own start")
	frail.free()
	print("HEFT bonus health from any source, per hero")

func _gravy():
	_clean([B.GRISTLE_AURA],T.GRAVY,1)
	var near = _post(p.position+Vector3(5,0,0))
	var far = _post(p.position+Vector3(12,0,0))
	d.heal(1,29)
	d.gravy.step()
	check(near.hp==near.full and p.hp==p.max_hp,"healing at full health counts, and the boat waits until full")
	d.heal(1,1)
	d.gravy.step()
	check(is_equal_approx(near.full-near.hp,30.0) and far.hp==far.full and d.gravy.filled[1]<0.01,"a full boat hits everyone close for a share of max health")
	check(d.events.any(func(v): return v[0]=="gravy") and not d.loyalty.active,"and shows")
	d.heal(1,500)
	d.gravy.step()
	check(d.gravy.filled[1]==60.0 and is_equal_approx(near.full-near.hp,30.0),"it needs a moment and holds two helpings")
	d.step += d.gravy.RECOVERY
	near.pos = p.position+Vector3(40,0,0)
	d.gravy.step()
	check(d.gravy.filled[1]==60.0,"nobody close, nothing wasted")
	p.hp = 0.0
	d.heal(1,20)
	check(p.hp==0,"healing never revives")
	# Kills and damage from a blast must not fill the next one.
	_clean([],T.GRAVY,5)
	p.build.add(p,"Leech",100)
	var ranks = p.ranks
	p.ranks = ranks.duplicate()
	p.ranks[game.Progress.BITE] = 5
	p.hp = 10.0
	for i in 12: _post(p.position+Vector3(3,0,0),5.0)
	d.gravy.filled[1] = 15.0
	_beat()
	check(d.kills>0 and d.gravy.filled[1]<0.01 and p.hp>=22,"leech from a blast heals without filling")
	check(d.gravy.spilled>0,"blast damage is set apart from Bite's")
	p.ranks = ranks
	game._physics_process(DT)
	check(d.gravy.filled[1]<1.0 and d.gravy.spilled==0,"Bite pays out without filling")
	# Every spell that heals has to reach the boat.
	for spell in T.ENGINES[T.GRAVY]:
		_clean([spell],T.GRAVY,1)
		for i in 6: _post(p.position+Vector3(0,0,-2-i*0.5))
		var most := 0.0
		for i in 200:
			_beat()
			most = maxf(most,d.gravy.filled.get(1,0.0))
		check(most>0,"%s fills the boat"%B.SPELLS[spell].title)
	print("GRAVY threshold, overheal, range, recovery, no recursion")

func _buffet():
	var spells := [B.GRISTLE_AURA,B.GRISTLE_SWEEP,B.GRISTLE_ON_HIT,B.BLOOD_PRICE]
	_bout(spells,-1,0,false)
	var plain := _lost()
	var line := "BUILD Blood Buffet: base %.0f"%plain
	var scores := {}
	for case in [[T.GRAVY,1],[T.GRAVY,3],[T.GRAVY,5],[T.HEALTH,1],[T.HEALTH,3],[T.HEALTH,5],[T.POWER,3],[T.LOYALTY,3],[T.SPEED,3]]:
		_bout(spells,case[0],case[1],false)
		if case[1]==3: scores[case[0]] = _lost()
		line += ", %s %d %.2fx"%[T.BOOKS[case[0]][0],case[1],_lost()/plain]
	for beef in [0,5]:
		_bout(spells,T.GRAVY,3,false,func():
			p.build.tomes.change(p,T.HEALTH,3)
			p.build.add(p,"MaxHealth",14*beef))
		line += ", both 3 and %d All Beef %.2fx"%[beef,_lost()/plain]
	print(line)
	for book in scores: check(book==T.GRAVY or scores[book]<scores[T.GRAVY],"Blood Buffet prefers Gravy Boat to %s"%T.BOOKS[book][0])

# Food Poisoning needs bodies that die, and one bout of that is noisy. Mixed
# statuses count all damage to bodies that do not, since ticks matter too.
func _plague():
	var spells := [B.ACID_SPRAY,B.ROT_AURA,B.ROT_BOMB,B.FLAME_BEAM]
	var plain := _outbreak(spells,[],0)
	var line := "BUILD Food Poisoning: base kills %.0f"%plain
	var scores := {}
	for case in [[T.LEFTOVERS,1],[T.LEFTOVERS,3],[T.LEFTOVERS,5],[T.WORKS,3],[T.POWER,3],[T.CHAIN,3],[T.LOYALTY,3]]:
		var kills := _outbreak(spells,[case[0]],case[1])
		if case[1]==3: scores[case[0]] = kills
		line += ", %s %d %.2fx"%[T.BOOKS[case[0]][0],case[1],kills/plain]
	for partner in [T.WORKS,T.CHAIN]: line += ", with %s 3 %.2fx"%[T.BOOKS[partner][0],_outbreak(spells,[T.LEFTOVERS,partner],3)/plain]
	print(line)
	for book in scores: check(book==T.LEFTOVERS or scores[book]<scores[T.LEFTOVERS],"Food Poisoning prefers Leftovers to %s"%T.BOOKS[book][0])
	var mixed := [B.ACID_SPRAY,B.STICKY_BOUNCE,B.ARC_LIGHTNING,B.SNOWBALL]
	for kit in [mixed,[B.STONE_SHOT,B.CLEAVE,B.SKEWER,B.ROT_AURA]]:
		_bout(kit,-1,0,false)
		plain = _lost()
		line = "BUILD %s: base %.0f"%["four statuses" if kit==mixed else "one status",plain]
		var best := {}
		for book in [T.WORKS,T.POWER]:
			for rank in [1,3,5]:
				_bout(kit,book,rank,false)
				best[[book,rank]] = _lost()
				line += ", %s %d %.2fx"%[T.BOOKS[book][0],rank,_lost()/plain]
		print(line)
		for rank in [1,3,5]: check((best[[T.WORKS,rank]]>best[[T.POWER,rank]])==(kit==mixed),"The Works %d pays only for variety"%rank)

# Double Dip is for a lone tough enemy. Extra Kick is for the crowd.
func _streak():
	var kits := {
		"beams":[B.FLAME_BEAM,B.STORM_BEAM],
		"aura and rings":[B.ROT_AURA,B.ONION_RING],
		"allies":[B.STORM_RANGED,B.FLAME_RANGED],
		"basics":[B.STONE_SHOT,B.CLEAVE],
		"slow":[B.FLAME_BOMB,B.STORM_STRIKE],
	}
	var crowd := 0.0
	for kit in kits:
		for lone in [true,false]:
			var plain := _duel(kits[kit],-1,0) if lone else _outbreak(kits[kit],[],0,8.0)
			var line := "DOUBLE DIP %s, %s: base %d"%[kit,"one tough enemy, full %d%% of the time"%roundi(steady*100) if lone else "crowd kills",plain]
			var best := {}
			for book in [T.DIP,T.POWER]:
				for rank in [1,3,5]:
					best[[book,rank]] = _duel(kits[kit],book,rank) if lone else _outbreak(kits[kit],[book],rank,8.0)
					line += ", %s %d %.2fx"%[T.BOOKS[book][0],rank,best[[book,rank]]/plain]
			print(line)
			var edge:float = best[[T.DIP,5]]/best[[T.POWER,5]]
			if lone: check(edge>0.98,"Double Dip keeps up with Extra Kick on one tough enemy, %s"%kit)
			else: crowd += edge/kits.size()
	# Kill counts wander by several percent a run, so judge the average.
	check(crowd<0.9,"Extra Kick clears crowds better than Double Dip")

func _duel(spells:Array,book:int,rank:int) -> float:
	_clean(spells.map(func(spell): return Vector2i(spell,2)),book,rank)
	d.rng.seed = 47173
	game.invulnerable[1] = INF
	var e := _post(p.position+Vector3(0,0,-3.5))
	steady = 0.0
	for i in 900:
		_beat()
		if e.get("streak",0)==d.STREAK and game.elapsed-e.last_time<=2.0: steady += 1.0/900
	return _lost()

func _lost() -> float:
	return d.enemies.values().reduce(func(sum,e): return sum+e.full-e.hp,0.0)

func _outbreak(spells:Array,books:Array,rank:int,reach:=18.0) -> float:
	var total := 0
	for trial in 4:
		_clean(spells.map(func(spell): return Vector2i(spell,2)))
		for book in books: p.build.tomes.change(p,book,rank)
		d.rng.seed = 47173+trial
		game.invulnerable[1] = INF
		var start:int = d.kills
		for i in 600:
			# Bodies stand in a wide ring and new ones take their place.
			while d.enemies.size()<90:
				var spot:Vector3 = Vector3.RIGHT.rotated(Vector3.UP,d.serial*2.4)*d.rng.randf_range(3,reach)
				_post(spot+p.position,100.0)
			_beat()
		total += d.kills-start
	return total/4.0

# Each build should prefer its own engine to the other two. The riding wizard
# laps the crowd at slide speed, while the others hold their ground.
func _builds():
	var loadouts := {
		T.SPEED:[B.ROLLER,B.CLEAVE,B.ROT_AURA,B.STONE_SHOT],
		T.STAFF:[B.STORM_RANGED,B.FLAME_RANGED,B.SENTRY,B.GRISTLE_TANK],
		T.LOYALTY:[B.RICOCHET,B.FLAME_VOLLEY,B.FLAME_ON_HIT,B.STORM_STRIKE],
	}
	for build in loadouts:
		var plain := _bout(loadouts[build],-1,0,build==T.SPEED)
		var line := "BUILD %s: base %d"%[T.BOOKS[build][0],plain]
		var best := 0.0
		for rank in [1,3,5]:
			var own:float = _bout(loadouts[build],build,rank,build==T.SPEED)
			line += ", rank %d %.2fx"%[rank,own/plain]
			if rank==3: best = own
		for book in [T.SPEED,T.STAFF,T.LOYALTY,T.POWER]:
			if book==build: continue
			var other := _bout(loadouts[build],book,3,build==T.SPEED)
			line += ", %s III %.2fx"%[T.BOOKS[book][0],other/plain]
			check(other<best,"%s suits its own build better than %s"%[T.BOOKS[build][0],T.BOOKS[book][0]])
		print(line)
	p.velocity = Vector3.ZERO

func _bout(spells:Array,book:int,rank:int,riding:bool,more:=Callable()) -> float:
	_clean(spells.map(func(spell): return Vector2i(spell,2)),book,rank)
	if more.is_valid(): more.call()
	d.rng.seed = 47173
	d.damage_dealt = 0.0
	game.invulnerable[1] = INF
	for i in 60: _post(Vector3.RIGHT.rotated(Vector3.UP,i*2.4)*(4+i*0.3))
	for i in 480:
		if riding:
			var angle:float = i*DT*38/14
			p.position = Vector3(cos(angle),0,sin(angle))*14
			p.velocity = Vector3(-sin(angle),0,cos(angle))*38
		_beat()
	return d.damage_dealt
