extends "res://ui/ink.gd"

const PORTRAITS = preload("res://ui/dogs.png")
const Book = preload("res://combat/spellbook.gd")
var ui
var game
var actions := []
var t := 0.0
var c: Vector2
var last_hp := 0.0
var hurt := 0.0

const UPGRADE_SIZE := Vector2(1050,403)
const CARD_LIFT := 8.0

func _pause_size() -> Vector2:
	return Vector2(620,520 if game.steam.active else 436)

# A press can arrive between a state change and the next canvas draw.
# Use the same rectangles for input and painting throughout that transition.
func layout_overlay():
	actions.clear()
	if ui.page=="upgrade":
		var p := (size-UPGRADE_SIZE)*0.5
		for i in game.choices.size():
			actions.append({"rect":Rect2(p.x+41+i*327,p.y+161,312,191),"action":"pick"+str(i)})
	elif ui.page=="pause":
		var x := size.x*0.5-205
		var y := (size.y-_pause_size().y)*0.5
		if game.steam.active:
			actions.append({"rect":Rect2(x-30,y+203,221,54),"action":"copy","label":"Copy code","symbol":""})
			actions.append({"rect":Rect2(x+223,y+203,221,54),"action":"invite","label":"Invite friends","symbol":""})
			y += 82
		actions.append({"rect":Rect2(x,y+192,410,52),"action":"resume","label":"Resume","symbol":"solo"})
		actions.append({"rect":Rect2(x,y+260,410,52),"action":"guide","label":"How to play","symbol":"guide"})
		actions.append({"rect":Rect2(x,y+328,410,52),"action":"leave","label":"End session" if game.kind=="host" else "Leave run","symbol":"quit"})

func action_at(point:Vector2) -> int:
	for i in actions.size():
		var r:Rect2 = actions[i].rect
		if ui.page=="upgrade" and ui.focus==i:
			# Keep the bottom edge clickable when hovering lifts the card.
			r = r.grow_side(SIDE_TOP,CARD_LIFT)
		if r.has_point(point): return i
	return -1

