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
	func user_name(): return "" if id==3 else "Wiener%d\n"%id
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
	for i in count:
		await physics_frame # Snapshots leave on physics ticks.
		await process_frame

func _resume_party(host, guests:Array, reason:String):
	var step:int = host.combat.step
	var left := roundi(host.resume_countdown*60)
	check(left>1 and guests.all(func(peer): return peer._wants_capture() and not peer.controls_enabled()),reason+" prepares guest input during the countdown")
	await _frames(left-1)
	check(host.combat.step==step and host.is_frozen(),reason+" holds the squad until the last tick")
	await _frames(1)
	check(host.combat.step==step+1 and host.controls_enabled(),reason+" restarts host combat as the timer clears")
	await _frames(4) # Allow the reliable resume to traverse the test transport.
	check(guests.all(func(peer): return peer.controls_enabled()),reason+" returns control to every guest")

# One party, several runs: same room, nobody rejoins.
func _rounds(host):
	var guest = _player(6)
	guest.steam.begin(false,CODE)
	await _frames(6)
	guest.steam.submit_password("BUNS")
	await _frames(12)
	check(guest.mode=="lobby" and host.party.size()==2,"join between runs")
	# Neither player needs the other player's badge to see their wizard.
	host.profile.apply({"fire":500})
	guest.profile.apply({"snowball":150})
	for peer in [host,guest]:
		peer.ui._activate("wizard")
		peer.ui._activate("entry2" if peer==host else "entry3")
		peer.ui._activate("back")
	await _frames(8)
	for peer in [host,guest]:
		check(peer.party[1].hero==2 and peer.party[6].hero==3,"personal wizard choices reach both lobbies")
		peer.ui._activate("wizard")
		peer.ui._activate("entry3" if peer==host else "entry2")
		check(peer.profile.hero==(2 if peer==host else 3),"a teammate's unlock stays locked locally")
		peer.ui._activate("back")
	var ticks := 0
	for ending in ["defeat","victory","quit"]:
		guest.ui._activate("ready")
		await _frames(4)
		check(host.party[6].ready if host.party.has(6) else false,"ready before "+ending)
		host.ui._activate("launch")
		await _frames(30)
		check(guest.mode=="playing" and guest.players.size()==2 and guest.last_frame>ticks and guest.elapsed>0 and guest.elapsed<5,"fresh run before "+ending)
		check(host.last_input.has(6) and host.tickets_of(1)==0 and host.combat.stage==1,"inputs flow and nothing carries over before "+ending)
		for peer in [host,guest]:
			check(peer.players[1].hero==2 and peer.players[6].hero==3,"both personal wizards spawn before "+ending)
		ticks = guest.last_frame
		if ending!="quit":
			host.players[1].build.tickets = 50
			host._finish(ending)
			host._broadcast()
			await _frames(6)
			check(guest.mode==ending and guest.ui.board.actions.size()==2,"guest sees "+ending+" and waits")
		if ending=="victory":
			var other = _player(7)
			other.steam.begin(false,CODE)
			await _frames(6)
			other.steam.submit_password("BUNS")
			await _frames(12)
			check(other.mode=="lobby" and guest.mode=="victory","join during the results")
			host.ui._activate("endless")
			await _frames(20)
			check(other.mode=="playing" and other.players.size()==3 and guest.mode=="playing" and guest.endless,"overtime takes everyone along")
			other.leave()
			await _frames(6)
			check(host.party.size()==2 and guest.party.size()==2,"leaving frees the seat for everyone")
		host.ui._activate("party")
		await _frames(8)
		guest._receive(ticks+1,0,1,PackedByteArray([1])) # Late packets from the old run change nothing.
		check(host.mode=="lobby" and guest.mode=="lobby" and guest.combat==null and guest.players.is_empty() and not host.party[6].ready,"back together after "+ending)
	check(host.steam.code==CODE and host.steam.api.published==CODE,"the code stays the same")
	guest.leave()
	await _frames(6)
	check(host.party.size()==1,"empty seat")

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
	host.fixed_seed = 4711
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
	friend.profile.hero = 1 # The bot below expects every guest to bring this one.
	friend.steam._initialize()
	friend.steam.api.request = "+connect "+CODE
	await _frames(6)
	check(guest.mode=="password" and friend.mode=="password" and host.party.size()==1,"password precedes any game traffic")
	guest.ui.address.text = "WRONG"
	guest.ui._activate("connect")
	await _frames(5)
	check(guest.mode=="password" and guest.ui.address.text.is_empty() and host.party.size()==1,"wrong password denied")
	for player in [guest,friend]:
		player.ui.address.text = "BUNS"
		player.ui._activate("connect")
	await _frames(15)
	check(host.party.size()==3 and friend.party.size()==3 and guest.mode=="lobby" and host.players.is_empty(),"code and friend request join the party")
	check(friend.party.values().map(func(m): return m.name)==["Wiener1","Wiener2","Player 3"],"party names replicate, clean and never blank")
	guest.ui._activate("ready")
	guest.ui._activate("wizard")
	check(guest.ui.page=="roster","wizards can be changed in the lobby")
	guest.ui._activate("entry1")
	guest.ui._activate("back")
	await _frames(8)
	check(guest.ui.page=="lobby" and friend.party[2].ready and not friend.party[3].ready and friend.party[2].hero==1,"readiness and wizard replicate")
	check(host.preview.seats.map(func(seat): return seat.hero)==[0,1,1,-1] and guest.preview.seats[2].actor.visible and not host.preview.seats[3].actor,"each wizard stands on their circle and open seats stay empty")
	host.ui._activate("launch")
	await _frames(18)
	check(guest.mode=="playing" and guest.players.size()==3 and guest.last_frame>0,"host starts without waiting for everyone")
	check(host.players[2].hero==1 and friend.players[2].hero==1 and host.map_seed==4711,"chosen wizard and layout reach the run")
	check(guest.map_seed==host.map_seed and guest.park.current_seed==host.map_seed,"procedural map seed synced to peers")
	var late = _player(4)
	late.profile.hero = 1
	late.profile.totals.merge({"Coupon Book":5,"Good Scraps":5,"Regulars":2})
	late.steam.begin(false,CODE)
	await _frames(6)
	late.steam.submit_password("BUNS")
	await _frames(24)
	check(host.players.size()==4 and late.players.size()==4 and late.last_frame>0,"join mid-run")
	check(late.map_seed==host.map_seed,"late joiner syncs procedural map seed")
	check(host.steam.api.published=="" and host.last_input.has(4),"full room and ordered inputs")
	check(not late.choices,"no catch-up interruption")
	check(host.prizes.chest_cost(4)==9 and late.prizes.chest_cost(4)==9 and guest.prizes.chest_cost(2)==12,"a late joiner sees the host's personal chest price")
	var chest:int = host.park.grounds.stations.find_custom(func(st): return st.kind==host.park.Grounds.STATION_CHEST)
	host.add_tickets(4,9)
	host.players[4].build.rng.seed = 6
	check(host.prizes.interact_station(4,chest),"guest buys a discounted chest")
	await _frames(10)
	check(late.chest_reveal.has("bonus") and not guest.chest_reveal and not host.chest_reveal,"only the opener sees both cards")
	check(late.players[4].build.loot.size()==2 and late.players[4].build.tickets==0 and late.prizes.chest_cost(4)==13,"both items and next price reach the guest")
	late.dismiss_chest()
	await _frames(8)
	check(not host.is_busy(4) and host.players[4].build.loot.size()==2,"one dismissal clears both rewards")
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
	await _resume_party(host,[guest,friend,late],"team pause")
	# Synchronized co-op level-up pause (pick 1 of 3, disconnect releases wait).
	host.award(12)
	await _frames(8)
	check(host.level_pause and late.choices.size()==3 and guest.choices.size()==3,"shared XP triggers 1-of-3 co-op level-up pause")
	var level:int = host.squad_level
	check(level>0 and is_equal_approx(guest.players[1].power,host.players[1].power) and guest.players[1].build.stats.Damage==1.5*level,"host damage growth replicates")
	check(late.players[2].build.stats.AcidPotency==2*level and guest.players[2].build.stats.FluidDepth==level,"guest growth matches on both peers")
	var tickets:int = host.tickets_of(4)
	check(late.reroll_price()==3,"the guest sees their discounted reroll price")
	late.trade("reroll")
	late.trade("reroll")
	await _frames(8)
	check(host.tickets_of(4)==tickets-3 and late.rerolls_left()==4 and late.reroll_price()==8,"a stale double reroll is charged once")
	check(guest.rerolls_left()==5 and guest.reroll_price()==5 and guest.players[2].build.tickets==tickets,"rerolls are limited per player and spend personal tickets")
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
	await _resume_party(host,[guest,late],"level-up")
	# The whole squad changes stage together, and late joiners land in it.
	host.combat.spice = 1
	for seat in [host, guest, late]: seat.combat.parade.spell_fx.gore.spill(Vector3.ZERO,1.0,seat.combat._height,seat.combat.ground.standing)
	host.next_stage()
	await _frames(12)
	for seat in [host, guest, late]:
		check(seat.combat.stage==2 and seat.map_seed==host.map_seed and seat.park.current_seed==host.map_seed,"stage two reaches every peer")
		check(seat.combat.parade.spell_fx.gore.spots.all(func(s): return not seat.combat.parade.spell_fx.gore.wet(s)),"old blood is gone for every peer")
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
	host.prizes.drop_chest(Vector3(0,0,60),"boss")
	await _frames(8)
	check(guest.prizes.drops.size()==1 and guest.prizes.drop_nodes.size()==1,"a dropped chest reaches the guest")
	host.prizes.open_drop(2,host.prizes.drops[0])
	await _frames(8)
	check(guest.chest_reveal.get("rarity",0)>=2 and guest.prizes.drop_nodes.is_empty() and late.prizes.drop_nodes.size()==1,"opening it leaves the chest for the others")
	guest.dismiss_chest()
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
	host.ui._activate("party")
	await _frames(4)
	check(host.mode=="lobby" and host.steam.peer.password=="BUNS" and host.party.size()==1 and host.combat==null,"host returns to the same room")
	await _rounds(host)
	host.leave()
	check(host.steam.api.published=="" and host.steam.code=="","presence cleared")
	for child in root.get_children(): child.queue_free()
	await _frames(4)
	print("STEAM_TEST ", "PASS" if errors==0 else "FAILED")
	quit(1 if errors else 0)
