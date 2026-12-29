extends "res://ui/midway.gd"

const Build = preload("res://combat/build.gd")
const Tomes = Build.Tomes
const Book = preload("res://combat/spellbook.gd")
const ChestShow = preload("res://ui/chest_show.gd")
var ui
var game
var actions := []
var t := 0.0
var c: Vector2
var last_hp := 0.0
var hurt := 0.0
var hover_point := Vector2.INF
var hover_name := ""
var show_chest := ChestShow.new()

const TICKET = preload("res://ui/mobile/characters/ticket.png")
const COLORS := {
	"kinetic": Color("99702c"),
	"flame": Color("c8443d"),
	"tide": Color("317e89"),
	"storm": Color("b08f00"),
	"sticky": Color("a06c36"),
	"frost": Color("3780a5"),
	"rot": Color("628433"),
	"gristle": Color("a34660"),
}
const SYMBOLS := {
	"kinetic": preload("res://ui/mobile/art/ui/school_symbols/kinetic.svg"),
	"flame": preload("res://ui/mobile/art/ui/school_symbols/flame.svg"),
	"tide": preload("res://ui/mobile/art/ui/school_symbols/tide.svg"),
	"storm": preload("res://ui/mobile/art/ui/school_symbols/storm.svg"),
	"sticky": preload("res://ui/mobile/art/ui/school_symbols/sticky.svg"),
	"frost": preload("res://ui/mobile/art/ui/school_symbols/frost.svg"),
	"rot": preload("res://ui/mobile/art/ui/school_symbols/rot.svg"),
	"gristle": preload("res://ui/mobile/art/ui/school_symbols/gristle.svg"),
}

func school_badge(school:String,x:float,y:float):
	var slug = school.to_lower()
	box(Rect2(x-14,y-14,28,28),COLORS[slug],6)
	picture(SYMBOLS[slug],x,y,20)

const ITEM_ART = ["kindling","ember_residue","deep_reservoir","conductor","solvent","coolant","swift_boots","vitality","focus","blasting","scavenger","reclaimer","whetstone","keen_eye","iron_skin","lucky_charm","troll_salve","leech_fang","grounding_rod","overload","permafrost","shatterpoint","virulence","oil_sense","storm_sense","volley","overtime"]

static func prize_icon(prize_name: String) -> String:
	return "prizes/" + prize_name.to_lower().replace(" ", "_")

func spell(id:int) -> Texture2D:
	return art("spells/"+Book.SPELLS[id].id)

const PAUSE_LOADOUT := Vector2(-184,-245)
const PAUSE_HERO := Vector2(-556,-275)

const PRESS_COLUMNS := 7

func _press_slot(i:int,count:int) -> Rect2:
	var cols := mini(count,PRESS_COLUMNS)
	var rows := ceili(float(count)/cols)
	var pitch := minf(112,384.0/rows)
	var grid := Vector2(cols,rows)*pitch
	var cell := Vector2(i%cols,floorf(float(i)/cols))*pitch
	return Rect2(c-grid/2+cell-Vector2(0,24),Vector2.ONE*pitch).grow(-5)

func layout_overlay():
	actions.clear()
	c = size/2
	if ui.page=="chest":
		actions.append({"rect":Rect2(c.x-150,c.y+210,300,58),"action":"take_chest"})
	elif ui.page=="upgrade" and game.choices and game.get("waiting_level") != true:
		var count:int = game.choices.size()
		if game.get("offer_kind")=="press":
			for i in count:
				actions.append({"rect":_press_slot(i,count),"action":"pick"+str(i)})
			var bottom:float = actions.back().rect.end.y
			actions.append({"rect":Rect2(c.x-120,bottom+96,240,54),"action":"cancel_press"})
			return
		var width:float = minf(300.0, 920.0 / maxi(1, count))
		var total_w:float = count * width
		var start_x:float = c.x - 138.0 - total_w * 0.5
		for i in count:
			actions.append({"rect":Rect2(start_x + i * width, c.y - 280, width - 20, 536),"action":"pick"+str(i)})
		if game.rerolls_left()>0:
			actions.append({"rect":Rect2(c.x-120,c.y+290,412,56),"action":"reroll"})
	elif ui.page=="pause":
		var x := c.x+PAUSE_HERO.x
		var buttons := [["resume","Resume"],["guide","How to play"],["leave",_leave_label("Exit to menu")]]
		if game.can_debug_loadout():
			buttons.insert(2,["debug","Debug loadout"])
		var team_host:bool = game.host and game.kind=="host"
		if team_host: buttons.insert(2,["party","Back to party"])
		for pair in buttons:
			actions.append({"rect":Rect2(x,c.y+98+actions.size()*(58 if team_host else 65),300,48 if team_host else 53),"action":pair[0],"label":pair[1]})
		if game.steam.active:
			for id in ["copy","invite"]:
				actions.append({"rect":Rect2(x,c.y+(332 if team_host else 294),144,48),"action":id,"label":"Copy code" if id=="copy" else "Invite"})
				x += 156
		var held = game.players[game.me].build.held
		var first:int = ui.hand_page*6
		if held.size()>6:
			actions.append({"rect":Rect2(c+PAUSE_LOADOUT+Vector2(143,-19),Vector2(109,39)),"action":"hand_page",
				"label":"%d/%d >"%[ui.hand_page+1,ceili(held.size()/6.0)]})
		for i in range(first,mini(first+6,held.size())):
			if Build.aimable(held[i]):
				actions.append({"rect":_aim_rect(c+PAUSE_LOADOUT,i-first,122),"action":"aim_"+str(i)})

func _aim_rect(o:Vector2,i:int,pitch:int) -> Rect2:
	return Rect2(o.x-1+81*(i%3),o.y+132+pitch*floori(i/3.0),76,32)

func action_at(point:Vector2) -> int:
	for i in actions.size():
		if actions[i].rect.has_point(point): return i
	return -1