func _draw():
	if ui.page not in ["upgrade","pause"]: actions.clear()
	c = size*0.5
	match ui.page:
		"menu": _title()
		"roster","grimoire","records","counter": _collection()
		"playing": _hud()
		"upgrade":
			_hud()
			_upgrades()
		"guide": _guide()
		_: _dialog()
	if ui.lifetime>0:
		var y := 184.0 if ui.page=="playing" else 42.0
		var width := minf(800,44+body.get_string_size(ui.toast,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x)
		y -= pow(maxf(0,1-ui.lifetime*3),2)*240
		box(Rect2(c.x-width/2,y-23,width,46),INK,22,2,GOLD)
		centered(ui.toast,c.x,y,20,PAPER,width-25)

func _button(id: String,label: String,r: Rect2,symbol := "",mini := false):
	actions.append({"rect":r,"action":id})
	_paint_button(actions.size()-1,label,symbol,mini)

func _paint_button(index:int,label:String,symbol:String,mini:=false):
	var r:Rect2 = actions[index].rect
	var active:bool = index==ui.focus
	var pushed:bool = index==ui.pressed
	var depth := 5.0 if not mini else 3.0
	if active and not mini: r = r.grow(2)
	box(Rect2(r.position+Vector2(0,depth),r.size),INK,15)
	if pushed: r.position.y += depth
	box(r,GOLD if active else PAPER,15,3,INK)
	var p := r.get_center()
	if symbol:
		icon(symbol,Vector2(r.position.x+36,p.y),INK)
		draw_line(Vector2(r.position.x+68,p.y-12),Vector2(r.position.x+68,p.y+12),Color("27153538"),2)
		words(label,r.position.x+87,p.y,25,INK,0,r.size.x-145)
		if active:
			var x := r.end.x-34+2*sin(t*6)
			line([Vector2(x-4,p.y-7),Vector2(x+3,p.y),Vector2(x-4,p.y+7)],INK,4)
	else:
		centered(label,p.x,p.y,21 if mini else 24,INK,r.size.x-20)

func _title():
	var x := clampf(c.x-645,62,c.x-520)
	var y := c.y-326
	var fade_end := x+640.0
	draw_polygon(PackedVector2Array([Vector2.ZERO,Vector2(fade_end,0),Vector2(fade_end,size.y),Vector2(0,size.y)]),
		PackedColorArray([Color("24144585"),Color("24144500"),Color("24144500"),Color("24144585")]))
	logo(Vector2(x+13,y+26),t)
	var origin := Vector2(x+50,y+282)
	for row in [["solo","Play solo"],["host","Host co-op"],["join","Join co-op"],["guide","How to play"],["roster","Wizards & badges"],["quit","Quit"]]:
		var offset := 14 if actions.size()==ui.focus else 0
		_button(row[0],row[1],Rect2(origin+Vector2(offset,0),Vector2(406,50)),row[0])
		origin.y += 61
	centered("D-PAD   Navigate       A   Select" if ui.pad else "↑ ↓   Navigate      Enter   Select",x+258,origin.y+20,17,PAPER,460,6)

func _panel(width: float,height: float,title: String) -> Vector2:
	draw_rect(Rect2(Vector2.ZERO,size),Color("1a0f32a8"))
	var r := Rect2(c-Vector2(width,height)*0.5,Vector2(width,height))
	box(Rect2(r.position+Vector2(0,8),r.size),INK,28)
	box(r,PLUM,28,5,INK)
	box(r.grow(-11),Color("312043"),20,2,Color("67416c"))
	centered(title,c.x,r.position.y+61,43,GOLD,width-140,5)
	for d in [-1,1]: sparkle(Vector2(c.x+d*(width/2-57),r.position.y+61),15,MINT)
	return r.position

func _note(s: String,y: float,width := 510.0,col := PAPER):
	words(s,c.x,y,21,col,HORIZONTAL_ALIGNMENT_CENTER,width,false)

func _dialog():
	var x := c.x-205
	match ui.page:
		"host":
			var p := _panel(640,564,"Host co-op")
			_note("Invite up to three friends with a Steam code.",p.y+124)
			_button("steam","Create Steam lobby",Rect2(x,p.y+163,410,58),"host")
			_button("host_password","Edit Steam password" if ui.host_password else "Set password (optional)",Rect2(x,p.y+240,410,52))
			_note("LAN   •   "+ui.lan if ui.lan else "Local network   •   UDP 28462",p.y+340,510,MINT)
			_button("start","Host on LAN",Rect2(x,p.y+372,410,56),"host")
			_button("back","Back",Rect2(x,p.y+448,410,56),"back")
		"join","password","host_password":
			var editing:bool = ui.page=="host_password"
			var p := _panel(680,690 if ui.keypad else 410,"Steam password" if ui.address.secret else "Join co-op")
			var hint := "Leave blank to allow anyone with the code." if editing else "Enter the password from your host."
			_note(hint if ui.address.secret else "Steam join code or LAN address",p.y+120)
			var r := Rect2(x-56,p.y+153,522,54)
			box(r,PAPER,13,4,MINT if ui.address.has_focus() else INK)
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
			centered(game.steam.code,c.x,p.y+187,40,MINT,540,4)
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
		"pause":
			var online:bool = game.steam.active
			var panel := _pause_size()
			var p := _panel(panel.x,panel.y,"Paused" if game.kind=="solo" else "Run in progress")
			_note("Survive for 20 minutes and beat the final boss." if game.kind=="solo" else "Co-op keeps running while this menu is open.",p.y+119)
			if online:
				centered(game.steam.code,c.x,p.y+165,30,MINT,485)
			elif game.kind=="host":
				_note("LAN   "+ui.lan+"   •   UDP 28462" if ui.lan else "Hosting on UDP 28462",p.y+155,490,MINT)
			for i in actions.size():
				_paint_button(i,actions[i].label,actions[i].symbol)
		"victory","defeat":
			var won: bool = ui.page=="victory"
			var p := _panel(640,444,"Well done!" if won else "You’re toast!")
			_note("+%d tokens   ·   %d banked" % [game.profile.payout,game.profile.totals.get("tokens",0)],p.y+121)
			var who = game.players.get(game.me)
			var stats := [["TIME",_clock()],["KILLS",str(game.combat.kills)],["LEVEL",str(who.level if who else 1)]]
			for i in 3:
				var mid := c.x+(i-1)*164
				centered(stats[i][0],mid,p.y+174,17,MINT)
				centered(stats[i][1],mid,p.y+209,31,PAPER,140)
			if game.host:
				_button("endless" if won else "again","Play endless" if won else ("Try again" if game.kind=="solo" else "Host again"),Rect2(x,p.y+263,410,55),"solo")
			elif won:
				_note("The host can continue in endless mode.",p.y+283)
			_button("leave","Main menu",Rect2(x,p.y+337,410,55),"back")

func _guide():
	var p := _panel(1110,682,"How to play")
	_note("Last 20 minutes and defeat the final boss. Collect XP to upgrade your spells.",p.y+115,1010)
	var x := p.x+54
	var y := p.y+179
	words("CONTROLS",x,y,21,MINT)
	words("KEYBOARD",x+200,y,16,GOLD)
	words("PAD",x+388,y,16,GOLD)
	var binds := [
		["Move","WASD","Left stick"],["Aim","Mouse","Right stick"],["Jump twice","Space","A"],
		["Dash","Shift","B"],["Slide","Ctrl / C","LT"],["Cast • hold","Left click","RT"],
		["Switch spell","Q / E or wheel","LB / RB"],["Spell page","Tab / Shift+Tab","Y / X"],["Pick spell","1 – 6","—"],["Pause","Esc","Start"]]
	for bind in binds:
		y += 35
		words(bind[0],x,y,19,PAPER)
		words(bind[1],x+200,y,19,PAPER,0,170,false)
		words(bind[2],x+388,y,19,PAPER,0,120,false)
	draw_line(p+Vector2(569,163),p+Vector2(569,547),Color("654871"),2)
	x = p.x+609
	y = p.y+179
	words("SPELL COMBOS",x,y,21,MINT)
	var recipes := [
		[1,0,"Fryer Grease  +  Chili Blast","Ignite grease for a fiery explosion."],
		[2,3,"Hotdog Water  +  Shock Mustard","Each soaked target takes 3× lightning damage."],
		[4,0,"Snow Cone  +  Chili Blast","Freeze the crowd and shatter it."],
		[5,-1,"Expired Kraut","Leave a cloud of poisonous gas."]]
	for recipe in recipes:
		y += 84
		for i in 2:
			var index: int = recipe[i]
			if index<0: continue
			var pos := Vector2(x+i*42+17,y-10)
			draw_circle(pos,19,PALETTE[index],true,-1,true)
			glyph(index,pos,0.74)
		words(recipe[2],x+89,y-24,19,GOLD,0,360)
		words(recipe[3],x+89,y+4,18,PAPER,0,360,false)
	_note("AUTO spells fire on their own. Stay near a fallen wizard to revive them.",p.y+574,990,MINT)
	_button("back","Back",Rect2(c.x-134,p.y+606,268,47),"back")

func _upgrades():
	var p := _panel(UPGRADE_SIZE.x,UPGRADE_SIZE.y,"Level up!")
	_note("Pick one upgrade",p.y+115)
	for i in game.choices.size():
		var data = game.choices[i]
		var r:Rect2 = actions[i].rect
		var selected: bool = ui.focus==i
		if selected and ui.pressed!=i: r.position.y -= CARD_LIFT
		box(Rect2(r.position+Vector2(0,7),r.size),INK,17)
		box(r,GOLD if selected else PAPER,17,4)
		var center := r.get_center()
		var mark := Vector2(center.x,center.y-48)
		draw_circle(mark,29,INK,true,-1,true)
		if data.has("spell"):
			draw_circle(mark,24,PALETTE[Book.SPELLS[data.spell].style],true,-1,true)
			glyph(Book.SPELLS[data.spell].style,mark)
		elif data.get("key")=="health": heart(mark,RED)
		elif data.get("key")=="damage":
			draw_circle(mark,24,RED,true,-1,true)
			glyph(0,mark)
		elif data.get("key")=="speed":
			for offset in [-7,6]:
				var v := mark+Vector2(offset,0)
				line([v+Vector2(-4,-10),v+Vector2(5,0),v+Vector2(-4,10)],MINT,5)
		elif data.get("key")=="rate":
			draw_arc(mark,16,0,TAU,32,MINT,3,true)
			line([mark+Vector2(0,-10),mark,mark+Vector2(8,4)],MINT,3)
		else: sparkle(mark,19,MINT)
		if not ui.pad: centered(str(i+1),center.x-124,center.y-64,19,INK)
		centered(data.title,center.x,center.y+14,27,INK,274)
		words(data.description,center.x,center.y+54,19,INK,1,278,false)

func _clock() -> String:
	return "%02d:%02d" % [floori(game.elapsed/60),int(game.elapsed)%60]

func _meter(r: Rect2,ratio: float,col: Color):
	box(r,INK,6)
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
		line([tip-dir*10+dir.orthogonal()*7,tip,tip-dir*10-dir.orthogonal()*7],INK,8)
		line([tip-dir*10+dir.orthogonal()*7,tip,tip-dir*10-dir.orthogonal()*7],col,4)
	box(Rect2(dest-Vector2(22,14),Vector2(44,28)),INK,14)
	centered(label,dest.x,dest.y,16,col,41)

func _hud():
	var p = game.players[game.me]
	var director = game.combat
	if ui.page=="playing" and p is CharacterBody3D and p.camera:
		for id in game.order:
			if id==game.me: continue
			var ally = game.players[id]
			var index:int = game.slot(id)
			_marker(p.camera,ally.position+Vector3.UP*3.3,"+" if ally.hp<=0 else "P%d"%(index+1),RED if ally.hp<=0 else game.colors[index])
		if director.enemies.has(director.boss_id):
			_marker(p.camera,director.enemies[director.boss_id].pos+Vector3.UP*6.4,"!",GOLD)
	if last_hp>p.hp: hurt = t+0.32
	last_hp = p.hp
	if hurt>t:
		draw_rect(Rect2(Vector2.ZERO,size),Color(1,0.08,0.16,(hurt-t)*0.4))
	# Vitals and team.
	box(Rect2(26,23,312,98),NIGHT,19,3,INK)
	heart(Vector2(57,54),RED)
	words("%d / %d" % [ceili(p.hp),int(p.max_hp)],81,52,19,PAPER,0,99)
	_meter(Rect2(184,43,132,21),p.hp/p.max_hp,RED)
	var required: int = game.need(p.level)
	words("LV %d" % p.level,47,89,18,GOLD,0,70)
	words("XP %d/%d" % [p.xp,required],117,89,15,MINT,0,81)
	_meter(Rect2(203,81,113,16),float(p.xp)/required,MINT)
	var y := 147
	for id in game.order:
		if id==game.me: continue
		var mate = game.players[id]
		var slot: int = game.slot(id)
		var down: bool = mate.hp<=0
		box(Rect2(26,y-18,228,36),NIGHT,12)
		words("P%d" % (slot+1),42,y,17,game.colors[slot])
		words("DOWN" if down else str(ceili(mate.hp)),81,y,15,RED if down else PAPER)
		_meter(Rect2(140,y-7,99,14),mate.revive if down else mate.hp/mate.max_hp,MINT if down else RED)
		y += 42
	# Match clock, score and boss.
	box(Rect2(c.x-109,23,218,57),NIGHT,24,3)
	centered(_clock(),c.x-37,51,30,PAPER,114)
	centered("∞" if game.endless else "/ %02d:%02d" % [floori(game.duration/60),int(game.duration)%60],c.x+58,53,20,GOLD,80)
	box(Rect2(size.x-182,23,156,57),NIGHT,24,3)
	icon("skull",Vector2(size.x-151,51),PAPER)
	centered(str(director.kills),size.x-87,51,26,GOLD,85)
	if director.boss_name:
		box(Rect2(c.x-246,91,492,62),NIGHT,18)
		centered(director.boss_name,c.x,111,20,GOLD,453)
		_meter(Rect2(c.x-227,128,454,15),director.boss_ratio,RED)
	if p.hp<=0:
		box(Rect2(c.x-239,c.y+80,478,95),NIGHT,18)
		centered("Down! A teammate can revive you.",c.x,c.y+110,22,PAPER)
		_meter(Rect2(c.x-199,c.y+140,398,16),p.revive,MINT)
		return
	_spell_bar(p,director.manual_cooldowns.get(game.me,0.0))
	if p is CharacterBody3D:
		var r := Rect2(size.x-191,size.y-77,165,51)
		box(r,NIGHT,16)
		centered("DASH",r.position.x+41,r.position.y+21,15,MINT if p.dash_cooldown<=0 else PAPER)
		centered("%d m/s"%roundi(Vector2(p.velocity.x,p.velocity.z).length()),r.position.x+117,r.position.y+21,16,PAPER)
		_meter(Rect2(r.position+Vector2(14,33),Vector2(137,10)),1.0-p.dash_cooldown/0.85,MINT)
	if ui.page!="playing": return
	var tip = [
		["Blast off","Fire at your feet to launch yourself."],
		["Flambé","Add Chili Blast to ignite grease."],
		["High voltage","Add Shock Mustard for 3× damage."],
		["Chain lightning","Up to 6 foes. Wet targets take 3×."],
		["Shatter","Hit frozen foes again to shatter."],
		["Poison","Trap crowds in a cloud of gas."]][p.selected] if p.selected<Book.CLEAVE else Book.hint(p.selected)
	if game.elapsed<18 and p.selected<Book.CLEAVE:
		var hints := [
			["WASD to move  •  Mouse to aim","Hold left click to cast."],
			["Space to jump twice","Shift to dash  •  Ctrl to slide"],
			["Q / E or wheel to swap","AUTO spells fire on their own."]]
		if ui.pad: hints = [
			["Left stick to move  •  Right to aim","Hold RT to cast."],
			["A to jump twice","B to dash  •  LT to slide"],
			["LB / RB to swap spells","AUTO spells fire on their own."]]
		tip = hints[floori(game.elapsed/6)]
	var width := minf(345,c.x-321)
	box(Rect2(26,size.y-106,width,81),NIGHT,17)
	words(tip[0],45,size.y-80,18,GOLD,0,width-38)
	words(tip[1],45,size.y-52,18,PAPER,0,width-38,false)

func _spell_bar(p,remaining: float):
	var ready := remaining<=0
	var ratio := clampf(remaining/Book.cooldown(p.selected,p.haste),0,1)
	draw_circle(c,4.5,INK,true,-1,true)
	draw_circle(c,2.6,PAPER,true,-1,true)
	for i in 4:
		var dir := Vector2.from_angle(i*PI/2)
		var a := c+dir*(8+ratio*4)
		draw_line(a,a+dir*6,INK,5,true)
		draw_line(a,a+dir*6,PAPER,2,true)
	if not ready:
		draw_arc(c,21,-PI/2,TAU*(1-ratio)-PI/2,32,INK,5,true)
		draw_arc(c,21,-PI/2,TAU*(1-ratio)-PI/2,32,GOLD,3,true)
	var y := size.y-68
	box(Rect2(c.x-225,y-39,450,82),NIGHT,20,3)
	var index := Book.page_for(p.selected)
	var page = Book.PAGES[index]
	var current = Book.SPELLS[p.selected]
	box(Rect2(c.x-225,y-87,450,44),NIGHT,20,2)
	var keys := "Y / X" if ui.pad else "TAB"
	centered("%s   %s  %d/%d" % [keys,page.title,index+1,Book.PAGES.size()],c.x-118,y-66,16,MINT,178)
	centered(current.title,c.x+95,y-66,21,PALETTE[current.style],232)
	for i in page.count:
		var spell:int = page.start+i
		var entry = Book.SPELLS[spell]
		var x:float = c.x+(i-(page.count-1)*0.5)*72
		var active: bool = spell==p.selected
		var r := Rect2(x-30,y-29,60,60)
		if not (p.get("allowed") == null or p.allowed & (1 << spell)):
			box(r,PLUM,13,3)
			centered("—",x,y,21,PAPER)
			continue
		if active:
			r = r.grow(5)
			box(r.grow(3),PAPER,16)
		box(r,PALETTE[entry.style],13,3)
		if active and not ready:
			box(r.grow(-3),Color("221430b3"),10)
			centered("%.1f" % (ceilf(remaining*10)/10),x,y-3,20,PAPER)
		elif index==0:
			glyph(i,Vector2(x,y-4),1.13 if active else 0.92)
		else:
			var parts = entry.title.split(" ")
			var offset := 0 if spell==p.auto_extra else 4
			centered(parts[0],x,y+offset-(7 if parts.size()>1 else 0),15,INK,54)
			if parts.size()>1: centered(parts[1],x,y+offset+6,14,INK,54)
		if spell==p.auto_spell or spell==p.auto_extra:
			box(Rect2(x-23,y+16,46,19),INK,7)
			centered("AUTO",x,y+25,12,MINT)
		if not ui.pad:
			draw_circle(Vector2(x-22,y-21),10,INK,true,-1,true)
			centered(str(i+1),x-22,y-21,13,PAPER)
	centered("LB" if ui.pad else "Q",c.x-253,y,19,PAPER,42,6)
	centered("RB" if ui.pad else "E",c.x+253,y,19,PAPER,42,6)

func _collection():
	var profile = game.profile
	var mask = profile.earned_mask()
	var active = profile.available()
	var heroes = ui.page=="roster"
	var spells = ui.page=="grimoire"
	var prizes = ui.page=="counter"
	var keys = profile.BADGES.keys()
	keys.reverse()
	var per_page = 6
	var total = profile.HEROES.size() if heroes else (Book.SPELLS.size() if spells else keys.size())
	if prizes: total = profile.PRIZES.size()
	ui.pages = ceili(float(total)/per_page)
	var origin = _panel(1080,750,"%s   ·   %d spells   ·   %d tokens" % [profile.HEROES[profile.hero][0],profile.count(active),profile.totals.get("tokens",0)])
	for tab in [["roster","Wizards"],["grimoire","Spellbook"],["records","Badges"],["counter","Prizes"]]:
		_button(tab[0],tab[1],Rect2(origin.x+60+actions.size()*195,origin.y+104,179,45),"",true)
	_button("back","Back",Rect2(origin.x+840,origin.y+104,179,45),"",true)
	for slot in per_page:
		var i = ui.leaf*per_page+slot
		if i>=total: break
		var y = origin.y+196+slot*79
		if prizes:
			var prize = profile.PRIZES[i]
			var rank = profile.ranks()[i]
			var cost = "Max" if rank==5 else "%d tokens" % (prize[1]*(rank+1))
			_button("entry"+str(i),prize[0],Rect2(origin.x+50,y-24,276,48),"",true)
			centered("Rank %d / 5   ·   %s" % [rank,cost],c.x+135,y-12,18,GOLD,665)
			centered(prize[2],c.x+135,y+14,17,PAPER,665)
			continue
		var key:String
		var label:String
		if heroes:
			var row = profile.HEROES[i]
			draw_texture_rect_region(PORTRAITS,Rect2(origin.x+326,y-39,69,78),
				Rect2(i*120,0,120,136))
			key = row[2]
			label = ("✓  " if profile.hero==i else "")+row[0]
			centered(Book.SPELLS[row[1]].title+"   ·   "+row[3],c.x+135,y-12,18,MINT,665)
		elif spells:
			var entry = Book.SPELLS[i]
			key = profile.GATES.get(entry.id,"")
			label = entry.title
			centered(entry.kind+"   ·   "+", ".join(entry.schools),c.x+135,y-12,18,MINT,665)
		else:
			key = keys[i]
			centered(profile.BADGES[key][0],c.x-344,y,21,GOLD if profile.earned(key,mask) else PAPER,270)
		var earned = profile.earned(key,mask)
		if heroes or spells:
			if not earned: label = "Locked  ·  "+label
			elif spells: label = ("On  ·  " if active & (1 << i) else "Off  ·  ")+label
			_button("entry"+str(i),label,Rect2(origin.x+50,y-24,276,48),"",true)
		var objective = profile.objective(key)
		if earned and heroes:
			var stats = profile.records.get(profile.RECORD_KEYS[i],{})
			objective = "%d runs   ·   %d kills   ·   Wave %d best   ·   %d wins" % [stats.get("runs",0),stats.get("kills",0),stats.get("wave",0),stats.get("wins",0)]
		centered(objective,c.x+135,y+(14 if heroes or spells else 0),17,GOLD if earned else PAPER,680)
	if not heroes:
		_button("prev","Previous",Rect2(c.x-345,origin.y+663,190,46),"",true)
		centered("%d / %d" % [ui.leaf+1,ui.pages],c.x,origin.y+686,21,PAPER)
		_button("next","Next",Rect2(c.x+155,origin.y+663,190,46),"",true)
	else:
		_button("heat","Heat  ·  "+profile.HEATS[profile.heat],Rect2(origin.x+50,origin.y+662,276,48),"",true)
		centered("Solo and host   ·   "+profile.MODIFIERS[profile.heat],c.x+135,origin.y+685,19,PAPER,665)
