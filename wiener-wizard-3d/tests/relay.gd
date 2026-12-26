extends SceneTree

# Requires a test-only extension and Valve's anonymous server runtime.
const Code = preload("res://net/join_code.gd")
var game
var since := Time.get_ticks_msec()

func _initialize():
	call_deferred("_start")

func _start():
	var args = OS.get_cmdline_user_args()
	var hosting = args[0]=="server"
	var api = ClassDB.instantiate("WizardSteam")
	if not api or not api.has_method("test_login") or not api.test_login():
		push_error("Install the test extension and anonymous server runtime")
		quit(1)
		return
	while api.server_id()==0:
		var problem = api.pump()
		if problem or Time.get_ticks_msec()-since>33000:
			push_error("Anonymous login failed "+problem)
			quit(1)
			return
		await process_frame
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.kind = "host" if hosting else "join"
	game.host = hosting
	game.mode = "connecting"
	var room = game.steam
	room.api = api
	room.initialized = true
	room.active = true
	if hosting:
		room.password = "FAIR"
		room.update()
		var file := FileAccess.open(args[1],FileAccess.WRITE)
		file.store_string(room.code)
		file.close()
	else:
		room.code = FileAccess.get_file_as_string(args[1])
		if not api.test_connect(Code.decode(room.code)):
			push_error("Relay connection failed")
			quit(1)
			return
		room._attach()
	while game.mode!="playing":
		if game.mode=="password": room.submit_password("FAIR")
		if game.mode=="menu" or Time.get_ticks_msec()-since>65000:
			push_error("Failed to fill lobby "+game.ui.toast)
			quit(1)
			return
		if hosting and game.party.size()==4: game.launch_party()
		await process_frame
	game.test_flags = PackedStringArray(["--bot"])
