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
	p.selected = game.Book.STORM_RANGED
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
	game.queue_free()
	await process_frame
	await process_frame
	quit(1 if errors else 0)
