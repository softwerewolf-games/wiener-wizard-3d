extends RefCounted

# Host-only. Statuses remember who applied them. The Works pays for variety,
# and Leftovers makes a slow death count like any other kill.
const R = preload("rules.gd")
const B = preload("spellbook.gd")
const Tomes = preload("tomes.gd")
const REACH := 5.0
const HELD := 3.0 # Seconds a passed status lasts.
const WORTH := 6.0 # A status kill splashes like a hit of this many seconds.
const FAINT := 1.5 # Damage a second too weak to pass on.
const FEAST := 3 # Different statuses that earn the visible flourish.
const FLOURISH := 1.2
const SHOWN := 6 # Trails and flourishes drawn in one tick.
var d
var books := {} # Leftovers and Works bonuses of the wizards who have either.
var shown := 0

func _init(director):
	d = director

# Runs once a tick. Hundreds of burning bodies then need only one lookup each.
func prepare():
	shown = 0
	books.clear()
	for id in d.game.players:
		var stats = d.game.players[id].build.stats
		if stats.has("Leftovers") or stats.has("TheWorks"): books[id] = [stats.get("Leftovers",0),stats.get("TheWorks",0)]

static func count(e) -> int:
	return int(e.burn>0)+int(e.toxic>0)+int(e.wet>0)+int(e.oil>0)+int(e.goo>0)+int(e.shock>0)+int(e.ice>0 or e.cube>0)

func works(e,percent:float,direct:=false) -> float:
	var kinds := count(e)
	if direct and kinds>=FEAST and shown<SHOWN and d.game.elapsed>=e.get("dressed",0.0):
		e.dressed = d.game.elapsed+FLOURISH
		shown += 1
		d._vfx("works",d._center(e),0,float(kinds))
	return 1.0+0.01*percent*kinds

# Damage over time. A killing tick is tiny, so its strength stands in for the
# hit when it sets off Chain Reaction.
func hurt(e,by:int,amount:float,strength:float,spell:int,source:String,kind:=""):
	var book = books.get(by) if by>=0 and books else null
	if book==null:
		d._drain(e,amount,source,kind,by)
		return
	var gain:float = 1.0+0.01*book[0]
	if book[1]: gain *= works(e,book[1])
	var alive:bool = e.hp>0
	d._drain(e,amount*gain,source,kind,by)
	if alive and e.hp<=0 and book[0]: d.chains.start(by,d.chains.SPLASH,spell,e.pos,strength*WORTH*gain)

func _rank(id:int) -> int:
	var p = d.game.players.get(id)
	return p.build.tomes.ranks.get(Tomes.LEFTOVERS,0) if p else 0

# Leftovers lose strength with every body, including what ordinary contagion
# passes on. Otherwise the two together would never end.
func fade(id:int) -> float:
	var rank := _rank(id) if id>=0 and books else 0
	return Tomes.share(rank) if rank else 1.0

# A body leaves its burn and poison to whoever stands nearest. Each hand-off
# is weaker than the last, so an outbreak always burns out.
func spread(e):
	if not books: return
	_pass(e,"toxic","venom",R.GAS)
	_pass(e,"burn","heat",R.FIRE)

func _pass(e,status:String,strength:String,style:int):
	if e[status]<=0: return
	var by:int = e[status+"_by"]
	var rank := _rank(by)
	var dose:float = e[strength]*Tomes.share(rank)
	if not rank or dose<FAINT: return
	var reach:float = REACH*d.size_for(by)
	var close := []
	for near in d._in_cells(e.pos,reach):
		if near.hp<=0 or (near[status]>0 and near[strength]>=dose) or (style==R.FIRE and near.wet>0): continue
		var gap:float = near.pos.distance_squared_to(e.pos)
		if gap<reach*reach: close.append([gap,near.id,near])
	close.sort()
	for row in close.slice(0,Tomes.heirs(rank)):
		var near = row[2]
		if style==R.FIRE: d.thaw(near)
		near[status] = maxf(near[status],HELD)
		near[strength] = dose
		near[status+"_by"] = by
		if shown<SHOWN:
			shown += 1
			d._vfx("ray",d._center(e),style,0.4,d._center(near),B.FLAME_BEAM if style==R.FIRE else B.ROT_RANGED)