func _draw():
	c = size/2
	hover_name = ""
	if ui.page not in ["upgrade","pause","chest"]: actions.clear()
	var choosing:bool = ui.page=="upgrade" and game.get("waiting_level") != true
	if ui.page in ["grimoire","records","counter"]:
		draw_rect(Rect2(Vector2.ZERO,size),Color("210f2699"))
	elif not choosing and ui.page not in ["playing","menu","roster","lobby","pause","chest","defeat","victory"]:
		var dialog:bool = ui.page in ["coop","host","join","host_password","quit","settings","guide","debug_menu","reset_unlocks"]
		draw_rect(Rect2(Vector2.ZERO,size),Color("210f26ce") if dialog else background)
	match ui.page:
		"menu": _title()
		"roster": _roster()
		"lobby": _lobby()
		"grimoire","records","counter": _collection()
		"settings": _settings()
		"playing": _hud()
		"chest": _chest_reveal()
		"upgrade": _counter()
		"pause": _pause()
		"debug": ui.loadout.draw(self,game.players[game.me].build)
		"defeat","victory": _result()
		"guide": _guide()
		_: _dialog()
	if ui.lifetime>0:
		var y := 40.0 if ui.page=="lobby" else size.y-26
		var width := minf(740,44+BODY.get_string_size(ui.toast,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x)
		plate(Rect2(c.x-width/2,y-22,width,44),MUSTARD)
		centered(ui.toast,c.x,y,20,CREAM,width-25)

func _button(id:String,label:String,r:Rect2,_symbol:="",mini:=false,primary:=false):
	actions.append({"rect":r,"action":id})
	_paint(actions.size()-1,label,primary,mini)

func _paint(i:int,label:String,primary:=false,mini:=false):
	var r:Rect2 = actions[i].rect
	action_button(r,label,ui.focus==i,ui.pressed==i,primary,actions[i].action=="locked",21 if mini else 26)

const HOME := [
	["roster","Start Run","Choose your wizard"],
	["solo","Quick Play","Play as %s"],
	["coop","Co-op","Host or join a co-op run"],
	["grimoire","Grimoire","Browse spells and badges"],
	["counter","Power Ups","Unlock permanent upgrades"],
	["settings","Settings","Display, music and controls"],
	["quit","Exit Game","Return to desktop"],
]
var shade := GradientTexture1D.new()

func _ready():
	super()
	show_chest.colors = PRIZE_COLORS
	add_child(show_chest)
	shade.gradient = Gradient.new()
	shade.gradient.colors = PackedColorArray([Color("251332c9"),Color("25133200")])

func _menu_shade(origin:Vector2,zoom:float):
	draw_rect(Rect2(0,0,origin.x,size.y),Color("251332c9"))
	draw_texture_rect(shade,Rect2(origin.x,0,590*zoom,size.y),false)

func _menu_sign(pos:Vector2,origin:Vector2,zoom:float,active:bool,w:float,h:float):
	if active: pos.x += 14
	var transform := Transform2D(Vector2.RIGHT,Vector2(-0.105,1),origin/zoom+pos)
	draw_set_transform_matrix(transform.scaled(Vector2.ONE*zoom))
	if active:
		draw_rect(Rect2(5,5,w,h),PLUM)
		draw_colored_polygon([Vector2(-31,h/2-14),Vector2(-31,h/2+14),Vector2(-7,h/2)],MUSTARD)

func _title():
	var zoom := minf(size.x/1280,size.y/720)
	var origin := c-Vector2(640,360)*zoom
	_menu_shade(origin,zoom)
	draw_set_transform(origin+Vector2(250,128)*zoom,deg_to_rad(-6),Vector2.ONE*zoom)
	for i in 2:
		var label := "WIENER" if i==0 else "WIZARD"
		var y := -45+i*90
		words(label,0,y+11,103,RED,1,332,true,22,sign_font)
		words(label,0,y,103,CREAM if i==0 else MUSTARD,1,332,true,20,sign_font)
	for i in HOME.size():
		var active:bool = ui.focus==i
		var pos := Vector2(98-6*i,259+57*i)
		# Keep the hit target stable as the highlighted sign slides forward.
		actions.append({"rect":Rect2(origin+pos*zoom,Vector2(340,50)*zoom),"action":HOME[i][0]})
		_menu_sign(pos,origin,zoom,active,326,50)
		action_button(Rect2(0,0,326,50),HOME[i][1],active,ui.pressed==i,false,false,30,true)
	var hero = game.profile.HEROES[game.profile.hero]
	draw_set_transform(origin+Vector2(976,623)*zoom,deg_to_rad(-3),Vector2.ONE*zoom)
	draw_rect(Rect2(-235,-21,480,52),PLUM)
	draw_rect(Rect2(-240,-26,480,52),PLUM)
	draw_rect(Rect2(-236,-22,472,44),RED)
	words(hero[0].to_upper(),-216,0,24,CREAM,0,205)
	var star := PackedVector2Array()
	for i in 10: star.append(Vector2.UP.rotated(i*PI/5)*(10 if i%2==0 else 4.5))
	draw_colored_polygon(star,MUSTARD)
	words(Book.SPELLS[hero[1]].title,216,0,24,CREAM,2,195)
	var hint:String = HOME[ui.focus][2]
	if HOME[ui.focus][0]=="solo": hint = hint % hero[0]
	_hint_bar(hint,zoom)

func _panel(width:float,height:float,title:String) -> Vector2:
	var r := Rect2(c-Vector2(width,height)/2,Vector2(width,height))
	plate(r,ink,paper,6)
	heading(title,c.x,r.position.y+61,43,width-120)
	return r.position

func _note(s:String,y:float,width:=510.0,col:=ink):
	words(s,c.x,y,21,col,1,width,false)

func _settings():
	var o := _panel(920,700,"Settings")
	var display = ui.display
	var pixels:Vector2i = display.render_size()
	heading("Display and music",o.x+44,o.y+122,26,360,ink,0)
	for row in [
		["dark","Dark mode","","On" if ui.dark else "Off",ui.dark],
		["fullscreen","Fullscreen","","On" if display.fullscreen() else "Off",display.fullscreen()],
		["window","Window size","","Fullscreen" if display.fullscreen() else display.window_label(),false],
		["render","3D resolution","Drawing %d x %d"%[pixels.x,pixels.y],display.render_label(),false],
		["vsync","VSync","","On" if display.vsync() else "Off",display.vsync()],
		["music","Music","",ui.audio.label(ui.audio.music),false]]:
		var y = o.y+146+actions.size()*60
		words(row[1],o.x+44,y+26,23)
		if row[2]: words(row[2],o.x+270,y+26,18,muted,0,340,false)
		_button(row[0],row[3],Rect2(o.x+646,y,226,50),"",true,row[4])
	_button("guide","Controls and how to play",Rect2(c.x-300,o.y+522,600,56))
	_button("debug_menu","Debug",Rect2(c.x-300,o.y+602,288,54))
	_button("back","< Back",Rect2(c.x+12,o.y+602,288,54))

func _dialog():
	var x := c.x-205
	match ui.page:
		"coop":
			var p := _panel(560,370,"Co-op")
			_button("host","Host co-op",Rect2(x,p.y+120,410,54))
			_button("join","Join co-op",Rect2(x,p.y+192,410,54))
			_button("back","Back",Rect2(x,p.y+264,410,54))
		"host":
			var p := _panel(640,564,"Host co-op")
			_note("Up to four wizards. Stay together between runs.",p.y+124)
			_button("steam","Create Steam party",Rect2(x,p.y+163,410,58),"host")
			_button("host_password","Edit Steam password" if ui.host_password else "Set password (optional)",Rect2(x,p.y+240,410,52))
			_note("LAN   •   "+ui.lan if ui.lan else "Local network   •   UDP 28462",p.y+340,510,teal)
			_button("start","Host on LAN",Rect2(x,p.y+372,410,56),"host")
			_button("back","Back",Rect2(x,p.y+448,410,56),"back")
		"join","password","host_password":
			var editing:bool = ui.page=="host_password"
			var p := _panel(680,690 if ui.keypad else 410,"Steam password" if ui.address.secret else "Join co-op")
			var hint := "Leave blank to allow anyone with the code." if editing else "Enter the password from your host."
			_note(hint if ui.address.secret else "Steam join code or LAN address",p.y+120)
			var r := Rect2(x-56,p.y+153,522 if ui.keypad else 418,54)
			box(r,background,10,2,accent if ui.address.has_focus() else edge)
			ui.address.position = r.position+Vector2(15,5)
			ui.address.size = r.size-Vector2(30,10)
			_button("connect","Save" if editing else "Connect",Rect2(x,p.y+237,410,53),"join")
			_button("back","Back",Rect2(x,p.y+306,410,53),"back")
			if ui.keypad:
				for i in 35:
					var ch: String = ui.KEYS[i] if i<33 else ("DEL" if i==33 else "Paste")
					_button(("key"+ch) if i<33 else ("delete" if i==33 else "paste"),ch,Rect2(c.x-286+(i%7)*83,p.y+375+floori(i/7.0)*54,74,43),"",true)
			else:
				_button("paste","Paste",Rect2(r.end.x+14,r.position.y,90,r.size.y),"",true)
		"connecting":
			_panel(560,290,"Connecting"+".".repeat(int(t*3)%4))
			_note("Starting the Steam host" if game.host else "Waiting for the host",c.y-7)
			_button("leave","Cancel",Rect2(x,c.y+44,410,55),"back")
		"debug_menu":
			var p := _panel(620,334,"Debug")
			_note("Changes apply only to your local profile.",p.y+120)
			_button("reset_unlocks","Reset unlock progress",Rect2(x,p.y+155,410,54))
			_button("back","Back",Rect2(x,p.y+227,410,54))
		"reset_unlocks":
			var p := _panel(790,464,"Reset unlock progress?")
			_note("This clears all badges and Heat unlocks.",p.y+125,700)
			_note("You’ll start with Frank, The Brat and 12 spells.",p.y+161,700)
			_note("You keep tokens, power-ups and wizard records.",p.y+197,700)
			_note("This cannot be undone.",p.y+251,700)
			_button("back","Cancel",Rect2(x,p.y+292,410,54))
			_button("confirm_reset","Reset unlock progress",Rect2(x,p.y+364,410,54))
		"quit":
			_panel(560,296,"Leave the run?")
			_button("back","Stay",Rect2(x,c.y-30,410,54),"back")
			_button("exit","Quit game",Rect2(x,c.y+43,410,54),"quit")

# The party lives on the host's computer.
func _leave_label(label:String) -> String:
	return "End party" if game.host and game.kind=="host" and game.party.size()>1 else label

func _lobby():
	var zoom := minf(size.x/1280,size.y/720)
	var origin := c-Vector2(640,360)*zoom
	var steam_room:bool = game.steam.active
	var guests:Array = game.party.values().filter(func(m): return m.slot>0)
	var ready:int = guests.filter(func(m): return m.ready).size()
	var all:bool = ready==guests.size()
	_menu_shade(origin,zoom)
	draw_set_transform(origin+Vector2(232,112)*zoom,deg_to_rad(-6),Vector2.ONE*zoom)
	words("PARTY",0,11,103,RED,1,332,true,22,sign_font)
	words("PARTY",0,0,103,MUSTARD,1,332,true,20,sign_font)
	draw_set_transform(origin,0,Vector2.ONE*zoom)
	var room:String = game.steam.code if steam_room else ("LAN  "+(ui.lan if ui.lan else "UDP 28462") if game.host else "Local network")
	plate(Rect2(84,204,310,46),MUSTARD)
	words(room,239,227,24,CREAM,1,290)
	var signs := []
	if game.host: signs.append(["launch","Start run" if all else "Start anyway"])
	else: signs.append(["ready","Not ready" if game.party.has(game.me) and game.party[game.me].ready else "Ready"])
	signs.append(["wizard","Change wizard"])
	if steam_room: signs += [["copy","Copy code"],["invite","Invite friends"]]
	signs.append(["leave",_leave_label("Leave party")])
	for i in signs.size():
		var active:bool = ui.focus==i
		var pos := Vector2(92-6*i,290+61*i)
		actions.append({"rect":Rect2(origin+pos*zoom,Vector2(340,52)*zoom),"action":signs[i][0]})
		_menu_sign(pos,origin,zoom,active,326,52)
		action_button(Rect2(0,0,326,52),signs[i][1],active,ui.pressed==i,i==0,false,30,true)
	for i in 4: _seat_plate(i,origin,zoom)
	var hint := "Friends can also join after you start"
	if guests:
		hint = "Everyone is ready" if all else "%d of %d ready"%[ready,guests.size()]
		if not game.host: hint += "   •   The host starts the run"
	_hint_bar(hint,zoom)

# A name under each circle in the scene, see preview.gd.
func _seat_plate(i:int,origin:Vector2,zoom:float):
	var at := origin+Vector2(530+i*210,570)*zoom
	var stage = game.get("preview")
	if stage and stage.party!=null: at = stage.seat_label(i)/scale
	draw_set_transform(at,0,Vector2.ONE*zoom)
	var ids:Array = game.party.keys().filter(func(id): return game.party[id].slot==i)
	if ids.is_empty():
		plate(Rect2(-66,8,132,34),TRACK)
		words("Open seat",0,25,17,CREAM,1,120)
	else:
		var m:Dictionary = game.party[ids[0]]
		plate(Rect2(-92,8,184,84),game.colors[i])
		words(m.name,0,27,19,CREAM,1,170)
		words(("You  •  " if ids[0]==game.me else "")+game.profile.HEROES[m.hero][0],0,49,15,MUSTARD,1,170)
		sign_text("Host" if i==0 else ("Ready" if m.ready else "Not ready"),Vector2(0,74),20,170,MINT if i==0 or m.ready else CREAM)
	draw_set_transform(Vector2.ZERO,0)

func _hint_bar(hint:String,zoom:float):
	draw_set_transform(Vector2(0,size.y-47*zoom),0,Vector2.ONE*zoom)
	draw_rect(Rect2(0,0,size.x/zoom,47),PLUM)
	words(hint,40,23,21,CREAM,0,750)
	words("D-PAD  MOVE      A  SELECT" if ui.pad else "↑ ↓  MOVE      ENTER  SELECT",size.x/zoom-40,23,21,MUSTARD,2,420)
	draw_set_transform(Vector2.ZERO,0)

func _guide():
	var p := _panel(1110,682,"How to play")
	_note("Zoom the fairground for chests, High-Strikers and Rush Bells. Ring the Last Call Bell, beat The Cook and take the gate. Clear 3 stages!",p.y+115,1010)
	var x := p.x+54
	var y := p.y+179
	words("CONTROLS",x,y,21,teal)
	words("KEYBOARD",x+200,y,16,accent)
	words("PAD",x+388,y,16,accent)
	var binds := [
		["Move","WASD","Left stick"],["Look","Mouse","Right stick"],["Jump twice","Space","A"],
		["Dash","Shift","B"],["Slide","Ctrl / C","LT"],["Interact","E / F","X"],
		["Aimed spells","Hold L / R mouse","RT / RB"],["Level up","Click / 1 – 3","D-pad + A"],
		["Select","Enter","A"],["Pause (Team)","Esc","Start"]]
	for bind in binds:
		y += 35
		words(bind[0],x,y,19,ink)
		words(bind[1],x+200,y,19,ink,0,170,false)
		words(bind[2],x+388,y,19,ink,0,120,false)
	draw_line(p+Vector2(569,163),p+Vector2(569,547),edge,2)
	x = p.x+609
	y = p.y+179
	words("SPELL COMBOS",x,y,21,teal)
	var recipes := [
		[1,0,"Fryer Grease  +  Chili Blast","Ignite grease for a fiery explosion."],
		[2,3,"Hotdog Water  +  Shock Mustard","Each soaked target takes 3× lightning damage."],
		[4,12,"Snow Cone  +  Pretzel Bite","Freeze enemies solid, then shatter for 3×."],
		[5,-1,"Expired Kraut","Leave a cloud of poisonous gas."]]
	for recipe in recipes:
		y += 84
		for i in 2:
			var index: int = recipe[i]
			if index<0: continue
			var pos := Vector2(x+i*42+17,y-10)
			picture(spell(index),pos.x,pos.y,38)
		words(recipe[2],x+89,y-24,19,accent,0,360)
		words(recipe[3],x+89,y+4,18,ink,0,360,false)
	_note("Equip 6 spells and 4 tomes. Aim two spells from Pause. Try Snow Cone with Pretzel Bite!",p.y+574,990,teal)
	_button("back","Back",Rect2(c.x-134,p.y+606,268,47),"back")

func _clock() -> String:
	return "%02d:%02d" % [floori(game.elapsed/60),int(game.elapsed)%60]

# Keep projected labels below the map and co-op health bars.
func _marker_position(at:Vector2) -> Vector2:
	if at.x > size.x-260: at.y = maxf(at.y,350)
	if at.x < 252 and game.order.size()>1: at.y = maxf(at.y,246)
	return at

func _marker(cam:Camera3D,point:Vector3,label:String,col:Color):
	var local := cam.to_local(point)
	var dest := cam.unproject_position(point)/scale
	var edge := Vector2(c.x-56,c.y-184)
	if local.z>=0 or not Rect2(c-edge,edge*2).has_point(dest):
		var dir := Vector2(local.x,-local.y) if local.z<0 else Vector2(local.x,local.z+1)
		dir = dir.normalized()
		dest = c+dir/maxf(0.001,maxf(absf(dir.x)/edge.x,absf(dir.y)/edge.y))
		dest = _marker_position(dest)
		var tip := dest+dir*44
		line([tip-dir*10+dir.orthogonal()*7,tip,tip-dir*10-dir.orthogonal()*7],NIGHT,8)
		line([tip-dir*10+dir.orthogonal()*7,tip,tip-dir*10-dir.orthogonal()*7],col,4)
	else:
		dest = _marker_position(dest)
	plate(Rect2(dest-Vector2(24,14),Vector2(48,28)),col,PLUM,0)
	centered(label,dest.x,dest.y,16,col,41)

const Grounds = preload("res://arena/grounds.gd")
const MAP_RADIUS := 96.0
const MAP_RANGE := 140.0 # metres from the local wizard to the rim
const SKULL_RADIUS := 12.0
const Park = preload("res://arena/park.gd")

# Project world X/Z into the camera's horizontal frame. Pitch never tilts the map.
static func map_frame(right:Vector3, origin:Vector2, player:Vector3) -> Transform2D:
	var angle := -Vector2(right.x,right.z).angle()
	return Transform2D(angle,origin).scaled_local(Vector2.ONE * MAP_RADIUS / MAP_RANGE).translated_local(-Vector2(player.x,player.z))

# Share a single disk texture so adjacent map dots batch in the canvas renderer.
var _disk:ImageTexture

func _dot(at:Vector2, radius:float, tint:Color):
	if not _disk:
		var disk := Image.create(128,128,false,Image.FORMAT_RGBA8)
		for y in 128:
			for x in 128:
				var distance := Vector2(x-63.5,y-63.5).length()
				disk.set_pixel(x,y,Color(1,1,1,clampf(64-distance,0,1)))
		disk.generate_mipmaps()
		_disk = ImageTexture.create_from_image(disk)
	draw_texture_rect(_disk,Rect2(at-Vector2.ONE*radius,Vector2.ONE*radius*2),false,tint)

# Intersect the moving lens with the fence so scenery outside the playable
# park stays dark. The same transform positions both the ground and markers.
static func map_lens(frame:Transform2D, center:Vector2) -> PackedVector2Array:
	var lens := PackedVector2Array()
	var fence := PackedVector2Array()
	var radius := MAP_RADIUS*Grounds.fence/MAP_RANGE
	var near_edge := center.distance_to(frame.origin) > radius-MAP_RADIUS
	for i in 64:
		var dir := Vector2.from_angle(i*TAU/64)
		lens.append(center+dir*MAP_RADIUS)
		if near_edge: fence.append(frame.origin+dir*radius)
	if not near_edge: return lens
	var overlap := Geometry2D.intersect_polygons(lens,fence)
	return overlap[0] if not overlap.is_empty() else PackedVector2Array()

static func map_uv(frame:Transform2D, lens:PackedVector2Array) -> PackedVector2Array:
	var world := frame.affine_inverse() * lens
	for i in world.size(): world[i] = world[i]/Park.map_width() + Vector2(0.5,0.5)
	return world

static func bell_offset(delta:Vector2) -> Vector2:
	return delta.limit_length(MAP_RADIUS-SKULL_RADIUS)

func _bell_icon(center:Vector2, delta:Vector2, at:Vector2):
	if delta.length()>MAP_RADIUS:
		var dir := delta.normalized()
		var side := dir.orthogonal()
		var rim := center+dir*MAP_RADIUS
		for r in [12,9]:
			draw_colored_polygon([rim+dir*r,rim+side*r-dir*5,rim-side*r-dir*5],PLUM if r==12 else MUSTARD)
	_dot(at,SKULL_RADIUS,PLUM)
	_dot(at,SKULL_RADIUS-2,RED)
	# Pixel skull with square eye sockets and three teeth.
	draw_rect(Rect2(at-Vector2(7,5),Vector2(14,9)),CREAM)
	draw_rect(Rect2(at-Vector2(5,7),Vector2(10,14)),CREAM)
	for side in [-1,1]:
		draw_rect(Rect2(at+Vector2(side*3-2,-3),Vector2(4,4)),PLUM)
		draw_rect(Rect2(at+Vector2(side*2-1,5),Vector2(2,2)),PLUM)
	draw_rect(Rect2(at+Vector2(-1,1),Vector2(2,2)),PLUM)

func _minimap(p, bell, boss, title := "Bell"):
	var grounds = game.park.grounds
	var center := Vector2(size.x-128,190)
	var frame := map_frame(p.camera.global_basis.x,center,p.position)
	_dot(center,MAP_RADIUS+6,PLUM)
	_dot(center,MAP_RADIUS+3,CREAM)
	_dot(center,MAP_RADIUS,Color("233644"))
	if game.park.map_texture:
		var lens := map_lens(frame,center)
		if lens.size()>=3:
			draw_colored_polygon(lens,Color.WHITE,map_uv(frame,lens),game.park.map_texture)
	var chests := PackedVector2Array()
	for i in grounds.stations.size():
		var st:Dictionary = grounds.stations[i]
		if st.kind == Grounds.STATION_BOSS_BELL or not game.prizes.nodes[i].visible: continue
		var at:Vector2 = frame * Vector2(st.pos.x,st.pos.z)
		if at.distance_to(center)>MAP_RADIUS-5: continue
		_dot(at,5,PLUM)
		match st.kind:
			Grounds.STATION_RELIC, Grounds.STATION_CHEST:
				chests.append(at)
			Grounds.STATION_RUSH_BELL: _dot(at,3,HEALTH)
			Grounds.STATION_SHRINE: _dot(at,3,Color("d1a4ff"))
			Grounds.STATION_SIZZLE_PRESS: _dot(at,3,Color("ff914f"))
			Grounds.STATION_PEPPER: _dot(at,3,Color("ff6fa8"))
			Grounds.STATION_ORDER: _dot(at,3,CREAM)
	# A chest somebody earned stays on the rim until they fetch it.
	var earned := PackedVector2Array()
	for drop in game.prizes.waiting_drops(game.me):
		var at:Vector2 = frame * Vector2(drop.pos.x,drop.pos.z)
		at = center+(at-center).limit_length(MAP_RADIUS-6)
		_dot(at,7,PLUM)
		earned.append(at)
	for id in game.order:
		if id == game.me: continue
		var ally = game.players[id]
		var at:Vector2 = frame * Vector2(ally.position.x,ally.position.z)
		at = center+(at-center).limit_length(MAP_RADIUS-6)
		_dot(at,6,PLUM)
		if ally.hp>0: _dot(at,4,game.colors[game.slot(id)])
		else: centered("+",at.x,at.y,16,HEALTH,14)
	for chest in chests: draw_rect(Rect2(chest-Vector2(3,3),Vector2(6,6)),MINT)
	for chest in earned: draw_rect(Rect2(chest-Vector2(4,4),Vector2(8,8)),MUSTARD)
	if boss:
		var at:Vector2 = frame * Vector2(boss.pos.x,boss.pos.z)
		at = center+(at-center).limit_length(MAP_RADIUS-8)
		_dot(at,8,RED)
		centered("!",at.x,at.y,15,CREAM,14)
	if bell:
		var delta:Vector2 = frame * Vector2(bell.position.x,bell.position.z)-center
		var label := center+Vector2(0,126)
		plate(Rect2(label-Vector2(76,16),Vector2(152,32)),MUSTARD)
		# Move the skull into the distance plate when it would cover the wizard.
		var close := delta.length()<SKULL_RADIUS+10
		_bell_icon(center,delta,label-Vector2(57,0) if close else center+bell_offset(delta))
		if close: label.x += 12
		centered("%s  %d m" % [title,roundi(p.position.distance_to(bell.position))],label.x,label.y,18,MUSTARD,120)
	elif not boss:
		plate(Rect2(center+Vector2(-76,110),Vector2(152,32)),MUSTARD)
		centered("Find the bell",center.x,center.y+126,18,MUSTARD,140)
	for r in [11,8]:
		draw_colored_polygon([center+Vector2(0,-r),center+Vector2(r*0.8,r*0.8),center,center+Vector2(-r*0.8,r*0.8)],PLUM if r==11 else CREAM)

# Project each ray onto the viewport edge so the middle stays clear at any aspect.
func _speed_lines(strength:float):
	for i in 80:
		var ray := Vector2.from_angle(i*2.39996)
		var edge := c*ray/maxf(absf(ray.x),absf(ray.y))
		var phase := fposmod(t*(2.0+0.19*(i%7))+i*0.371,1.0)
		var tail := c+edge*(0.60+0.40*phase)
		var head := tail+edge*(0.16+0.03*(i%5))
		var width := edge.normalized().orthogonal()*(1.7+0.85*(i%4))
		var color := CREAM if i%5==0 else Color.WHITE
		color.a = strength*smoothstep(0,0.22,phase)
		draw_primitive([tail,head+width,head+edge*0.06,head-width],[Color(color,0),color,color,color],[])

# Text this tall in metres shrinks with distance just like the enemy under it.
const NUMBER_SIZE := 0.46
const NUMBER_POINT := 28.0
const NUMBER_MAX_ZOOM := 1.5 # keeps a hit beside the lens from filling the screen
# One mipmapped glyph size, scaled per number, keeps a crowd of hits in two batches.
const NUMBER_RASTER := 48
var number_font := _number_font()

static func _number_font() -> FontFile:
	var font:FontFile = BOLD.duplicate()
	font.generate_mipmaps = true
	return font

static func number_zoom(cam:Camera3D,pos:Vector3,height:float) -> float:
	var depth := maxf(-cam.to_local(pos).z,cam.near)
	var metre := height*0.5/(depth*tan(deg_to_rad(cam.fov)*0.5))
	return minf(metre*NUMBER_SIZE/NUMBER_POINT,NUMBER_MAX_ZOOM)

func _damage_numbers(cam:Camera3D,parade):
	if parade.numbers.is_empty(): return
	var occupied:Array[Rect2] = []
	var shown := []
	# Give fresh hits the spot nearest the enemy. Lift older ones out of the way.
	for i in range(parade.numbers.size()-1,-1,-1):
		var hit = parade.numbers[i]
		if cam.is_position_behind(hit.pos): continue
		var at := cam.unproject_position(hit.pos)/scale
		if not Rect2(Vector2.ZERO,size).has_point(at): continue
		var age:float = (parade.clock-hit.start)/parade.NUMBER_LIFE
		var zoom := number_zoom(cam,hit.pos,size.y)
		# Keep the height gained while stacking when the camera turns. Rise scales with the text.
		hit.rise = maxf(hit.rise,12+64*sqrt(age))
		var tall := ((34.0 if hit.lethal else NUMBER_POINT)+6*(1-smoothstep(0,0.2,age)))*zoom
		var shrink := tall/NUMBER_RASTER
		var width := number_font.get_string_size(hit.label,HORIZONTAL_ALIGNMENT_LEFT,-1,NUMBER_RASTER).x*shrink
		var bounds := Rect2(at-Vector2(width,tall)*0.5,Vector2(width,tall)).grow(2*zoom)
		bounds.position.y -= hit.rise*zoom
		for other in occupied:
			if bounds.intersects(other): bounds.position.y = other.position.y-bounds.size.y
		hit.rise = (at.y-bounds.get_center().y)/zoom
		if hit.rise>135: continue
		# Scan bottom to top so moving up never returns to an earlier row.
		var index := occupied.bsearch_custom(bounds,func(a,b): return a.position.y>b.position.y)
		occupied.insert(index,bounds)
		var pos := (bounds.get_center()+Vector2(-width,(number_font.get_ascent(NUMBER_RASTER)-number_font.get_descent(NUMBER_RASTER))*shrink)*0.5)
		var alpha := 1-smoothstep(0.55,1,age)
		shown.append({"pos":pos,"shrink":shrink,"label":hit.label,"color":Color(MUSTARD if hit.lethal else CREAM,alpha)})
	# Outlines and fills use separate glyph textures, so draw each kind together.
	for n in shown:
		draw_set_transform(n.pos,0,Vector2.ONE*n.shrink)
		draw_string_outline(number_font,Vector2.ZERO,n.label,HORIZONTAL_ALIGNMENT_LEFT,-1,NUMBER_RASTER,10,Color(PLUM,n.color.a))
	for n in shown:
		draw_set_transform(n.pos,0,Vector2.ONE*n.shrink)
		draw_string(number_font,Vector2.ZERO,n.label,HORIZONTAL_ALIGNMENT_LEFT,-1,NUMBER_RASTER,n.color)
	draw_set_transform(Vector2.ZERO)

func _hud():
	var p = game.players[game.me]
	var director = game.combat
	var has_prizes = "prizes" in game and game.prizes != null
	if ui.page=="playing" and p is CharacterBody3D and p.camera:
		if p.speed_lines>0.01 and game.controls_enabled(): _speed_lines(p.speed_lines)
		_damage_numbers(p.camera,director.parade)
		for id in game.order:
			if id==game.me: continue
			var ally = game.players[id]
			var index:int = game.slot(id)
			_marker(p.camera,ally.position+Vector3.UP*3.3,"+" if ally.hp<=0 else "P%d"%(index+1),Color("ff7272") if ally.hp<=0 else game.colors[index])
		if has_prizes:
			var boss_bell = null
			var st_list:Array = game.park.grounds.stations
			for i in mini(game.prizes.nodes.size(), st_list.size()):
				var node = game.prizes.nodes[i]
				var st:Dictionary = st_list[i]
				if st.kind == game.park.Grounds.STATION_BOSS_BELL and game.prizes.gate_open: boss_bell = game.prizes.gate
				if not node.visible: continue
				if st.kind == game.park.Grounds.STATION_BOSS_BELL:
					if game.prizes.bell_discovered: boss_bell = node
			var boss = director.enemies.get(director.boss_id)
			if boss and boss.type == director.Rules.COOK and not game.prizes.gate_open: boss_bell = null
			var title := "Gate" if game.prizes.gate_open else "Bell"
			_minimap(p,boss_bell,boss,title)
			_world_prices(p.camera,p)
			for drop in game.prizes.waiting_drops(game.me):
				_marker(p.camera,drop.pos+Vector3.UP*2.6,"Free",MUSTARD)
			if boss_bell:
				_marker(p.camera,boss_bell.position+Vector3.UP*5.8,title,Color("ffc243"))
		if director.enemies.has(director.boss_id):
			_marker(p.camera,director.enemies[director.boss_id].pos+Vector3.UP*6.4,"!",Color("ffce6e"))
	if last_hp>p.hp: hurt = t+0.32
	last_hp = p.hp
	if hurt>t:
		draw_rect(Rect2(Vector2.ZERO,size),Color(1,0.08,0.16,(hurt-t)*0.4))
	_run_header(p,director)
	_vitals(p,director.enemy_count)
	_team()
	if has_prizes and p.hp>0:
		_station_hud(p)
	if p.hp<=0:
		plate(Rect2(c.x-225,c.y+76,450,70),HEALTH)
		centered("Down! A teammate can revive you.",c.x,c.y+98,22,CREAM,420)
		meter(Rect2(c.x-190,c.y+120,380,16),p.revive,MINT)
	if p.hp>0 and p.build.aimed.any(func(i): return i>=0): _reticle()
	var cd := float(game.get("resume_countdown") if game.get("resume_countdown") != null else 0.0)
	if cd>0:
		plate(Rect2(c.x-160,c.y-84,320,168),MUSTARD)
		sign_text("Resuming in",c-Vector2(0,43),28,280)
		sign_text(str(ceili(cd)),c+Vector2(0,23),76,200,MUSTARD)

func _world_prices(cam:Camera3D, p):
	var st_list:Array = game.park.grounds.stations
	var wallet:int = p.build.tickets
	var chest_price:int = game.prizes.chest_cost(game.me)
	for i in mini(game.prizes.nodes.size(), st_list.size()):
		if not game.prizes.nodes[i].visible: continue
		var st:Dictionary = st_list[i]
		var is_chest:bool = st.kind in [Grounds.STATION_CHEST, Grounds.STATION_RELIC]
		if not is_chest and st.kind != Grounds.STATION_SIZZLE_PRESS: continue
		var d2:float = p.position.distance_squared_to(st.pos)
		if d2 > 784.0: continue # 28 m
		var world_pt:Vector3 = st.pos + Vector3.UP * (2.35 if is_chest else 3.4)
		if cam.is_position_behind(world_pt): continue
		var at := cam.unproject_position(world_pt) / scale
		if not Rect2(Vector2(28, 76), size - Vector2(56, 152)).has_point(at): continue
		if at.x > size.x - 252 and at.y < 340: continue
		if not is_chest:
			plate(Rect2(at-Vector2(78,14),Vector2(156,28)),MUSTARD,PLUM,2)
			centered("Duplicate item",at.x,at.y,17,CREAM,144)
			continue
		var afford := wallet >= chest_price
		var trim := (MUSTARD if st.kind == Grounds.STATION_RELIC else MINT) if afford else Color("9e7888")
		var r := Rect2(at - Vector2(36, 14), Vector2(72, 28))
		plate(r, trim, PLUM, 2)
		picture(TICKET, r.position.x + 15, at.y, 18)
		centered(str(chest_price), r.end.x - 22, at.y, 17, CREAM if afford else HEALTH, 40)

func _station_hud(p):
	var prompt:Dictionary = game.prizes.nearby_prompt(p.position, game.me)
	if prompt.is_empty(): return
	var col:Color = prompt.get("color", MUSTARD)
	var afford:bool = prompt.get("affordable", true)
	var text:String = prompt.get("text", "")
	var y := size.y - 148.0
	if prompt.has("ratio"):
		var w := clampf(BODY.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 64.0, 290.0, 480.0)
		var r := Rect2(c.x - w * 0.5, y - 28.0, w, 58.0)
		plate(r, col, PLUM, 3)
		centered(text, c.x, r.position.y + 18.0, 18, CREAM, w - 24.0)
		meter(Rect2(r.position.x + 16.0, r.position.y + 34.0, w - 32.0, 14.0), float(prompt.ratio), col)
	else:
		var w := clampf(BODY.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 48.0, 240.0, 560.0)
		var r := Rect2(c.x - w * 0.5, y - 20.0, w, 40.0)
		plate(r, col if afford else HEALTH, PLUM, 3)
		centered(text, c.x, y, 18, CREAM if afford else Color("ff9e9e"), w - 24.0)

func _stage() -> int:
	var number = game.combat.get("stage")
	return number if number != null else 1

func _run_header(p,director):
	progress_plate(Vector2(26,20),p.level,director.kills,float(p.xp)/game.need(p.level,p))
	var last_call:bool = director.get("last_call")==true
	var phase := "Overtime" if game.endless else "Stage %d"%_stage()
	if director.get("stage") != null and not last_call and director.swarming(): phase = "Swarm!"
	var start:float = director.get("stage_start") if director.get("stage_start") != null else 0.0
	var remain:float = preload("res://combat/director.gd").STAGE_DURATION-(game.elapsed-start)
	var clock := "+%d:%02d"%[floori(-remain/60),int(-remain)%60] if last_call and remain<=0 else "%02d:%02d"%[floori(remain/60),int(remain)%60]
	plate(Rect2(c.x-142,20,284,54),MUSTARD)
	draw_rect(Rect2(c.x-140,22,154,50),RED)
	sign_text("Last Call!" if last_call else phase,Vector2(c.x-63,47),29,140)
	sign_text(clock,Vector2(c.x+76,47),32,112,MUSTARD)
	var tickets := Rect2(size.x-148,20,122,54)
	plate(tickets)
	picture(TICKET,tickets.position.x+27,tickets.get_center().y,32)
	centered(str(p.build.tickets),tickets.end.x-41,tickets.get_center().y,23,CREAM,66)
	if director.boss_name:
		plate(Rect2(c.x-210,88,420,62),HEALTH)
		sign_text(director.boss_name,Vector2(c.x,108),23,390)
		meter(Rect2(c.x-194,126,388,14),director.boss_ratio,HEALTH)

func _team():
	var y := 126
	for id in game.order:
		if id==game.me: continue
		var ally = game.players[id]
		var index:int = game.slot(id)
		var down:bool = ally.hp<=0
		var busy_ally:bool = game.has_method("is_busy") and game.is_busy(id)
		plate(Rect2(26,y-16,198,32),HEALTH if down else (MUSTARD if busy_ally else game.colors[index]),PLUM,2)
		words("P%d%s"%[index+1," +" if down else (" *" if busy_ally else "")],36,y,16,game.colors[index])
		meter(Rect2(81,y-7,132,14),ally.revive if down else ally.hp/ally.max_hp,HEALTH if down else (MUSTARD if busy_ally else MINT))
		y += 40

func _vitals(p,enemies:int):
	var bottom := size.y-24
	gauge(Rect2(c.x-182,bottom-74,364,74),"HP","%d / %d"%[ceili(p.hp),ceili(p.max_hp)],p.hp/p.max_hp,HEALTH)
	if p is CharacterBody3D:
		var speed := roundi(Vector2(p.velocity.x,p.velocity.z).length())
		gauge(Rect2(size.x-220,bottom-74,194,74),"Dash","%d m/s"%speed,1-p.dash_cooldown/0.85,MINT)
	var tags := []
	var ail = p.get("ail")
	if ail:
		for i in AILMENTS.size():
			if ail&(1<<i): tags.append(AILMENTS[i])
	for i in tags.size():
		var x:float = c.x+(i-(tags.size()-1)*0.5)*104
		plate(Rect2(x-48,bottom-112,96,26),tags[i][1],tags[i][1],0)
		centered(tags[i][0],x,bottom-99,14,PLUM,88)
	plate(Rect2(26,bottom-103,148,34),RED,RED,2)
	sign_text("Hungries  %02d"%enemies,Vector2(100,bottom-86),19,134)
	var total:int = p.build.held.size()
	if total>6:
		plate(Rect2(326,bottom-50,50,50),MUSTARD)
		centered("+%d"%(total-5),351,bottom-25,20,CREAM,44)
	for i in (5 if total>6 else total):
		var spot := Vector2(51+i*60,bottom-25)
		_slot(p.build.held[i],spot.x,spot.y,50)
		var hand:int = p.build.aimed.find(i)
		if hand>=0: keycap(Rect2(spot-Vector2(26,32),Vector2(26,19)),_hand(hand))

const AILMENTS = [["BURNING",Color("ff8a3c")],["SOAKED",Color("7fe3ff")],["GREASY",Color("ffc64d")],["SHOCKED",Color("fff56b")],["ON ICE",Color("d8f7ff")],["CORRODED",Color("b9f04a")]]

func _hand(hand:int) -> String:
	return (["RT","RB"] if ui.pad else ["L","R"])[hand]

func _reticle():
	for pair in [[NIGHT,6.0],[WHITE,2.5]]:
		for dir in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
			draw_line(c+dir*8,c+dir*17,pair[0],pair[1],true)
		draw_circle(c,pair[1]*0.8,pair[0],true,-1,true)

func _slot(slot:Vector2i,x:float,y:float,d:float):
	var icons := []
	for code in Build.components(slot): icons.append(spell(code))
	spell_tile(Rect2(x-d/2,y-d/2,d,d),icons,"M" if slot.x<0 else str(slot.y),slot.y==5)

func _hover_label(tile:Rect2,at:Vector2,label:String):
	hover_name = label
	draw_rect(tile.grow(1),MUSTARD,false,3)
	draw_rect(Rect2(at-Vector2(127,13),Vector2(254,26)),MUSTARD)
	centered(label,at.x,at.y,19,PLUM,240)

func _inventory(o:Vector2,kit,aim:=false):
	var pointer := hover_point/scale
	var pitch := 122 if aim else 84
	var counts = {}
	for item in kit.loot: counts[item] = counts.get(item,0)+1
	var first:int = ui.hand_page*6 if aim else 0
	var columns := 7 if counts.size()>18 else (6 if counts.size()>15 else 5)
	var item_pitch := 32 if columns==7 else (36 if columns==6 else 42)
	var rows := ceili(float(counts.size())/columns)
	var framed:bool = ui.page in ["upgrade","pause","defeat","victory"]
	if framed:
		var pane := o-Vector2(30,30)
		var width := 300
		var height := 548
		if ui.page=="upgrade":
			height = 446+rows*item_pitch
			pane.x += 14
			width = 270
			_panel_header(pane,width,height)
		else:
			if aim: height = 490+rows*item_pitch
			_panel_header(pane,width,height)
		for i in range(maxi(0,kit.held.size()-first),6):
			var slot := Rect2(o.x+4+81*(i%3),o.y+61+pitch*floori(i/3.0),66,66)
			draw_rect(slot,edge)
			draw_rect(slot.grow(-2),background)
			centered("+",slot.get_center().x,slot.get_center().y,22,edge)
	heading("Loadout",o.x,o.y,29,140 if aim else 240,CREAM if framed else ink,0)
	var total:int = kit.held.size()
	for i in range(first,mini(first+6,total)):
		var x = o.x+37+81*(i%3)
		var y = o.y+94+pitch*floori((i-first)/3.0)
		_slot(kit.held[i],x,y,66)
		var tile := Rect2(x-33,y-33,66,66)
		if tile.has_point(pointer):
			var code:int = kit.held[i].x
			_hover_label(tile,o+Vector2(119,46),Book.SPELLS[code].title if code>=0 else Build.label(kit.held[i]))
		if aim and not Build.aimable(kit.held[i]):
			var note := _aim_rect(o,i-first,pitch).get_center()
			heading("Auto",note.x,note.y,16,60,muted)
		elif aim:
			var hand:int = kit.aimed.find(i)
			var label := "Aim "+_hand(hand) if hand>=0 else "Auto"
			# The overlay already registered these buttons.
			for j in actions.size():
				if actions[j].action=="aim_"+str(i): _paint(j,label,hand>=0,true)
	# Show spell names in the space above the grid, clear of the aim buttons.
	if hover_name.is_empty():
		words("SPELLS  %d / 6"%total if total<=6 else "SPELLS  %d  ·  DEBUG"%total,o.x,o.y+(45 if framed else 35),14,muted)
	var top = o.y+(322 if aim else 265)
	if framed: draw_dashed_line(Vector2(o.x,top-24),Vector2(o.x+238,top-24),edge,2,6)
	if framed:
		_tome_strip(Vector2(o.x,top),kit.tomes.ranks,pointer)
		top += 88
	heading("Items",o.x,top,23,240,ink,0)
	if not kit.loot: words("NO ITEMS YET",o.x,top+32,14,muted)
	var j = 0
	for item in counts:
		var x = o.x+(j%columns+0.5)*(240.0/columns)
		var y = top+48+floori(float(j)/columns)*item_pitch
		if ui.page in ["victory","defeat"] and j==9 and counts.size()>10:
			centered("+%d"%(counts.size()-j),x,y,17,ink)
			break
		picture(art("items/"+ITEM_ART[item]),x,y,item_pitch-4)
		var icon := Rect2(Vector2(x,y)-Vector2.ONE*item_pitch/2,Vector2.ONE*item_pitch)
		if icon.has_point(pointer):
			_hover_label(icon,Vector2(o.x+119,top),Build.ITEMS[item][0])
		if counts[item]>1: centered(str(counts[item]),x+15,y+13,14,WHITE,26,3)
		j += 1

func _tome_strip(o:Vector2,ranks:Dictionary,pointer:Vector2):
	heading("Tomes",o.x,o.y,23,145,ink,0)
	words("%d / 4"%ranks.size(),o.x+236,o.y,17,muted,2)
	var books := ranks.keys()
	for i in Tomes.LIMIT:
		var tile := Rect2(o+Vector2(i*61,19),Vector2(52,44))
		var spot := tile.get_center()
		draw_rect(tile,edge)
		draw_rect(tile.grow(-2),background)
		if i>=books.size():
			centered("+",spot.x,spot.y,20,muted)
			continue
		var id:int = books[i]
		var rank:int = ranks[id]
		var book:Array = Tomes.BOOKS[id]
		picture(art("perks/"+book[2]),spot.x-3,spot.y,38)
		var badge := tile.end-Vector2(7,7)
		draw_circle(badge,11,PLUM)
		centered(str(rank),badge.x,badge.y,15,MUSTARD if rank==Tomes.MAX_RANK else CREAM)
		if tile.has_point(pointer): _hover_label(tile,o+Vector2(119,0),book[0]+"  "+str(rank)+" / 5")

func _copy(s:String,x:float,y:float,width:int):
	var rows := [""]
	for word in s.split(" "):
		var next = (rows[-1]+" "+word).strip_edges()
		if BODY.get_string_size(next,0,-1,20).x>width: rows.append(word)
		else: rows[-1] = next
	for i in rows.size(): words(rows[i],x,y+25*(i-(rows.size()-1)*0.5),20,ink,1,width,false)

const RARITY = ["Standard","Deluxe","Premium","Signature"]
const PRIZE_COLORS = [Color("ffce78"),Color("86e5b4"),Color("87ceff"),Color("ff94be")]

func _spark(at:Vector2,d:float,col:Color):
	var points := PackedVector2Array()
	for i in 8:
		points.append(at+Vector2.UP.rotated(i*PI/4)*d*(1.0 if i%2==0 else 0.32))
	draw_colored_polygon(points,col)

func _prize_art(r:Rect2,tint:Color):
	var center := r.get_center()
	var base := tint.lerp(PLUM,0.62) if ui.dark else tint.lerp(CREAM,0.45)
	draw_rect(r,base)
	var corners := [r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)]
	for i in 4:
		var start:Vector2 = corners[i]
		var end:Vector2 = corners[(i+1)%4]
		for j in range(0,8,2):
			draw_colored_polygon(PackedVector2Array([center,start.lerp(end,j/8.0),start.lerp(end,(j+1)/8.0)]),base.lerp(tint,0.46))
	var scale_x := minf(1.0,r.size.x/268.0)
	for side in [-1,1]:
		_spark(center+Vector2(side*94*scale_x,side*31),13*scale_x,Color.WHITE)
		_spark(center+Vector2(side*106*scale_x,-side*16),6*scale_x,Color.WHITE)

