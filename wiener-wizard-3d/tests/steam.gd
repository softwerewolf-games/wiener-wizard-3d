extends SceneTree

const Code = preload("res://net/join_code.gd")
const Main = preload("res://main.tscn")
const HOST_ID := 90071992547409921
const CODE := "02G0-0000-00001"

# Only the Steamworks boundary is substituted. Each player has its own
# SceneMultiplayer, live RPC methods, game state and transport instance.
class Wire:
	var hub:Dictionary
	var id:int
	var published := ""
	var request := ""
	var invited := ""
	var closed := false

	func _init(bus, number):
		hub = bus
		id = number

	func initialize(_app): return true
	func pump(): return "Host closed" if closed else ""
	func server_id(): return HOST_ID
	func start_host():
		hub[id] = {}
		return true

	func join_host(address):
		if address!=HOST_ID: return false
		hub[id] = {1:[]}
		hub[1][id] = []
		return true

	func take_request():
		var text = request
		request = ""
		return text

	func publish(text): published = text
	func invite(text):
		invited = text
		return true

	func peers(): return PackedInt32Array(hub[id].keys())
	func receive(other):
		var contents = hub[id][other]
		hub[id][other] = []
		return contents

	func send_bytes(other, data, _reliable):
		if not hub.has(other) or not hub[other].has(id): return false
		hub[other][id].append(data)
		return true

	func kick(other):
		hub[id].erase(other)
		if hub.has(other): hub[other].erase(id)

	func stop_session():
		published = ""
		if hub.has(id):
			for other in hub[id].keys(): kick(other)
			hub.erase(id)

var errors := 0
var bus := {}

func _initialize():
	call_deferred("_run")

func check(success:bool,label:String):
	if not success:
		errors += 1
		push_error(label)
	else: print("PASS ",label)

func _player(i):
	var branch := Node.new()
	branch.name = "Branch%d"%i
	root.add_child(branch)
	set_multiplayer(SceneMultiplayer.new(),branch.get_path())
	var game = Main.instantiate()
	branch.add_child(game)
	game.steam.api = Wire.new(bus,i)
	return game

func _frames(count):
	for i in count: await process_frame

