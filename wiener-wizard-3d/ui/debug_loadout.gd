extends RefCounted

const Build = preload("res://combat/build.gd")
const Book = preload("res://combat/spellbook.gd")
const TABS = ["Spells","Master spells","Items","Tomes"]
enum { SPELLS, MASTERS, ITEMS, TOMES }
const MASTER_HINTS = [
	"Ignite a grease pool and jump to another crowd on a kill.",
	"Electrify a flood and split into two streams of brine.",
	"Freeze and shatter a crowd, then chain on a kill.",
	"Grind enemies and turn fresh blood into biting sausages.",
	"Coat enemies in candy that splits when they die.",
	"Launch three rings that trade lightning and burst into smaller rings.",
]
const PAGE_SIZE := 16
var tab := SPELLS
var leaf := 0

func pages() -> int:
	var total:int = [Book.SPELLS.size(),Build.RECIPES.size(),Build.ITEMS.size(),Build.Tomes.BOOKS.size()][tab]
	return ceili(float(total)/PAGE_SIZE)

func turn(ui,direction:int):
	if pages()==1: return
	leaf = posmod(leaf+direction,pages())
	ui._open("debug",tab+1)

func activate(ui,action:String):
	if action.begins_with("tab"):
		tab = action.trim_prefix("tab").to_int()
		leaf = 0
		ui._open("debug",tab+1)
	elif action in ["prev","next"]:
		turn(ui,-1 if action=="prev" else 1)
	elif action.begins_with("master"):
		var code := -1-action.trim_prefix("master").to_int()
		var kit = ui.game.players[ui.game.me].build
		ui.game.debug_loadout(false,code,-1 if Vector2i(code,5) in kit.held else 1)
	elif action.begins_with("+") or action.begins_with("-"):
		var code := action.substr(1).to_int()
		ui.game.debug_loadout(tab==ITEMS,code,1 if action[0]=="+" else -1,tab==TOMES)

func step(ui,direction:int,vertical:bool):
	var n:int = ui.board.actions.size()
	var i:int = ui.focus
	# Back and four tabs, then two pairs of steppers per row and a pager.
	var stride := 1 if tab==MASTERS else 4
	var end := n if pages()==1 else n-2
	if not vertical:
		ui._highlight(posmod(i+direction,n))
	elif i<=TABS.size():
		ui._highlight(TABS.size()+1 if direction>0 else n-1)
	elif i>=end:
		ui._highlight(tab+1 if direction>0 else end-1)
	elif i+direction*stride<=TABS.size():
		ui._highlight(tab+1)
	elif i+direction*stride>=end:
		ui._highlight(end if end<n else tab+1)
	else:
		ui._highlight(i+direction*stride)

func draw(b,kit):
	var o:Vector2 = b.c-Vector2(590,368)
	b._button("back","< Back",Rect2(o,Vector2(146,50)))
	b.heading("Debug loadout",b.c.x,o.y+24,38,540)
	b.words("%d spells  /  %d items"%[kit.held.size(),kit.loot.size()],o.x+1180,o.y+24,19,b.ink,2)
	for i in TABS.size():
		b._button("tab"+str(i),TABS[i],Rect2(o.x+i*177,o.y+65,165,48),"",true,tab==i)
	var note := "Edits stop progress and rewards for this run."
	if b.game.debug_run: note = "Debug run  ·  Progress and rewards off"
	b.words(note,o.x+1180,o.y+90,18,b.accent,2)
	if tab==MASTERS:
		_masters(b,kit,o)
		return
	var items := tab==ITEMS
	var limit := 9 if items else 5
	var total := Build.Tomes.BOOKS.size() if tab==TOMES else (Build.ITEMS.size() if items else Book.SPELLS.size())
	for j in PAGE_SIZE:
		var code := leaf*PAGE_SIZE+j
		if code>=total: break
		var x:float = o.x+(j%2)*598
		var y:float = o.y+159+floori(j/2.0)*67
		var entry:Array = Build.ITEMS[code] if items else Book.hint(code)
		var value := 0
		if tab==TOMES:
			var book:Array = Build.Tomes.BOOKS[code]
			value = kit.tomes.ranks.get(code,0)
			entry = [book[0],kit.tomes.effect(code,value) if value else book[3]]
			limit = 0 if not value and kit.tomes.ranks.size()>=Build.Tomes.LIMIT else Build.Tomes.MAX_RANK
		elif items: value = kit.loot.count(code)
		else:
			for slot in kit.held:
				if slot.x==code: value = slot.y
		b.box(Rect2(x,y-30,582,60),b.paper,8,2 if value else 0,b.accent)
		var icon = b.art("items/"+b.ITEM_ART[code]) if items else b.spell(code)
		if tab==TOMES: icon = b.art("perks/"+Build.Tomes.BOOKS[code][2])
		b.picture(icon,x+33,y,48)
		b.words(entry[0],x+68,y-11,21,b.accent if value else b.ink,0,335)
		b.words(entry[1],x+68,y+12,16,b.muted,0,335,false)
		_adjust(b,Rect2(x+417,y-22,48,46),"-",code,value>0)
		b.centered(str(value),x+494,y,23,b.ink,50)
		_adjust(b,Rect2(x+523,y-22,48,46),"+",code,value<limit)
	if tab==TOMES:
		b.centered("%d / 4 tomes  ·  Rank 5 maximum  ·  0 removes a tome"%kit.tomes.ranks.size(),b.c.x,o.y+468,21,b.muted)
		return
	b.words("Quantity 0–9" if items else "Tier 0–5  ·  0 removes a spell",o.x,o.y+709,17,b.muted)
	b._button("prev","Previous",Rect2(b.c.x-248,o.y+685,166,48),"",true)
	b.centered("%d / %d"%[leaf+1,pages()],b.c.x,o.y+709,21)
	b._button("next","Next",Rect2(b.c.x+82,o.y+685,166,48),"",true)
	b.words("LB / RB" if b.ui.pad else "Scroll or PgUp / PgDn",o.x+1180,o.y+709,17,b.muted,2)

func _adjust(b,r:Rect2,sign_text:String,code:int,enabled:bool):
	var id := sign_text+str(code) if enabled else "locked"
	b._button(id,sign_text,r)
	if not enabled: b.draw_rect(r,Color(b.background,0.45))

func _masters(b,kit,o:Vector2):
	for i in Build.RECIPES.size():
		var recipe = Build.RECIPES[i]
		var owned:bool = Vector2i(-1-i,5) in kit.held
		var y := o.y+176+i*90
		b.box(Rect2(o.x,y-41,1180,82),b.paper,8,2 if owned else 0,b.accent)
		for k in 2: b.picture(b.spell(recipe[k+1]),o.x+46+k*55,y,58)
		b.words(recipe[0],o.x+154,y-13,23,b.accent if owned else b.ink)
		b.words(MASTER_HINTS[i],o.x+154,y+15,18,b.muted,0,785,false)
		b._button("master"+str(i),"Remove" if owned else "Add",
			Rect2(o.x+984,y-25,178,52),"",true,owned)
	b.centered("Fixed power  ·  No ingredients required or consumed",b.c.x,o.y+710,19,b.muted)