func _choice_card(r:Rect2,i:int,data:Dictionary):
	var x := r.get_center().x
	var y := r.position.y
	var selected:bool = ui.focus==i
	var rarity := clampi(int(data.get("rarity",0)),0,3)
	var tint:Color = PRIZE_COLORS[rarity]
	plate(r,MUSTARD if selected else edge,paper,4)
	if selected: draw_rect(r.grow(-3),MUSTARD,false,6.0)
	var inner := r.grow(-6)
	draw_rect(Rect2(inner.position,Vector2(inner.size.x,44)),PLUM)
	keycap(Rect2(inner.position+Vector2(9,8),Vector2(28,28)),str(i+1))
	_prize_art(Rect2(inner.position+Vector2(0,44),Vector2(inner.size.x,182)),tint)
	var kind := "INSTANT"
	var label:String = data.title
	# Tomes and spells share a layout: a chip, five bars and what the pick adds.
	var badge:String = RARITY[rarity].to_upper()
	var level := 0
	var old := 0
	var effect := ""
	match data.get("kind","stat"):
		"tome":
			var book:Array = Tomes.BOOKS[data.code]
			kind = "NEW TOME" if not data.upgrade else "TOME +%d"%(data.rank-data.old)
			label = book[0]
			level = data.rank
			old = data.old
			badge = "RANK %d / %d"%[level,Tomes.MAX_RANK]
			effect = data.effect
			picture(art("perks/"+book[2]),x,y+136,150)
		"fusion":
			kind = "MASTER FUSION"
			var pair = Build.RECIPES[data.recipe].slice(1)
			for k in 2: picture(spell(pair[k]),x+(k-0.5)*78,y+136,110)
		"spell":
			var code:int = data.code
			level = data.tier
			old = level-1
			badge = "TIER %d / %d"%[level,Build.MAX_TIER]
			kind = "NEW SPELL"
			if data.get("upgrade",false):
				kind = "SPELL +1"
				effect = Build.tier_gain(code)
			label = Book.SPELLS[code].title
			var schools:Array = Book.SPELLS[code].schools
			for k in schools.size():
				school_badge(schools[k],inner.end.x-23-33*(schools.size()-k-1),y+28)
			picture(spell(code),x,y+136,158)
		_:
			picture(art("perks/"+data.key.to_snake_case()),x,y+136,158)
	sign_text(kind,Vector2(x,y+28),21,inner.size.x-144)
	draw_rect(Rect2(inner.position.x,y+230,inner.size.x,3),PLUM)
	plate(Rect2(x-75,y+214,150,34),PLUM,tint,0)
	centered(badge,x,y+231,16,PLUM)
	if level:
		heading(label,x,y+278,28,r.size.x-24)
		for k in Tomes.MAX_RANK:
			var bar := Rect2(x-84+34*k,y+301,30,8)
			draw_rect(bar,teal if k<old else (MUSTARD if k<level else edge))
		if effect: centered(effect,x,y+337,21,teal,r.size.x-24)
		_copy(data.description,x,y+392 if effect else y+374,int(r.size.x-30))
	else:
		heading(label,x,y+288,29,r.size.x-30)
		_copy(data.description,x,y+374,int(r.size.x-36))
	draw_dashed_line(Vector2(inner.position.x+7,y+445),Vector2(inner.end.x-7,y+445),edge,2,7)
	action_button(Rect2(inner.position.x+10,y+461,inner.size.x-20,58),"Take",selected,ui.pressed==i,true,false,30)