func _run():
	check(Code.encode(HOST_ID)==CODE and Code.decode("o2go oooo ooool")==HOST_ID,"Boxel join code")
	for id in [1,85568392920039424,HOST_ID,-1]:
		check(Code.decode(Code.encode(id))==id,"round trip "+str(id))
	for bad in ["","0000-0000-0000","G000-0000-00000","0000-0000-0000U","123451234512345"]:
		check(Code.decode(bad)==0,"reject invalid "+bad)
	check(Code.from_args(PackedStringArray(["+connect",CODE]))==CODE,"launch connect")
	if ClassDB.class_exists("WizardSteam"):
		var native = ClassDB.instantiate("WizardSteam")
		check(native.server_id()==0 and native.peers().is_empty(),"native Steam extension loaded")
		check(not native.has_method("test_login"),"anonymous relay test client absent")
		if "--native" in OS.get_cmdline_user_args():
			print("Steam signed in: ", native.initialize(480))
			native.stop_session()
	var host = _player(1)
	host.ui._activate("host_password")
	host.ui.address.text = "BUNS"
	host.ui._activate("connect")
	check(host.ui.host_password=="BUNS" and host.ui.address.text.is_empty(),"host password set and input cleared")
	host.ui._activate("steam")
	await _frames(4)
	check(host.mode=="lobby" and host.steam.code==CODE and host.steam.api.published==CODE,"host advertises code")
	host.ui._activate("invite")
	check(host.steam.api.invited==CODE,"overlay invite")
	var guest = _player(2)
	guest.ui.address.text = CODE.to_lower()
	guest.ui._activate("connect")
	var friend = _player(3)
	friend.steam._initialize()
	friend.steam.api.request = "+connect "+CODE
	await _frames(6)
	check(guest.mode=="password" and friend.mode=="password" and host.players.size()==1,"password precedes any game traffic")
	guest.ui.address.text = "WRONG"
	guest.ui._activate("connect")
	await _frames(5)
	check(guest.mode=="password" and guest.ui.address.text.is_empty() and host.players.size()==1,"wrong password denied")
	for player in [guest,friend]:
		player.ui.address.text = "BUNS"
		player.ui._activate("connect")
	await _frames(15)
	check(host.order.size()==3 and friend.lobby_count==3 and guest.mode=="lobby" and host.elapsed==0,"code and friend request join waiting room")
	host.ui._activate("launch")
	await _frames(18)
	check(guest.mode=="playing" and guest.players.size()==3 and guest.last_frame>0,"start and replicate")
	check(guest.map_seed==host.map_seed and guest.park.current_seed==host.map_seed,"procedural map seed synced to peers")
	var late = _player(4)
	late.steam.begin(false,CODE)
	await _frames(6)
	late.steam.submit_password("BUNS")
	await _frames(24)
	check(host.players.size()==4 and late.players.size()==4 and late.last_frame>0,"join mid-run")
	check(late.map_seed==host.map_seed,"late joiner syncs procedural map seed")
	check(host.steam.api.published=="" and host.last_input.has(4),"full room and ordered inputs")
	check(not late.choices,"no catch-up interruption")
	late.trade("aim",0)
	await _frames(12)
	check(host.players[4].build.aimed==[0,-1] and late.players[4].build.aimed==[0,-1] and guest.players[4].build.aimed==[0,-1],"aimed slot replicates mid-run")
	check(host.players[2].build.aimed==[-1,-1],"aimed slots are per player")
	host.combat.automatic.erase(4)
	await _frames(8)
	check(host.combat.automatic[4][0]<=0,"aimed slot waits for its owner")
	late.test_flags = PackedStringArray(["--bot"])
	await _frames(12)
	check(host.combat.automatic[4][0]>0,"guest input fires the aimed slot on the host")
	late.test_flags = PackedStringArray()
	# Team-wide pause + 3s unpause countdown replicated across peers.
	late.request_pause(true)
	await _frames(8)
	check(host.team_paused and guest.team_paused and late.team_paused,"any peer can team-pause")
	guest.resume()
	await _frames(8)
	check(not host.team_paused and host.resume_countdown > 2.0 and late.resume_countdown > 2.0,"unpause starts synchronized 3s countdown")
	for seat in [host, guest, friend, late]: seat.resume_countdown = 0.0
	# Synchronized co-op level-up pause (pick 1 of 3, disconnect releases wait).
	host.award(12)
	await _frames(8)
	check(host.level_pause and late.choices.size()==3 and guest.choices.size()==3,"shared XP triggers 1-of-3 co-op level-up pause")
	var tickets:int = host.squad_tickets
	late.trade("reroll")
	late.trade("reroll")
	await _frames(8)
	check(host.squad_tickets==tickets-5 and late.rerolls_left()==4 and late.reroll_price()==10,"a stale double reroll is charged once")
	check(guest.rerolls_left()==5 and guest.reroll_price()==5 and guest.players[2].build.tickets==tickets-5,"rerolls are limited per player and spend shared tickets")
	var taken:String = guest.choices[0].title
	for seat in [guest, host, late]: seat.choose(0)
	await _frames(8)
	check(host.level_pause and late.waiting_level,"waits for remaining peer to pick")
	check(late.level_picks[2]==taken and late.level_picks[3]=="","waiting players see who took what")
	friend.leave()
	await _frames(8)
	check(not host.level_pause and not late.waiting_level,"disconnect releases level-up pause")
	check(host.elapsed<host.invulnerable[4] and late.rerolls_used==1,"squad resumes unhurt")
	check(host.players.size()==3 and host.steam.api.published==CODE,"seat reopens")
	for seat in [host, guest, late]: seat.resume_countdown = 0.0
	# The whole squad changes stage together, and late joiners land in it.
	host.combat.spice = 1
	host.next_stage()
	await _frames(12)
	for seat in [host, guest, late]:
		check(seat.combat.stage==2 and seat.map_seed==host.map_seed and seat.park.current_seed==host.map_seed,"stage two reaches every peer")
		check(seat.prizes.nodes.size()==host.prizes.nodes.size() and seat.combat.stage_start==host.combat.stage_start,"stations and stage clock agree")
	check(late.resume_countdown>1.0 and late.players[4].position.distance_to(host.players[4].position)<1.0,"peers land on the plaza")
	host.resume_countdown = 0.0
	for seat in [guest, late]: seat.resume_countdown = 0.0
	await _frames(20)
	check(guest.elapsed>=host.combat.stage_start and guest.combat.spice==1 and guest.last_frame>0,"snapshots resume in the new stage")
	host.combat.summon_finals(Vector3(0,0,60),0)
	await _frames(8)
	check(guest.prizes.boss_here,"the boss fight replicates")
	for foe in host.combat.enemies.values().filter(func(e): return e.final): host.combat.enemies.erase(foe.id)
	host.prizes.open_gate()
	await _frames(8)
	check(guest.prizes.gate_open and guest.prizes.gate.visible and not guest.prizes.boss_here,"the open gate replicates")
	var latest = _player(5)
	latest.steam.begin(false,CODE)
	await _frames(6)
	latest.steam.submit_password("BUNS")
	await _frames(24)
	check(latest.combat.stage==2 and latest.last_frame>0 and latest.park.current_seed==host.map_seed,"late joiner lands in stage two")
	latest.leave()
	await _frames(6)
	guest.steam.api.closed = true
	await _frames(5)
	check(guest.mode=="menu" and guest.steam.code=="","connection loss reset")
	late.leave()
	await _frames(4)
	host.mode = "defeat"
	host.ui._activate("again")
	await _frames(4)
	check(host.mode=="lobby" and host.steam.peer.password=="BUNS" and host.lobby_count==1,"host again retains room password")
	host.leave()
	check(host.steam.api.published=="" and host.steam.code=="","presence cleared")
	for child in root.get_children(): child.queue_free()
	await _frames(4)
	print("STEAM_TEST ", "PASS" if errors==0 else "FAILED")
	quit(1 if errors else 0)
