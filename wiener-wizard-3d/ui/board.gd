extends "res://ui/ink.gd"

const Build = preload("res://combat/build.gd")
const Book = preload("res://combat/spellbook.gd")
var ui
var game
var actions := []
var t := 0.0
var c: Vector2
var last_hp := 0.0
var hurt := 0.0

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
const PRIZE_ART = ["spells/stone_shot","items/iron_skin","items/lucky_charm","items/troll_salve","badges/first_blood","perks/fire_resistance","items/swift_boots","items/scavenger","items/coolant","items/lucky_charm","items/scavenger","perks/interest","items/reclaimer","items/reclaimer","items/troll_salve","items/scavenger","spells/busted_keg","items/iron_skin","items/troll_salve"]

func spell(id:int) -> Texture2D:
	return art("spells/"+Book.SPELLS[id].id)

func layout_overlay():
	actions.clear()
	c = size/2
	if ui.page=="upgrade" and game.choices and game.get("waiting_level") != true:
		var count:int = game.choices.size()
		var width:float = minf(300.0, 920.0 / maxi(1, count))
		var total_w:float = count * width
		var start_x:float = c.x - 142.0 - total_w * 0.5
		for i in count:
			actions.append({"rect":Rect2(start_x + i * width, c.y - 280, width - 12, 536),"action":"pick"+str(i)})
	elif ui.page=="pause":
		var x := c.x-590
		for pair in [["resume","Resume"],["guide","How to play"],["leave","Exit to menu"]]:
			actions.append({"rect":Rect2(x,c.y+98+actions.size()*65,300,53),"action":pair[0],"label":pair[1]})
		if game.steam.active:
			for id in ["copy","invite"]:
				actions.append({"rect":Rect2(x,c.y+294,144,48),"action":id,"label":"Copy code" if id=="copy" else "Invite"})
				x += 156
		var held = game.players[game.me].build.held
		for i in held.size():
			if Build.aimable(held[i]):
				actions.append({"rect":_aim_rect(c+Vector2(-188,-306),i,122),"action":"shop_aim_"+str(i)})

func _aim_rect(o:Vector2,i:int,pitch:int) -> Rect2:
	return Rect2(o.x-1+81*(i%3),o.y+132+pitch*floori(i/3.0),76,32)

func action_at(point:Vector2) -> int:
	for i in actions.size():
		if actions[i].rect.has_point(point): return i
	return -1