func _marquee(title:String,banner:Vector2):
	words(title.to_upper(),banner.x+3,banner.y+4,49,PLUM,1,436,true,9,DISPLAY)
	words(title.to_upper(),banner.x,banner.y,49,MUSTARD,1,436,true,6,DISPLAY)
	var span := minf(436,DISPLAY.get_string_size(title.to_upper(),0,-1,49).x)*0.5+38
	for side in [-1,1]:
		_spark(banner+Vector2(side*span,0),18,PLUM)
		_spark(banner+Vector2(side*span,0),12,MUSTARD)

func _panel_header(at:Vector2,width:float,height:float):
	plate(Rect2(at,Vector2(width,height)),ink,paper)
	plate(Rect2(at,Vector2(width,60)),MUSTARD)

func _press_menu():
	var count:int = game.choices.size()
	var cancel:Rect2 = actions[count].rect
	var width := 860.0
	var top := _panel(width,2*(cancel.end.y+22-c.y),"Sizzle Press")
	_note("Pick an item to duplicate. You’ll lose one different item at random.",top.y+93,width-60)
	for i in count:
		var r:Rect2 = actions[i].rect
		var card:Dictionary = game.choices[i]
		var at := r.get_center()
		action_button(r,"",ui.focus==i,ui.pressed==i)
		picture(art("items/"+ITEM_ART[card.code]),at.x,at.y-2,r.size.x-18)
	if ui.focus>=0 and ui.focus<count:
		var item:Dictionary = game.choices[ui.focus]
		var title:String = item.title
		if item.count>1: title += "  ×%d"%item.count
		centered(title,c.x,cancel.position.y-65,25,ink,width-60)
		_note(item.description,cancel.position.y-34,width-60,muted)
	action_button(cancel,"Cancel",ui.focus==count,ui.pressed==count)
	centered("%ds"%ceili(game.level_timer),top.x+width-78,top.y+62,22,ink)

