extends RefCounted

const Code = preload("res://net/join_code.gd")
const Peer = preload("res://net/steam_peer.gd")

var api
var peer
var active := false
var code := ""
var published := ""
var game
var initialized := false
var password := ""

func setup(owner_game):
	game = owner_game
	if DisplayServer.get_name()=="headless": return
	var invite := Code.from_args(OS.get_cmdline_args()+OS.get_cmdline_user_args())
	if invite:
		begin(false,invite)
	elif OS.has_environment("SteamAppId"):
		_initialize()

func _initialize() -> bool:
	if not api and ClassDB.class_exists("WizardSteam"):
		api = ClassDB.instantiate("WizardSteam")
	if not api: return false
	if not initialized:
		var app_id := int(ProjectSettings.get_setting("steam/app_id",480))
		initialized = api.initialize(app_id)
	return initialized

func begin(hosting:bool, text:String="", secret:String=""):
	if game.mode!="menu": return
	var id := Code.decode(text)
	if not hosting and (id<=0 or (id>>56)!=1 or ((id>>52)&15)!=4):
		game.toast("Enter the 13-character Steam code from the host.")
		return
	if not _initialize():
		game.toast("Sign in to Steam and retry." if api else "This build has no Steam extension. Use LAN.")
		return
	if not (api.start_host() if hosting else api.join_host(id)):
		game.toast("Could not start Steam co-op. Try again.")
		return
	active = true
	password = secret if hosting else ""
	game.host = hosting
	game.kind = "host" if hosting else "join"
	game.mode = "connecting"
	game.connection_time = 0.0
	if not hosting:
		code = Code.encode(id)
		_attach()

func _attach():
	peer = Peer.new()
	peer.setup(api,game.host)
	peer.password = password
	peer.password_requested.connect(_request_password)
	peer.failed.connect(_failed.bind(peer),CONNECT_DEFERRED)
	game.multiplayer.multiplayer_peer = peer
	if game.host:
		game._begin()
		game._spawn(1,0)
		game.mode = "lobby"
		game._refresh_mouse()

func _request_password(retry:bool):
	game.mode = "password"
	if retry: game.toast("Wrong password. Try again.")

func submit_password(value:String):
	if not peer or game.mode!="password": return
	game.mode = "connecting"
	if not peer.answer(value): _failed("Could not send the password.",peer)

func _failed(message:String, source):
	if not active or source!=peer: return
	game.leave()
	game.toast(message)

func update():
	if not initialized: return
	if not peer:
		var error:String = api.pump()
		if error:
			initialized = false
			if active: _failed(error,null)
			return
		if active and game.host and api.server_id()!=0:
			code = Code.encode(api.server_id())
			_attach()
	var request := Code.from_args(api.take_request().split(" ",false))
	if request and request!=code:
		if game.mode=="menu": begin(false,request)
		else: game.toast("Leave the current run to join another host.")
	var seats:int = game.lobby_count if game.mode=="lobby" else game.players.size()
	var presence := code if active and game.mode in ["playing","lobby"] and seats<4 else ""
	if presence!=published:
		api.publish(presence)
		published = presence

func invite():
	if active and code and not api.invite(code):
		game.toast("Steam overlay unavailable. Copy the join code instead.")

func stop():
	if active and not peer: api.stop_session()
	active = false
	code = ""
	published = ""
	password = ""
	peer = null