func _draw():
	c = size/2
	if ui.page not in ["upgrade","pause"]: actions.clear()
	if ui.page!="playing": draw_rect(Rect2(Vector2.ZERO,size),background)
	match ui.page:
		"menu": _title()
		"roster": _roster()
		"grimoire","records","counter": _collection()
		"settings": _settings()
		"playing": _hud()
		"shop","upgrade": _counter()
		"pause": _pause()
		"defeat","victory": _result()
		"guide": _guide()
		_: _dialog()
	if ui.lifetime>0:
		var y := 170.0 if ui.page=="playing" else size.y-26
		var width := minf(800,44+BODY.get_string_size(ui.toast,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x)
		box(Rect2(c.x-width/2,y-22,width,44),NIGHT)
		centered(ui.toast,c.x,y,20,WHITE,width-25)

func surface(r:Rect2,index:int,primary:=false,selected:=false,raised:=false):
	var fill = accent if primary else paper
	if ui.pressed==index: fill = fill.darkened(0.09)
	var active = ui.focus==index or selected
	box(r,fill,10,3 if active else 1,(ink if primary else accent) if active else (fill if primary else edge),raised)

func _button(id:String,label:String,r:Rect2,_symbol:="",mini:=false,primary:=false):
	actions.append({"rect":r,"action":id})
	_paint(actions.size()-1,label,primary,mini)

func _paint(i:int,label:String,primary:=false,mini:=false):
	var r:Rect2 = actions[i].rect
	surface(r,i,primary)
	heading(label,r.get_center().x,r.get_center().y,19 if mini else 23,r.size.x-22,WHITE if primary else ink)

const PORTRAITS = preload("res://ui/dogs.png")

func _portrait(x:float,y:float,height:float,index:int=game.profile.hero,unlocked:=true):
	var dims := Vector2(120,136)*height/136
	var tint := Color.WHITE if unlocked else Color(0,0,0,0.47)
	draw_texture_rect_region(PORTRAITS,Rect2(Vector2(x,y)-dims/2,dims),Rect2(index*120,0,120,136),tint)

func _title():
	var w := minf(size.x-72,1510)
	var x := c.x-w/2
	var y := c.y-354
	var mid := x+w*0.226
	heading("Wiener Wizard",x,y+44,80,w*0.48,ink,0)
	var hero = game.profile.HEROES[game.profile.hero]
	_portrait(mid,y+298,394)
	heading(hero[0],mid,y+524,38,410)
	centered(Book.SPELLS[hero[1]].title,mid,y+566,21)
	_button("solo","Quick Play",Rect2(mid-122,y+594,244,62),"",false,true)
	var top := y+104
	for entry in [["roster","Start Run","",""],["grimoire","Grimoire","Spells and badges","home-grimoire"],["counter","Power Ups","Unlock permanent upgrades","home-prize"],["settings","Settings","Display and controls","home-settings"]]:
		var primary:bool = entry[0]=="roster"
		var r := Rect2(c.x,top,w/2,138 if primary else 118)
		actions.append({"rect":r,"action":entry[0]})
		surface(r,actions.size()-1,primary,false,true)
		var center := r.get_center().y
		var color := WHITE if primary else ink
		if primary:
			draw_colored_polygon(PackedVector2Array([Vector2(c.x+60,center-32),Vector2(c.x+60,center+32),Vector2(c.x+112,center)]),color)
		else:
			picture(art("ui/"+entry[3]),c.x+82,center,84)
			words(entry[2],c.x+155,center+22,22,ink,0,r.size.x-224,false)
		heading(entry[1],c.x+155,center if primary else center-22,64 if primary else 36,r.size.x-224,color,0)
		line([Vector2(r.end.x-49,center-13),Vector2(r.end.x-36,center),Vector2(r.end.x-49,center+13)],color,5)
		top = r.end.y+18
	for i in 3:
		_button(["host","join","quit"][i],["Host co-op","Join co-op","Exit game"][i],Rect2(c.x+w/2-526+i*180,y+670,166,44),"",true)

func _panel(width:float,height:float,title:String) -> Vector2:
	var r := Rect2(c-Vector2(width,height)/2,Vector2(width,height))
	box(r,paper,10,0,edge,true)
	heading(title,c.x,r.position.y+61,43,width-120)
	return r.position

func _note(s:String,y:float,width:=510.0,col:=ink):
	words(s,c.x,y,21,col,1,width,false)

func _settings():
	var o := _panel(920,590,"Settings")
	heading("Display",o.x+44,o.y+132,26,360,ink,0)
	for pair in [["dark","Dark mode",ui.dark],["fullscreen","Fullscreen",get_window().mode==Window.MODE_FULLSCREEN],["vsync","VSync",DisplayServer.window_get_vsync_mode()!=DisplayServer.VSYNC_DISABLED]]:
		var y = o.y+166+actions.size()*76
		words(pair[1],o.x+44,y+26,23)
		_button(pair[0],"On" if pair[2] else "Off",Rect2(o.x+686,y,186,52),"",true,pair[2])
	_button("guide","Controls and how to play",Rect2(c.x-300,o.y+414,600,56))
	_button("back","< Back",Rect2(c.x-128,o.y+498,256,54))

func _dialog():
	var x := c.x-205
	match ui.page:
		"host":
			var p := _panel(640,564,"Host co-op")
			_note("Invite up to three friends with a Steam code.",p.y+124)
			_button("steam","Create Steam lobby",Rect2(x,p.y+163,410,58),"host")
			_button("host_password","Edit Steam password" if ui.host_password else "Set password (optional)",Rect2(x,p.y+240,410,52))
			_note("LAN   •   "+ui.lan if ui.lan else "Local network   •   UDP 28462",p.y+340,510,teal)
			_button("start","Host on LAN",Rect2(x,p.y+372,410,56),"host")
			_button("back","Back",Rect2(x,p.y+448,410,56),"back")
		"join","password","host_password":
			var editing:bool = ui.page=="host_password"
			var p := _panel(680,690 if ui.keypad else 410,"Steam password" if ui.address.secret else "Join co-op")
			var hint := "Leave blank to allow anyone with the code." if editing else "Enter the password from your host."
			_note(hint if ui.address.secret else "Steam join code or LAN address",p.y+120)
			var r := Rect2(x-56,p.y+153,522,54)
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
				_button("paste","Paste",Rect2(x+222,p.y+237,90,53),"",true)
		"connecting":
			_panel(560,290,"Connecting"+".".repeat(int(t*3)%4))
			_note("Starting the Steam host" if game.host else "Waiting for the host",c.y-7)
			_button("leave","Cancel",Rect2(x,c.y+44,410,55),"back")
		"lobby":
			var p := _panel(660,493,"Steam co-op")
			_note("Wizards ready   •   %d / 4"%game.lobby_count,p.y+125)
			centered(game.steam.code,c.x,p.y+187,40,teal,540)
			_button("copy","Copy code",Rect2(x-30,p.y+238,221,54))
			_button("invite","Invite friends",Rect2(x+223,p.y+238,221,54))
			if game.host:
				_button("launch","Start run",Rect2(x,p.y+320,410,55),"solo")
			else:
				_note("Waiting for the host to start",p.y+346)
			_button("leave","Leave lobby",Rect2(x,p.y+391,410,55),"back")
		"quit":
			_panel(560,296,"Leave the fair?")
			_button("back","Stay",Rect2(x,c.y-30,410,54),"back")
			_button("exit","Quit game",Rect2(x,c.y+43,410,54),"quit")

func _guide():
	var p := _panel(1110,682,"How to play")
	_note("Zoom the fairground for Prize Chests, Shrines & Sizzle Presses. Ring the Last Call Bell to summon The Cook!",p.y+115,1010)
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
	_note("Spells cast themselves. Set up to two to aimed in the shop or pause menu. Matching spells merge.",p.y+574,990,teal)
	_button("back","Back",Rect2(c.x-134,p.y+606,268,47),"back")

func _clock() -> String:
	return "%02d:%02d" % [floori(game.elapsed/60),int(game.elapsed)%60]

func _meter(r: Rect2,ratio: float,col: Color):
	box(r,edge,6)
	var fill := r.grow(-2)
	fill.size.x *= clampf(ratio,0,1)
	if fill.size.x>1: box(fill,col,5)

func _marker(cam:Camera3D,point:Vector3,label:String,col:Color):
	var local := cam.to_local(point)
	var dest := cam.unproject_position(point)/scale
	var edge := Vector2(c.x-52,c.y-160)
	if local.z>=0 or not Rect2(c-edge,edge*2).has_point(dest):
		var dir := Vector2(local.x,-local.y) if local.z<0 else Vector2(local.x,local.z+1)
		dir = dir.normalized()
		dest = c+dir/maxf(0.001,maxf(absf(dir.x)/edge.x,absf(dir.y)/edge.y))
		var tip := dest+dir*31
		line([tip-dir*10+dir.orthogonal()*7,tip,tip-dir*10-dir.orthogonal()*7],NIGHT,8)
		line([tip-dir*10+dir.orthogonal()*7,tip,tip-dir*10-dir.orthogonal()*7],col,4)
	box(Rect2(dest-Vector2(22,14),Vector2(44,28)),NIGHT,14)
	centered(label,dest.x,dest.y,16,col,41)

func _hud():
	var p = game.players[game.me]
	var director = game.combat
	var has_prizes = "prizes" in game and game.prizes != null
	if ui.page=="playing" and p is CharacterBody3D and p.camera:
		for id in game.order:
			if id==game.me: continue
			var ally = game.players[id]
			var index:int = game.slot(id)
			_marker(p.camera,ally.position+Vector3.UP*3.3,"+" if ally.hp<=0 else "P%d"%(index+1),Color("ff7272") if ally.hp<=0 else game.colors[index])
		if has_prizes:
			var nearest = null
			var distance := INF
			var boss_bell = null
			var st_list:Array = game.park.grounds.stations
			for i in mini(game.prizes.nodes.size(), st_list.size()):
				var node = game.prizes.nodes[i]
				if not node.visible: continue
				var st:Dictionary = st_list[i]
				if st.kind == game.park.Grounds.STATION_BOSS_BELL:
					boss_bell = node
					continue
				if st.kind in [game.park.Grounds.STATION_RELIC, game.park.Grounds.STATION_CHEST]:
					var d = node.position.distance_squared_to(p.position)
					if d < distance:
						distance = d
						nearest = node
			if nearest: _marker(p.camera,nearest.position+Vector3.UP*2.4,"Loot",Color("55d7b5"))
			if boss_bell and not director.enemies.has(director.boss_id):
				_marker(p.camera,boss_bell.position+Vector3.UP*5.8,"Bell",Color("ffc243"))
		if director.enemies.has(director.boss_id):
			_marker(p.camera,director.enemies[director.boss_id].pos+Vector3.UP*6.4,"!",Color("ffce6e"))
	if last_hp>p.hp: hurt = t+0.32
	last_hp = p.hp
	if hurt>t:
		draw_rect(Rect2(Vector2.ZERO,size),Color(1,0.08,0.16,(hurt-t)*0.4))
	box(Rect2(26,18,196,62),paper)
	centered("%05d"%director.kills,73,40,18,ink,76)
	draw_line(Vector2(123,29),Vector2(123,51),ink,2)
	centered("LV %02d"%p.level,171,40,17)
	_meter(Rect2(44,57,160,11),float(p.xp)/game.need(p.level,p),accent)
	var last_call:bool = director.get("last_call") == true
	box(Rect2(c.x-136,18,272,44),Color("ffdfa2") if last_call else paper)
	if last_call:
		heading("LAST CALL!",c.x-42,40,17,150,accent)
		centered(_clock(),c.x+82,40,18,NIGHT)
	else:
		var remain := maxf(0.0, 720.0 - game.elapsed)
		heading("Rush %02d"%director.wave if not game.endless else "Overtime %d"%director.wave,c.x-42,40,17,156)
		centered("%02d:%02d"%[floori(remain/60.0), int(remain)%60],c.x+82,40,18)
	box(Rect2(size.x-212,18,126,44),paper)
	picture(TICKET,size.x-190,40,28)
	centered(str(p.build.tickets),size.x-132,40,19,ink,78)
	box(Rect2(size.x-76,18,48,44),accent)
	for x in [size.x-58,size.x-46]: draw_line(Vector2(x,30),Vector2(x,50),WHITE,4)
	if director.boss_name:
		box(Rect2(c.x-210,74,420,54),paper)
		heading(director.boss_name,c.x,91,20,390)
		_meter(Rect2(c.x-194,106,388,13),director.boss_ratio,accent)
	elif has_prizes and game.prizes.boss_countdown > 0.0:
		box(Rect2(c.x-210,74,420,44),Color("ffdfa2"))
		heading("THE COOK ARRIVES IN %d..." % ceili(game.prizes.boss_countdown),c.x,96,20,390,NIGHT)
	var y := 104
	for id in game.order:
		if id==game.me: continue
		var ally = game.players[id]
		box(Rect2(26,y-14,185,30),NIGHT)
		words("P%d"%(game.slot(id)+1),36,y,15,game.colors[game.slot(id)])
		_meter(Rect2(70,y-6,128,14),ally.hp/ally.max_hp if ally.hp>0 else ally.revive,Color("55d7b5") if ally.hp>0 else accent)
		y += 36
	if p.hp<=0:
		centered("Down! A teammate can revive you.",c.x,c.y+100,22,WHITE,470,5)
		_meter(Rect2(c.x-190,c.y+125,380,15),p.revive,teal)
	elif has_prizes and p is CharacterBody3D:
		var prompt:Dictionary = game.prizes.nearby_prompt(p.position)
		if not prompt.is_empty():
			var pw := minf(620.0, 56.0 + BODY.get_string_size(prompt.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x)
			var py := size.y - 134.0
			box(Rect2(c.x - pw * 0.5, py - 22, pw, 44 if not prompt.has("ratio") else 56), NIGHT, 10, 2, prompt.color)
			centered(prompt.text, c.x, py, 19, WHITE if prompt.get("affordable", true) else Color("ff8791"), pw - 24)
			if prompt.has("ratio") and prompt.ratio > 0.0:
				_meter(Rect2(c.x - pw * 0.42, py + 16, pw * 0.84, 10), prompt.ratio, prompt.color)
	for i in p.build.held.size():
		var spot := Vector2(48+(i%3)*48,size.y-78-48*floori(i/3.0))
		_slot(p.build.held[i],spot.x,spot.y,38)
		var hand:int = p.build.aimed.find(i)
		if hand>=0:
			box(Rect2(spot-Vector2(23,23),Vector2(24 if ui.pad else 18,18)),accent,5)
			centered(_hand(hand),spot.x-(11 if ui.pad else 14),spot.y-14,13,WHITE,22)
	if p.hp>0 and p.build.aimed.any(func(i): return i>=0): _reticle()
	words("HUNGRIES  %02d"%director.enemy_count,26,size.y-32,18,Color("ff8791"),0,200,true,4)
	centered("%d / %d"%[ceili(p.hp),ceili(p.max_hp)],c.x,size.y-48,16,WHITE,230,4)
	var ail = p.get("ail")
	if ail:
		var tags := []
		for i in AILMENTS.size():
			if ail&(1<<i): tags.append(AILMENTS[i])
		var left:float = c.x-(tags.size()-1)*52
		for i in tags.size():
			box(Rect2(left+i*104-48,size.y-92,96,26),tags[i][1],8)
			centered(tags[i][0],left+i*104,size.y-79,14,NIGHT,88)
	_meter(Rect2(c.x-160,size.y-32,320,18),p.hp/p.max_hp,Color("55d7b5"))
	if p is CharacterBody3D:
		centered("DASH    %d m/s"%roundi(Vector2(p.velocity.x,p.velocity.z).length()),size.x-106,size.y-46,15,WHITE,160,4)
		_meter(Rect2(size.x-180,size.y-30,148,12),1-p.dash_cooldown/0.85,Color("55d7b5"))
	var cd := float(game.get("resume_countdown") if game.get("resume_countdown") != null else 0.0)
	if cd > 0.0:
		box(Rect2(c.x - 160, c.y - 84, 320, 168), NIGHT, 14, 3, Color("ffc243"))
		heading("RESUMING IN", c.x, c.y - 42, 22, 280, WHITE)
		heading(str(ceili(cd)), c.x, c.y + 24, 72, 200, Color("ffc243"))

const AILMENTS = [["BURNING",Color("ff8a3c")],["SOAKED",Color("7fe3ff")],["GREASY",Color("ffc64d")],["SHOCKED",Color("fff56b")],["ON ICE",Color("d8f7ff")],["CORRODED",Color("b9f04a")]]

func _hand(hand:int) -> String:
	return (["RT","RB"] if ui.pad else ["L","R"])[hand]

func _reticle():
	for pair in [[NIGHT,6.0],[WHITE,2.5]]:
		for dir in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
			draw_line(c+dir*8,c+dir*17,pair[0],pair[1],true)
		draw_circle(c,pair[1]*0.8,pair[0],true,-1,true)

func _slot(slot:Vector2i,x:float,y:float,d:float):
	box(Rect2(x-d/2,y-d/2,d,d),paper,7,1,accent if slot.y==5 else edge)
	var pair = Build.components(slot)
	for i in pair.size():
		var offset = 0 if pair.size()==1 else (i-0.5)*d*0.35
		picture(spell(pair[i]),x+offset,y+offset,d*(0.82 if pair.size()==1 else 0.59))
	var badge = Vector2(x+d*0.39,y+d*0.39)
	draw_circle(badge,d*0.23,edge,true,-1,true)
	draw_circle(badge,d*0.20,paper,true,-1,true)
	centered("M" if slot.x<0 else str(slot.y),badge.x,badge.y,int(d*0.30))

func _inventory(o:Vector2,kit,sell:bool,aim:=false):
	var pitch := 148 if sell else (122 if aim else 84)
	heading("Loadout",o.x,o.y,29,240,ink,0)
	words("SPELLS  %d / 6"%kit.held.size(),o.x,o.y+35,14,muted)
	for i in kit.held.size():
		var x = o.x+37+81*(i%3)
		var y = o.y+94+pitch*floori(i/3.0)
		_slot(kit.held[i],x,y,66)
		if sell and kit.sales[i]>0:
			_button("shop_sell_"+str(i),"Sell (%d)"%kit.sales[i],Rect2(x-38,y+74,76,36),"",true)
		if aim and not Build.aimable(kit.held[i]):
			var note := _aim_rect(o,i,pitch).get_center()
			heading("Auto",note.x,note.y,16,60,muted)
		elif aim:
			var hand:int = kit.aimed.find(i)
			var label := "Aim "+_hand(hand) if hand>=0 else "Auto"
			if sell: _button("shop_aim_"+str(i),label,_aim_rect(o,i,pitch),"",true,hand>=0)
			else: # The overlay already registered these buttons.
				for j in actions.size():
					if actions[j].action=="shop_aim_"+str(i): _paint(j,label,hand>=0,true)
	var top = o.y+(370 if sell else (322 if aim else 265))
	heading("Items",o.x,top,23,240,ink,0)
	if not kit.loot: words("NO ITEMS YET",o.x,top+32,14,muted)
	var counts = {}
	for item in kit.loot: counts[item] = counts.get(item,0)+1
	var j = 0
	for item in counts:
		var x = o.x+21+j%5*48
		var y = top+48+floori(j/5.0)*46
		picture(art("items/"+ITEM_ART[item]),x,y,38)
		if counts[item]>1: centered(str(counts[item]),x+15,y+13,14,WHITE,26,3)
		j += 1

func _sets(o:Vector2,kit):
	var depth = Build.schools(kit.held)
	var i = 0
	for school in depth:
		if depth[school]<2: continue
		words("%s set  ×%d"%[school,depth[school]],o.x,o.y+i*23,17,teal)
		i += 1

func _copy(s:String,x:float,y:float,width:int):
	var rows := [""]
	for word in s.split(" "):
		var next = (rows[-1]+" "+word).strip_edges()
		if BODY.get_string_size(next,0,-1,20).x>width: rows.append(word)
		else: rows[-1] = next
	for i in rows.size(): words(rows[i],x,y+25*(i-(rows.size()-1)*0.5),20,ink,1,width,false)

const RARITY = ["Standard","Deluxe","Premium","Signature"]
func _counter():
	if game.get("waiting_level") == true:
		_panel(640,290,"Ready!")
		var secs := ceili(float(game.get("level_timer") if game.get("level_timer") != null else 0.0))
		_note("Waiting for the other wizards (%ds)" % secs if secs > 0 else "Waiting for the other wizards", c.y)
		return
	var kit = game.players[game.me].build
	var o = c-Vector2(616,358)
	box(Rect2(o,Vector2(946,620)),paper,10,0,edge,true)
	box(Rect2(o+Vector2(962,0),Vector2(270,716)),paper,10,0,edge,true)
	heading("Rush %02d"%game.combat.wave,o.x+116,o.y+38,22,184)
	heading("Level Up!",o.x+473,o.y+37,34,400)
	var lt := float(game.get("level_timer") if game.get("level_timer") != null else 0.0)
	if lt > 0.0:
		centered("%ds" % ceili(lt), o.x + 870, o.y + 38, 22, accent if lt < 5.0 else teal, 90)
	var count:int = game.choices.size()
	for i in count:
		var r:Rect2 = actions[i].rect if i < actions.size() else Rect2(o.x+14+i*304,o.y+78,292,536)
		var x = r.get_center().x
		var y = r.position.y
		var data:Dictionary = game.choices[i]
		box(r,paper,10,2,accent if ui.focus==i else edge)
		var ckind:String = data.get("kind", "stat")
		var name_text:String = data.title
		var detail:String = data.description
		var rarity:int = clampi(int(data.get("rarity", 0)), 0, 3)
		var badge_text:String = "%d  ·  TOME" % (i + 1)
		if ckind == "fusion":
			badge_text = "%d  ·  MASTER FUSION" % (i + 1)
			var pair = Build.RECIPES[data.recipe].slice(1)
			for k in 2:
				picture(spell(pair[k]), x + (k - 0.5) * 64, y + 113, 86)
		elif ckind == "spell":
			var code:int = data.code
			for k in Book.SPELLS[code].schools.size():
				school_badge(Book.SPELLS[code].schools[k], x - r.size.x * 0.36 + k * 33, y + 29)
			badge_text = ("%d  ·  TIER %d" % [i + 1, data.tier]) if data.get("upgrade", false) else ("%d  ·  NEW SPELL" % (i + 1))
			picture(spell(code), x, y + 113, 126)
		else:
			picture(art("perks/"+data.key.to_snake_case()), x, y + 113, 126)
		centered(badge_text, x, y + 32, 15, muted)
		heading(name_text, x, y + 210, 23, r.size.x - 24)
		_copy(detail, x, y + 308, int(r.size.x - 28))
		box(Rect2(x-76,y+424,152,32),[background,Color("dcecb8"),Color("cce5eb"),Color("ffdfa2")][rarity])
		heading(RARITY[rarity],x,y+440,15,136,NIGHT if rarity else muted)
		var take = Rect2(x-98,y+467,196,57)
		surface(take,i,true)
		heading("Take" if ui.choice_lock <= 0.0 else "...",x,y+496,22,160,WHITE)
	_inventory(o+Vector2(978,35),kit,false,false)
	if kit.loot.size()<=10: _sets(o+Vector2(978,545),kit)
	box(Rect2(o.x,o.y+635,946,81),paper)
	heading("Tickets",o.x+86,o.y+675,23,132)
	centered(str(kit.tickets),o.x+206,o.y+675,36,accent,113)
	words("Click a card or press 1 – %d  ·  Momentum preserved on resume" % maxi(1, count), o.x + 280, o.y + 675, 18, muted, 0, 640)

func _pause():
	var o := c-Vector2(590,340)
	var p = game.players[game.me]
	heading("Paused" if game.kind=="solo" else "Team Paused",o.x+150,o.y+34,34,310)
	centered("HP   %d / %d  ·  3s countdown on resume"%[ceili(p.hp),ceili(p.max_hp)],o.x+150,o.y+80,15)
	_portrait(o.x+150,o.y+236,277)
	heading(game.profile.HEROES[game.profile.hero][0],o.x+150,o.y+396,28,285)
	for i in actions.size():
		if actions[i].has("label"): _paint(i,actions[i].label,i==0)
	_inventory(o+Vector2(402,34),p.build,false,true)
	heading("Run stats",o.x+836,o.y+34,30,280)
	var rows = [["Rush",game.combat.wave],["Time",_clock()],["Hungries killed",game.combat.kills],["Level",p.level],["Tickets",p.build.tickets]]
	if game.steam.active: rows.append(["Code",game.steam.code])
	elif game.kind=="host": rows.append(["LAN",ui.lan])
	for stat in p.build.stats: rows.append([stat.capitalize(),"+%d"%p.build.stats[stat]])
	for i in rows.size():
		var y = o.y+94+i*minf(46,570.0/rows.size())
		words(rows[i][0],o.x+755,y,17,ink,0,220)
		words(str(rows[i][1]),o.x+1170,y,17,teal,2,180)
	for dx in [346,716]: draw_line(o+Vector2(dx,0),o+Vector2(dx,680),edge,2)

func _result():
	var won = ui.page=="victory"
	var p = game.players[game.me]
	var o := c-Vector2(580,335)
	_portrait(o.x+184,o.y+245,440)
	heading(game.profile.HEROES[game.profile.hero][0],o.x+184,o.y+505,30,300)
	box(Rect2(o.x+401,o.y,756,145),paper)
	heading("Run complete" if won else "Game over",o.x+780,o.y+54,48,680)
	_note_result(o+Vector2(780,111))
	box(Rect2(o.x+401,o.y+160,756,407),paper)
	_inventory(o+Vector2(436,195),p.build,false)
	var y := o.y+228
	for pair in [["Kills",game.combat.kills],["Level",p.level],["Tickets",p.build.tickets],["Tokens gained",game.profile.payout],["Total tokens",game.profile.totals.get("tokens",0)]]:
		words(pair[0],o.x+785,y,22)
		words(str(pair[1]),o.x+1110,y,22,teal,2)
		y += 61
	if game.host:
		_button("endless" if won else "again","Play endless" if won else "Run again",Rect2(c.x-580,c.y+270,370,62),"",false,true)
	_button("leave","Return to menu",Rect2(c.x-185,c.y+270,370,62))
	_button("exit","Exit game",Rect2(c.x+210,c.y+270,370,62))

func _note_result(at:Vector2):
	centered("Wave %d    ·    %s    ·    %s"%[game.combat.wave,_clock(),game.profile.HEATS[game.heat]],at.x,at.y,21)

func _roster():
	var profile = game.profile
	var mask = profile.earned_mask()
	var o := c-Vector2(590,345)
	heading("Choose your wiener",c.x,o.y+32,40,750)
	for i in profile.HEROES.size():
		var r := Rect2(o.x+i%3*218+(109 if i>=3 else 0),o.y+78+floori(i/3.0)*307,205,293)
		var mid := r.get_center()
		actions.append({"rect":r,"action":"entry"+str(i)})
		surface(r,i,false,i==ui.preview)
		var unlocked = profile.valid(i,mask)
		_portrait(mid.x,mid.y-21,230,i,unlocked)
		if not unlocked:
			box(Rect2(mid-Vector2(20,20),Vector2(40,40)),WHITE)
			picture(LOCK,mid.x,mid.y,24)
		heading(profile.HEROES[i][0],mid.x,r.end.y-27,23,190)
	var x = o.x+923
	box(Rect2(x-265,o.y+78,530,600),paper,10,0,edge,true)
	var index = ui.preview
	var hero = profile.HEROES[index]
	var valid = profile.valid(index,mask)
	_portrait(x-130,o.y+240,270,index,valid)
	heading(hero[0],x+109,o.y+138,33,240)
	_copy(hero[3] if valid else profile.BADGES[hero[2]][3],x+109,o.y+225,235)
	heading("Starting spell",x+108,o.y+324,19,235)
	picture(spell(hero[1]),x+12,o.y+368,44)
	centered(Book.SPELLS[hero[1]].title,x+130,o.y+368,17,177)
	heading("How hot?",x-179,o.y+446,23,134)
	centered(profile.MODIFIERS[profile.heat],x+80,o.y+446,16,338)
	for i in 5:
		var r = Rect2(x-245+i*99,o.y+475,93,93)
		actions.append({"rect":r,"action":"heat"+str(i)})
		surface(r,actions.size()-1,false,profile.heat==i)
		picture(art("ui/heat-pepper-m1") if i<=profile.highest() else LOCK,r.get_center().x,r.position.y+31,38)
		heading(profile.HEATS[i],r.get_center().x,r.position.y+70,15,84)
	_button("solo" if valid else "locked","Begin the run" if valid else "Locked",Rect2(x-245,o.y+590,490,67),"",false,valid)
	_button("back","< Back",Rect2(o.x,o.y,144,50))

func _collection():
	var profile = game.profile
	var mask = profile.earned_mask()
	var prizes = ui.page=="counter"
	var spells = ui.page=="grimoire"
	var keys = profile.BADGES.keys()
	keys.erase("Meat")
	keys = keys.slice(keys.find("FirstBlood"))+keys.slice(0,keys.find("FirstBlood"))
	var total = profile.PRIZES.size() if prizes else (Book.SPELLS.size() if spells else keys.size())
	ui.pages = ceili(total/6.0)
	var o := c-Vector2(565,355)
	heading("Power ups" if prizes else "Grimoire",c.x,o.y+30,43,630)
	_button("back","< Back",Rect2(o.x,o.y,140,52))
	if prizes:
		centered("Exchange tokens for permanent upgrades.",c.x,o.y+88,21)
		picture(art("ui/power-up-token"),o.x+902,o.y+40,54)
		centered("%d tokens"%profile.totals.get("tokens",0),o.x+1030,o.y+40,22)
	else:
		_button("grimoire","Spells",Rect2(c.x-210,o.y+71,198,49),"",true,spells)
		_button("records","Badges",Rect2(c.x+12,o.y+71,198,49),"",true,not spells)
		centered("%d of %d active"%[profile.count(profile.available()),total] if spells else "%d of %d earned"%[keys.filter(func(k): return profile.earned(k,mask)).size(),total],o.x+997,o.y+25,18)
		if spells:
			_button("enable","Enable all",Rect2(o.x+841,o.y+71,134,49),"",true)
			_button("minimum","Keep 12",Rect2(o.x+985,o.y+71,134,49),"",true)
	for j in 6:
		var i = ui.leaf*6+j
		if i>=total: break
		var y = o.y+177+j*85
		if not prizes and not spells:
			var key = keys[i]
			var row = profile.BADGES[key]
			var x = o.x+j%2*570
			y = o.y+210+floori(j/2.0)*170
			box(Rect2(x,y-74,557,152),paper)
			picture(art("badges/"+key.to_snake_case()),x+70,y,111)
			heading(row[0],x+139,y-39,24,393,ink,0)
			words(row[3],x+139,y,18,ink,0,400,false)
			var count = mini(profile.value(key),row[2])
			_meter(Rect2(x+139,y+32,239,13),float(count)/row[2],teal)
			centered("%d / %d"%[count,row[2]],x+456,y+38,16,teal,139)
			continue
		box(Rect2(o.x,y-39,1128,78),paper)
		var label:String
		if prizes:
			var prize = profile.PRIZES[i]
			picture(art(PRIZE_ART[i]),o.x+52,y,68)
			heading(prize[0],o.x+105,y-15,22,475,ink,0)
			words(prize[2],o.x+105,y+15,18,ink,0,530,false)
			var rank = profile.ranks()[i]
			for k in 5: draw_circle(Vector2(o.x+680+k*43,y),12,teal if rank>k else muted,rank>k,2,true)
			label = "Max" if rank==5 else "Buy  %d"%(prize[1]*(rank+1))
		else:
			var entry = Book.SPELLS[i]
			var key = profile.GATES.get(entry.id,"")
			var unlocked = profile.earned(key,mask)
			picture(spell(i),o.x+46,y,60)
			heading(entry.title,o.x+92,y-15,22,640,ink,0)
			words(Book.hint(i)[1] if unlocked else profile.objective(key),o.x+92,y+15,17,ink,0,696,false)
			for k in entry.schools.size(): school_badge(entry.schools[k],o.x+823+k*34,y)
			label = ("On" if profile.available() & (1<<i) else "Off") if unlocked else "Locked"
		_button("entry"+str(i),label,Rect2(o.x+910,y-25,191,51),"",true,label=="On")
	_button("prev","Previous",Rect2(c.x-334,o.y+661,192,47),"",true)
	centered("%d / %d"%[ui.leaf+1,ui.pages],c.x,o.y+684,20)
	_button("next","Next",Rect2(c.x+142,o.y+661,192,47),"",true)