func _counter():
	if game.get("offer_kind")=="press" and game.choices:
		_press_menu()
		return
	if game.get("waiting_level") == true:
		var rows:int = game.order.size()
		var top:float = _panel(640,190+rows*46,"Ready!").y+140
		var secs := ceili(float(game.get("level_timer") if game.get("level_timer") != null else 0.0))
		_note("Waiting for the other wizards (%ds)" % secs if secs > 0 else "Waiting for the other wizards", top-35)
		for i in rows:
			var id:int = game.order[i]
			var y := top+20+i*46
			var hue:Color = game.colors[game.slot(id)]
			plate(Rect2(c.x-260,y-18,520,38),hue,PLUM,2)
			words("P%d%s"%[game.slot(id)+1,"  (you)" if id==game.me else ""],c.x-246,y,18,hue)
			var pick:String = game.level_picks.get(id,"")
			words(pick if pick else "Choosing...",c.x+246,y,18,CREAM if pick else MUSTARD,2,370,false)
		return
	var kit = game.players[game.me].build
	var o := c-Vector2(616,358)
	var title:String = {"boon":"High-Striker Boon!","golden":"Golden Boon!"}.get(game.get("offer_kind"),"Level Up!")
	var banner := o+Vector2(468,33)
	_marquee(title,banner)
	plate(Rect2(o.x+28,o.y+11,130,42),CREAM)
	sign_text("Stage %d"%_stage(),o+Vector2(93,32),23,110)
	var lt := float(game.get("level_timer") if game.get("level_timer") != null else 0.0)
	if lt > 0.0:
		plate(Rect2(o.x+810,o.y+11,98,42),MUSTARD,RED if lt<5 else PLUM)
		centered("%ds"%ceili(lt),o.x+859,o.y+32,24,CREAM)
	var count:int = game.choices.size()
	for i in count:
		var r:Rect2 = actions[i].rect if i < actions.size() else Rect2(o.x+28+i*300,o.y+78,280,536)
		_choice_card(r,i,game.choices[i])
	_inventory(o+Vector2(962,108),kit)
	plate(Rect2(o.x+28,o.y+648,216,56),CREAM)
	picture(TICKET,o.x+59,o.y+676,36)
	sign_text("Tickets",o+Vector2(125,676),22,82)
	centered(str(kit.tickets),o.x+204,o.y+676,28,MUSTARD,66)
	if actions.size()>count:
		var cost:int = game.reroll_price()
		var price := "Free" if cost==0 else ("1 ticket" if cost==1 else "%d tickets"%cost)
		var button := "Reroll [%s]  ·  %s  ·  %d left"%["Y" if ui.pad else "R",price,game.rerolls_left()]
		action_button(actions[count].rect,button,ui.focus==count,ui.pressed==count,false,kit.tickets<cost,21)
	else: centered("No rerolls left this run",o.x+722,o.y+675,18,CREAM,400,4)

