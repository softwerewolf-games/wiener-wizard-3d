# Run with --script tests/spell_preview.gd -- [--lightning] [--slow] [--ramp] [--capture] [--orbit]
extends "res://combat/test_combat.gd"

const DT := 1.0/60
const CASTS = {1:R.GREASE, 60:R.FIRE, 116:R.WATER, 154:R.SNOW, 273:R.GAS}
const CAPTURES = {38:"grease", 70:"chili", 78:"ignite", 104:"fire", 165:"snow", 185:"freeze", 202:"shatter", 310:"gas", 344:"feet"}
var colors = [Color("ffb825")]

func controls_enabled(): return false

func _run():
	_reset()
	combat.set_process(false)
	var park := preload("../arena/park.gd").new()
	root.add_child(park)
	combat.terrain = park.ground_height
	var wizard := preload("../actors/player.gd").new()
	root.add_child(wizard)
	wizard.setup(self,1,0,true)
	wizard.set_process(false)
	var flags := OS.get_cmdline_user_args()
	var ramp := "--ramp" in flags
	var lightning := "--lightning" in flags
	var orbit := "--orbit" in flags
	var target := Vector3(3.5,0,29) if ramp else Vector3(1,0,0)
	target.y = park.ground_height(target)
	wizard.position = target+Vector3(-1,0,9)
	wizard.position.y = park.ground_height(wizard.position)
	wizard._pitch = -0.06 if ramp else -0.21
	wizard._process(DT)
	wizard.auto_spell = -1
	var mob = combat._spawn(R.BRUTE,target)
	mob.face = PI
	var offsets := [Vector3(-3,0,-2),Vector3(4,0,-2)]
	if lightning:
		offsets = [Vector3(-4,0,1),Vector3(-8,0,-3),Vector3(-3,0,-8),Vector3(3,0,-7),Vector3(7,0,-2)]
	for offset in offsets:
		var pos:Vector3 = target+offset
		pos.y = park.ground_height(pos)
		combat._spawn(R.BRUTE,pos).face = PI
	# The preview skips the normal movement tick. Index its stationary targets once.
	combat._index_enemies(combat.enemies.values())
	var origin := wizard.position+Vector3.UP*1.17
	var aim := (target+Vector3.UP*1.15-origin).normalized()
	var casts := {62:R.WATER,157:R.WATER,194:R.SNOW} if lightning else CASTS
	var shocks := [24,107,239] if lightning else [198]
	var captures := {28:"dry",111:"soaked",243:"frozen"} if lightning else CAPTURES
	wizard.aim = aim
	for frame in range(1,290 if lightning else 391):
		elapsed += DT
		if orbit:
			var focus := target+Vector3(0,1,-1.5)
			var arm := Vector3(0,4+frame*0.042,16).rotated(Vector3.UP,frame*0.009)
			wizard.camera.position = focus+arm
			wizard.camera.look_at(focus)
		if frame==337:
			combat._shoot(R.FIRE,origin,Vector3.DOWN*36,1.0,1)
		if frame in shocks:
			wizard.selected = R.SHOCK
		combat._cast_step(1,wizard,DT,{"cast":frame in shocks})
		if frame in casts:
			wizard.selected = casts[frame]
			combat._shoot(casts[frame],origin,aim*36,1.0,2 if frame==60 else 1)
		for e in combat.enemies.values():
			for status in combat.STATUS: e[status] = maxf(e[status]-DT,0.0)
			e.hp = e.full
		for s in combat.shots.values(): combat._fly(s,DT)
		for f in combat.fields.values(): combat._field_step(f,DT)
		combat.effect(combat.events)
		combat.events.clear()
		combat.parade.draw_frame(DT)
		if "--capture" in flags and frame in captures:
			await RenderingServer.frame_post_draw
			var name := ("orbit-" if orbit else "")+("ramp-" if ramp else "")+str(captures[frame])
			var path := ProjectSettings.globalize_path("res://../artifacts/")
			DirAccess.make_dir_recursive_absolute(path)
			_check(root.get_texture().get_image().save_png(path+"fx-"+name+".png")==OK,"save "+name)
		if "--capture" in flags:
			await process_frame
		else:
			await create_timer(DT*(5 if "--slow" in flags else 1)).timeout
	print("Spell preview complete. Peak accents ",combat.parade.spell_fx.accents.peak,
		" dropped ",combat.parade.spell_fx.accents.dropped)
	quit(1 if failed else 0)