func chest_rarity() -> int:
	return clampi(int(game.chest_reveal.get("rarity",0)),0,3)

func chest_settled() -> float:
	return ChestShow.settles_at(chest_rarity())

func arm_chest():
	var data:Dictionary = game.chest_reveal
	show_chest.arm(chest_rarity(),_gold_chest(),_chest_item(data),_chest_item(data.get("bonus",{})))

# The id of the item inside, or nothing for a relic.
func _chest_item(data:Dictionary) -> String:
	return "" if data.is_empty() or data.get("kind","item")=="relic" else ITEM_ART[clampi(int(data.get("code",0)),0,ITEM_ART.size()-1)]

func _gold_chest() -> bool:
	return int(game.chest_reveal.get("chest_kind",Grounds.STATION_CHEST))==Grounds.STATION_RELIC

func _reward(prize,at:Vector2,extent:float):
	if prize.shown.is_empty():
		for ring in [[0.43,PLUM],[0.37,MUSTARD],[0.20,CREAM]]: _spark(at,extent*ring[0],ring[1])
	else: picture(prize.get_texture(),at.x,at.y,extent*1.15)

# The chest itself and its effects are in chest_show.gd, behind all this.
func _chest_reveal():
	if game.chest_reveal.is_empty(): return
	var rarity := chest_rarity()
	var title := "Gold Chest" if _gold_chest() else "Prize Chest"
	var opened:float = ui.chest_anim-ChestShow.opens_at(rarity)
	var settled:float = ui.chest_anim-chest_settled()
	if opened<0:
		_marquee(title,c-Vector2(0,250))
		centered("Click or press Enter to skip",c.x,c.y+290,17,CREAM,340,3)
		return
	c += show_chest.shake()
	if rarity>=2:
		# The best prizes are announced by name.
		var pop := 1+0.7*exp(-opened*9)
		draw_set_transform(Vector2(c.x,c.y-318),0,Vector2.ONE*pop)
		_marquee(RARITY[rarity]+"!",Vector2.ZERO)
		draw_set_transform(Vector2.ZERO)
	var data:Dictionary = game.chest_reveal
	var bonus:Dictionary = data.get("bonus",{})
	var offset := 228.0 if bonus else 0.0
	if settled<0:
		var q:float = opened/(opened-settled)
		var from:Vector2 = show_chest.mouth()
		var at:Vector2 = from.lerp(c-Vector2(0,118),1-pow(1-q,3))
		var extent := 176*minf(1,q*2.6)*(1+0.24*sin(q*PI))
		_reward(show_chest.prize,at-Vector2.RIGHT*offset*q,extent)
		if bonus: _reward(show_chest.bonus_prize,at+Vector2.RIGHT*offset*q,extent)
		return
	# A bonus uses the same reveal, timer and dismiss action.
	var grow := 1-0.35*exp(-settled*15)*cos(settled*22)
	draw_set_transform(c*(1-grow),0,Vector2.ONE*grow)
	_reward_card(title,data,show_chest.prize,c.x-offset)
	if bonus: _reward_card("Good Scraps",bonus,show_chest.bonus_prize,c.x+offset)
	draw_set_transform(Vector2.ZERO)
	if not actions.is_empty():
		action_button(actions[0].rect,"Take both" if bonus else "Take",true,ui.pressed==0,true,false,30)

func _reward_card(title:String,data:Dictionary,prize,x:float):
	var rarity:int = data.rarity
	var tint:Color = PRIZE_COLORS[rarity]
	var card := Rect2(x-216,c.y-260,432,444)
	plate(card,tint,paper,6)
	draw_rect(card.grow(-3),tint,false,5)
	var inner := card.grow(-6)
	draw_rect(Rect2(inner.position,Vector2(inner.size.x,46)),PLUM)
	sign_text(title,Vector2(x,inner.position.y+23),23,inner.size.x-40,tint)
	_prize_art(Rect2(inner.position+Vector2(0,46),Vector2(inner.size.x,192)),tint)
	var high := 0.0 if prize.shown.is_empty() else 9.0 # Clear of the rarity plate.
	_reward(prize,Vector2(x,inner.position.y+142-high+sin(t*3)*5),152)
	var count:int = int(data.get("count",1))
	if count>1:
		var badge := Rect2(inner.end.x-66,inner.position.y+56,54,32)
		plate(badge,MUSTARD,PLUM,2)
		centered("×%d"%count,badge.get_center().x,badge.get_center().y,18,MUSTARD,46)
	draw_rect(Rect2(inner.position.x,inner.position.y+238,inner.size.x,3),PLUM)
	plate(Rect2(x-86,inner.position.y+221,172,36),PLUM,tint,0)
	centered(RARITY[rarity].to_upper(),x,inner.position.y+239,17,PLUM)
	heading(str(data.get("title","")),x,inner.position.y+294,32,inner.size.x-32)
	_copy(str(data.get("description","")),x,inner.position.y+368,int(inner.size.x-44))

func _hero_card(at:Vector2,dims:Vector2,tint:Color):
	plate(Rect2(at,dims),MUSTARD)
	var art_rect := Rect2(at+Vector2(5,5),dims-Vector2(10,63))
	_prize_art(art_rect,tint)
	var pos := art_rect.get_center()
	portrait(pos.x,pos.y,minf(art_rect.size.y-12,art_rect.size.x*1.1),game.profile.hero)
	heading(game.profile.HEROES[game.profile.hero][0],pos.x,at.y+dims.y-29,28,dims.x-22,CREAM)

func _stat_row(at:Vector2,width:float,label:String,value:String):
	words(label,at.x,at.y,20,ink,0,width*0.53)
	words(value,at.x+width,at.y,22,teal,2,width*0.46)

func _pause():
	var p = game.players[game.me]
	_marquee("Paused" if game.kind=="solo" else "Team Paused",c-Vector2(0,337))
	var hero := c+PAUSE_HERO
	_hero_card(hero,Vector2(300,262),PRIZE_COLORS[0])
	plate(Rect2(hero+Vector2(0,276),Vector2(300,82)),CREAM)
	centered("HP  %d / %d"%[ceili(p.hp),ceili(p.max_hp)],hero.x+150,hero.y+294,18,CREAM)
	meter(Rect2(hero.x+14,hero.y+308,272,18),p.hp/maxf(1,p.max_hp),HEALTH)
	centered("3s countdown on resume",hero.x+150,hero.y+341,16,CREAM)
	_inventory(c+PAUSE_LOADOUT,p.build,true)
	for i in actions.size():
		if actions[i].has("label"): _paint(i,actions[i].label,i==0)
	var at := c+Vector2(128,-275)
	var rows := [["Stage","%d / 3"%_stage()],["Time",_clock()],["Hungries killed",game.combat.kills],["Level",p.level],["Tickets",p.build.tickets]]
	if game.steam.active: rows.append(["Code",game.steam.code])
	elif game.kind=="host": rows.append(["LAN",ui.lan])
	var bonuses:Array = p.build.stats.keys()
	var lines := ceili(bonuses.size()/2.0)
	var row_height := 42 if lines>9 else 48
	var base := 86+rows.size()*row_height
	var pitch := minf(34, (608.0-base)/maxi(1,lines))
	_panel_header(at,428,base+(42+pitch*lines if lines else 0))
	heading("Run stats",at.x+24,at.y+30,29,380,CREAM,0)
	for i in rows.size():
		var pos := at+Vector2(24,93+i*row_height)
		if i%2==0: draw_rect(Rect2(pos-Vector2(12,row_height/2.0-2),Vector2(404,row_height-4)),background)
		_stat_row(pos,380,rows[i][0],str(rows[i][1]))
	if lines:
		draw_dashed_line(at+Vector2(20,base),at+Vector2(408,base),edge,2,7)
		for i in bonuses.size():
			var stat:String = bonuses[i]
			var pos := at+Vector2(22+198*(i%2),base+30+floori(i/2.0)*pitch)
			words("Regen / 10s" if stat=="Regen" else stat.capitalize(),pos.x,pos.y,17,ink,0,124)
			var unit := "%" if stat in ["Damage","AttackSpeed","MoveSpeed","FamilySize","DoubleDip","CritChance","Leech","Dodge","FireResistance","ChillPotency","FluidDepth","Duration","AcidPotency","Leftovers","TheWorks"] else ""
			words("+%s"%Book.Balance.tidy(p.build.stats[stat])+unit,pos.x+184,pos.y,17,teal,2,57)

func _result():
	var won:bool = ui.page=="victory"
	var p = game.players[game.me]
	_marquee("Run complete!" if won else "Game over",c-Vector2(0,343))
	plate(Rect2(c-Vector2(239,302),Vector2(478,45)),MUSTARD)
	centered("Stage %d    ·    %s    ·    %s"%[_stage(),_clock(),game.profile.HEATS[game.heat]],c.x,c.y-280,21,CREAM,450)
	_hero_card(c+Vector2(-580,-231),Vector2(370,468),MINT if won else Color("ff9278"))
	_inventory(c+Vector2(-130,-201),p.build)
	var at := c+Vector2(190,-231)
	_panel_header(at,390,468)
	heading("Run stats",at.x+26,at.y+30,29,338,CREAM,0)
	_stat_row(at+Vector2(26,104),338,"Hungries killed",str(game.combat.kills))
	_stat_row(at+Vector2(26,162),338,"Level",str(p.level))
	_stat_row(at+Vector2(26,220),338,"Tickets",str(p.build.tickets))
	draw_dashed_line(at+Vector2(20,263),at+Vector2(370,263),edge,2,7)
	plate(Rect2(at+Vector2(20,290),Vector2(350,94)),MUSTARD)
	picture(art("ui/power-up-token"),at.x+74,at.y+337,68)
	sign_text("Tokens gained",at+Vector2(232,315),22,210)
	centered("+%d"%game.profile.payout,at.x+232,at.y+355,40,MUSTARD,210)
	_stat_row(at+Vector2(26,426),338,"Total tokens",str(game.profile.totals.get("tokens",0)))
	var team:bool = game.kind!="solo"
	var buttons := [["leave",_leave_label("Leave party" if team else "Return to menu")]]
	if game.host:
		if team: buttons.push_front(["party","Back to party"])
		elif not won: buttons.push_front(["again","Run again"])
		if won: buttons.push_front(["endless","Play endless"])
	else: centered("Waiting for the host",c.x-395,c.y+301,24,CREAM,360,5)
	if buttons.size()<3: buttons.append(["exit","Exit game"])
	for i in buttons.size():
		_button(buttons[i][0],buttons[i][1],Rect2(c.x+210-395*(buttons.size()-1-i),c.y+270,370,62),"",false,i==0 and game.host)

const PAGE_SIZE := 15

static func roster_columns(count:int) -> int:
	return 3 if count<=6 else 5

func _roster_tile(r:Rect2,index:int,unlocked:bool,large:bool):
	var active:bool = ui.focus==index
	var selected:bool = game.profile.hero==index
	var center := r.get_center()
	action_button(r,"",active,ui.pressed==index)
	if selected and not active: draw_rect(r.grow(-3),MUSTARD,false,3)
	var height := r.size.y-46 if large else r.size.y-15
	var y := center.y-(17 if large else 2)
	if index*portrait_tile.y<PORTRAITS.get_height()*PORTRAIT_COLUMNS:
		if not unlocked and not active:
			draw_rect(r.grow(-4).grow_side(SIDE_BOTTOM,-5),TRACK)
		portrait(center.x,y,height,index,unlocked)
	else:
		sign_text(game.profile.HEROES[index][0],Vector2(center.x,y),19,r.size.x-12,PLUM if active else CREAM)
	if large:
		sign_text(game.profile.HEROES[index][0],Vector2(center.x,r.end.y-24),20,r.size.x-14,PLUM if active else CREAM)
	var badge := r.position+Vector2(r.size.x-16,16)
	if not unlocked:
		draw_circle(badge,12,CREAM)
		picture(LOCK,badge.x,badge.y,16)
	elif selected:
		draw_circle(badge,12,MINT)
		line([badge+Vector2(-6,0),badge+Vector2(-2,4),badge+Vector2(6,-5)],PLUM,3)

func _roster():
	var profile = game.profile
	var mask = profile.earned_mask()
	var zoom := minf(size.x/1280,size.y/720)
	var origin := c-Vector2(640,360)*zoom
	_menu_shade(origin,zoom)
	draw_set_transform(origin+Vector2(305,58)*zoom,deg_to_rad(-4),Vector2.ONE*zoom)
	for i in 2:
		var label := "CHOOSE YOUR" if i==0 else "WIENER"
		var x := -81 if i==0 else 138
		var w := 260 if i==0 else 149
		words(label,x,7,48,RED,1,w,true,13,sign_font)
		words(label,x,0,48,CREAM if i==0 else MUSTARD,1,w,true,10,sign_font)

	draw_set_transform(origin,0,Vector2.ONE*zoom)
	var count:int = profile.HEROES.size()
	var columns := roster_columns(count)
	var first:int = ui.preview - ui.preview%PAGE_SIZE
	var paged := count>PAGE_SIZE
	var stride := Vector2(464.0/columns,167 if columns==3 else (99 if paged else 112))
	for i in count:
		var slot := i-first
		var rect := Rect2()
		if slot>=0 and slot<PAGE_SIZE:
			var cell := Vector2(slot%columns,floori(float(slot)/columns))
			var r := Rect2(Vector2(60,108)+cell*stride,stride-Vector2(8,8))
			rect = Rect2(origin+r.position*zoom,r.size*zoom)
			_roster_tile(r,i,profile.valid(i,mask),columns==3)
		# Keep action indices aligned with profile IDs across pages.
		actions.append({"rect":rect,"action":"entry"+str(i)})

	var highest:int = profile.highest()
	var heat:int = ui.focus-count if ui.focus>=count and ui.focus<count+profile.HEATS.size() else profile.heat
	plate(Rect2(60,454,456,121),PLUM)
	sign_text("Heat",Vector2(76,478),24,90,MUSTARD,0)
	words(profile.MODIFIERS[heat],500,478,18,CREAM,2,344)
	for i in profile.HEATS.size():
		var r := Rect2(72+i*87,501,82,62)
		actions.append({"rect":Rect2(origin+r.position*zoom,r.size*zoom),"action":"heat"+str(i)})
		var active:bool = ui.focus==count+i
		var selected:bool = profile.heat==i
		var selected_fill := CREAM if ui.dark else OFF_WHITE
		draw_rect(r,MUSTARD if active else (selected_fill if selected else TRACK))
		if i>highest:
			draw_circle(r.get_center()-Vector2(0,13),14,CREAM)
			picture(LOCK,r.get_center().x,r.position.y+18,19)
		else:
			picture(art("ui/heat-pepper-m1"),r.get_center().x,r.position.y+18,29)
		sign_text(profile.HEATS[i],r.get_center()+Vector2(0,13),17,72,PLUM if active or selected else CREAM)
		if selected: draw_rect(Rect2(r.position.x,r.end.y-5,r.size.x,5),HEALTH)

	_roster_card(profile.HEROES[ui.preview],profile.valid(ui.preview,mask))
	for pair in [["back","Done",Rect2(203,594,313,58)] if ui.section=="lobby" else ["solo","Run as "+profile.HEROES[profile.hero][0],Rect2(203,594,313,58)],["back","Back",Rect2(60,594,130,58)]]:
		var r:Rect2 = pair[2]
		var i := actions.size()
		actions.append({"rect":Rect2(origin+r.position*zoom,r.size*zoom),"action":pair[0]})
		action_button(r,pair[1],ui.focus==i,ui.pressed==i,r.position.x>200)
	if paged:
		plate(Rect2(60,405,456,35),PLUM,PLUM,0)
		sign_text("Page %d / %d"%[1+floori(float(first)/PAGE_SIZE),ceili(float(count)/PAGE_SIZE)],Vector2(288,422),21,210)
		for side in [-1,1]:
			var r := Rect2(246+side*186,404,84,38)
			actions.append({"rect":Rect2(origin+r.position*zoom,r.size*zoom),"action":"prev" if side<0 else "next"})
			action_button(r,"<" if side<0 else ">",false,ui.pressed==actions.size()-1)
	var hint:String = "Selected   •   "+profile.HEROES[profile.hero][0]
	if ui.focus<count:
		hint = "Choose your wizard" if profile.valid(ui.focus,mask) else "Locked   •   "+profile.BADGES[profile.HEROES[ui.focus][2]][0]
	elif heat>highest: hint = "Win the previous heat to unlock this difficulty"
	draw_set_transform(Vector2(0,size.y-47*zoom),0,Vector2.ONE*zoom)
	draw_rect(Rect2(0,0,size.x/zoom,47),PLUM)
	words(hint,40,23,20,CREAM,0,694)
	words("D-PAD  MOVE      A  SELECT      B  BACK" if ui.pad else "↑ ↓ ← →  MOVE      ENTER  SELECT      ESC  BACK",size.x/zoom-40,23,20,MUSTARD,2,490)
	draw_set_transform(Vector2.ZERO,0)

func _roster_card(hero:Array,unlocked:bool):
	plate(Rect2(628,550,574,102),CREAM)
	var growth:String = game.profile.growth_text(ui.preview)
	if unlocked:
		picture(spell(hero[1]),680,603,67)
		var has_perk:bool = hero[3]!=""
		var y := 578 if has_perk else 585
		sign_text("Starting spell",Vector2(730,y),19,151,MUSTARD,0)
		words(Book.SPELLS[hero[1]].title,888,y,21,CREAM,0,295)
		if has_perk: words(hero[3],730,603,17,CREAM,0,455)
		words("Per level   "+growth,730,626 if has_perk else 620,18,MUSTARD,0,455)
	else:
		var badge:Array = game.profile.BADGES[hero[2]]
		var progress = game.profile.value(hero[2])
		picture(spell(hero[1]),676,580,34)
		words(Book.SPELLS[hero[1]].title,704,580,19,CREAM,0,168)
		meter(Rect2(882,572,183,16),float(progress)/badge[2],MINT)
		words("%d / %d"%[progress,badge[2]],1178,580,19,CREAM,2,105)
		words("Per level   "+growth,652,605,18,MUSTARD,0,526)
		words(badge[3],652,629,18,CREAM,0,526)
	plate(Rect2(656,503,518,52),PLUM,RED)
	sign_text(hero[0],Vector2(915,529),35,410)
	if not unlocked:
		draw_circle(Vector2(1141,529),16,CREAM)
		picture(LOCK,1141,529,21)

const COLLECTION_SIZE := 6
const CARD_SIZE := Vector2(578,156)

func _collection_card(at:Vector2,icon:Texture2D,tint:Color,title:String,detail:String,earned:=false):
	var focused:bool = ui.page!="records" and ui.focus==actions.size()
	var rect := Rect2(at,CARD_SIZE)
	plate(rect,MUSTARD if focused or earned else edge,paper)
	if focused: draw_rect(rect.grow(-3),MUSTARD,false,6)
	var art_rect := Rect2(at+Vector2(6,6),Vector2(144,144))
	_prize_art(art_rect,tint)
	picture(icon,at.x+78,at.y+78,123)
	draw_rect(Rect2(at+Vector2(150,6),Vector2(3,144)),PLUM)
	heading(title,at.x+170,at.y+28,25,298 if earned or ui.page=="grimoire" else 390,ink,0)
	if earned:
		draw_rect(Rect2(at+Vector2(470,13),Vector2(90,30)),MUSTARD)
		sign_text("Earned",at+Vector2(515,28),20,80,PLUM)
	# Long unlock objectives wrap while the action row stays aligned.
	var split := detail.rfind(" ",detail.length()/2)
	if BODY.get_string_size(detail,0,-1,19).x>390 and split>0:
		words(detail.left(split),at.x+170,at.y+59,19,ink,0,390,false)
		words(detail.substr(split+1),at.x+170,at.y+81,19,ink,0,390,false)
	else:
		words(detail,at.x+170,at.y+69,19,ink,0,390,false)
	draw_dashed_line(at+Vector2(169,99),at+Vector2(560,99),edge,2,6)

func _spell_card(at:Vector2,index:int,mask:int,active:int):
	var entry:Dictionary = Book.SPELLS[index]
	var key:String = game.profile.GATES.get(entry.id,"")
	var unlocked:bool = game.profile.earned(key,mask)
	var enabled := bool(active & (1<<index))
	var hue:Color = COLORS[entry.schools[0].to_lower()]
	var detail:String = Book.hint(index)[1] if unlocked else game.profile.BADGES[key][3]
	_collection_card(at,spell(index),hue.lightened(0.32) if unlocked else Color("998da4"),entry.title,detail)
	for k in entry.schools.size():
		school_badge(entry.schools[k],at.x+545-34*(entry.schools.size()-1-k),at.y+29)
	var caption := "  /  ".join(entry.schools).to_upper()
	if not unlocked:
		var badge:Array = game.profile.BADGES[key]
		caption = "%s  ·  %d / %d"%[badge[0],game.profile.value(key),badge[2]]
	words(caption,at.x+170,at.y+126,16,muted,0,238)
	var label := ("Enabled" if enabled else "Disabled") if unlocked else "Locked"
	_button("entry"+str(index),label,Rect2(at+Vector2(417,105),Vector2(144,43)),"",true)
	if enabled:
		var tick := at+Vector2(436,125)
		line([tick+Vector2(-6,0),tick+Vector2(-2,5),tick+Vector2(6,-5)],PLUM if ui.focus==actions.size()-1 else MINT,3)
	elif not unlocked:
		var lock := at+Vector2(436,125)
		draw_circle(lock,10,CREAM)
		picture(LOCK,lock.x,lock.y,14)

func _badge_card(at:Vector2,key:String,mask:int):
	var badge:Array = game.profile.BADGES[key]
	var count := mini(game.profile.value(key),badge[2])
	var earned:bool = game.profile.earned(key,mask)
	_collection_card(at,art("badges/"+key.to_snake_case()),MUSTARD if earned else Color("ab9dc9"),badge[0],badge[3],earned)
	meter(Rect2(at+Vector2(168,116),Vector2(250,21)),float(count)/badge[2],MINT if earned else MUSTARD)
	words("%d / %d"%[count,badge[2]],at.x+558,at.y+126,18,ink,2,133)

func _power_card(at:Vector2,index:int,rank:int,tokens:int):
	var prize:Array = game.profile.PRIZES[index]
	var price:int = prize[1]*(rank+1)
	_collection_card(at,art(prize_icon(prize[0])),MINT if rank==5 else PRIZE_COLORS[0],prize[0],prize[2])
	words("RANK  %d / 5"%rank,at.x+170,at.y+126,16,muted)
	for k in 5:
		var pip := Rect2(at+Vector2(270+k*27,117),Vector2(23,19))
		draw_rect(pip,PLUM)
		draw_rect(pip.grow(-2),MUSTARD if k<rank else TRACK)
	var label := "Max rank" if rank==5 else "Buy  %d"%price
	_button("entry"+str(index),label,Rect2(at+Vector2(417,105),Vector2(144,43)),"",true,rank<5 and tokens>=price)

func _collection():
	var profile = game.profile
	var mask:int = profile.earned_mask()
	var prizes:bool = ui.page=="counter"
	var spells:bool = ui.page=="grimoire"
	var keys:Array = profile.BADGES.keys()
	keys.erase("Meat")
	var start := keys.find("FirstBlood")
	keys = keys.slice(start)+keys.slice(0,start)
	var total:int = profile.PRIZES.size() if prizes else (Book.SPELLS.size() if spells else keys.size())
	var active:int = profile.available() if spells else 0
	var ranks:PackedByteArray = profile.ranks() if prizes else PackedByteArray()
	var tokens:int = profile.totals.get("tokens",0)
	ui.pages = ceili(float(total)/COLLECTION_SIZE)
	var o := c-Vector2(590,361)
	_marquee("Power Ups" if prizes else "Grimoire",c-Vector2(0,333))
	_button("back","< Back",Rect2(o,Vector2(142,52)))
	plate(Rect2(o+Vector2(919,0),Vector2(260,52)),MUSTARD)
	if prizes:
		picture(art("ui/power-up-token"),o.x+949,o.y+26,43)
		centered("%d tokens"%tokens,o.x+1071,o.y+26,23,CREAM,192)
		centered("Exchange tokens for permanent upgrades.",c.x,o.y+95,22,CREAM,620,5)
	else:
		_button("grimoire","Spells",Rect2(c.x-210,o.y+70,198,48),"",true,spells)
		_button("records","Badges",Rect2(c.x+12,o.y+70,198,48),"",true,not spells)
		var summary := "%d of %d active"%[profile.count(active),total] if spells else "%d of %d earned"%[keys.filter(func(k): return profile.earned(k,mask)).size(),total]
		centered(summary,o.x+1049,o.y+26,21,CREAM,240)
		if spells:
			_button("enable","Enable all",Rect2(o.x+919,o.y+70,126,48),"",true)
			_button("minimum","Keep 12",Rect2(o.x+1055,o.y+70,124,48),"",true)
	var first:int = ui.leaf*COLLECTION_SIZE
	var count := mini(COLLECTION_SIZE,total-first)
	var top := 140+(3-ceili(count/2.0))*87
	for j in count:
		var i := first+j
		var single := j%2==0 and j==count-1
		var at := o+Vector2(301 if single else (j%2)*602,top+floori(j/2.0)*174)
		if prizes: _power_card(at,i,ranks[i],tokens)
		elif spells: _spell_card(at,i,mask,active)
		else: _badge_card(at,keys[i],mask)
	_button("prev","Previous",Rect2(c.x-304,o.y+667,188,50),"",true)
	plate(Rect2(c.x-91,o.y+667,182,50),CREAM)
	centered("Page %d / %d"%[ui.leaf+1,ui.pages],c.x,o.y+692,20,CREAM,160)
	_button("next","Next",Rect2(c.x+116,o.y+667,188,50),"",true)
