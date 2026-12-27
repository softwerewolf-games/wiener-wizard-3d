extends RefCounted

# Run-only books. Only the host needs the history of offers. The four occupied
# slots travel in acquisition order, independently of chest and school stats.
const B = preload("spellbook.gd")
enum { SIZE, CHAIN, DIP, HASTE, POWER, CRIT, SPEED, HEALTH }
const LIMIT := 4
const MAX_RANK := 5
const BOOKS = [
	["Family Size", "FamilySize", 8, "blast_radius", "Wider attacks and longer jumps."],
	["Chain Reaction", "ChainReaction", 1, "charge_linger", "Kills splash. Combos jump between groups."],
	["Double Dip", "DoubleDip", 4, "overload_damage", "Repeat hits within 2s. Switch spells for twice the bonus."],
	["Quick Service", "AttackSpeed", 7, "attack_speed", "Cast more often while a combo is primed."],
	["Extra Kick", "Damage", 8, "damage", "Raise the power of your spells."],
	["Bullseye", "CritChance", 5, "crit_chance", "A critical cast has double power."],
	["Roller Skates", "MoveSpeed", 5, "move_speed", "Run faster between groups."],
	["Thick Bun", "MaxHealth", 12, "max_health", "Gain max health and heal that much."],
]
const INSTANT = [
	["Damage", 6, "+6% spell power"], ["MaxHealth", 9, "+9 max health"],
	["Regen", 2, "+2 HP every 10s"], ["MoveSpeed", 4, "+4% run speed"],
	["AttackSpeed", 5, "+5% cast speed"], ["PickupRange", 10, "+1 m pickup reach"],
]
var ranks := {}
var pending := []
var next_owned := 0
var prefer_new := true
var introduced := {}

func packed() -> int:
	var value := 0
	var shift := 0
	for id in ranks:
		value |= ((id << 3) | ranks[id]) << shift
		shift += 6
	return value

func sync(value:int):
	if value==packed(): return
	ranks.clear()
	while value>0:
		ranks[(value >> 3) & 7] = value & 7
		value >>= 6

static func jumps(rank:int) -> int:
	return (rank+1)/2

static func reach(rank:int,scale:float) -> float:
	return (7+rank)*scale if rank else 0.0

func change(p,id:int,delta:int,debug:=false) -> bool:
	if id<0 or id>=BOOKS.size() or delta==0: return false
	var old:int = ranks.get(id,0)
	var rank := old+delta
	if rank<0 or rank>MAX_RANK or (not old and ranks.size()>=LIMIT): return false
	if rank>0:
		ranks[id] = rank
		if not old and not debug: pending.append(id)
	else:
		ranks.erase(id)
	if rank==0 or rank==MAX_RANK: pending.erase(id)
	var book:Array = BOOKS[id]
	p.build.add(p,book[1],book[2]*delta)
	if p.build.stats[book[1]]==0: p.build.stats.erase(book[1])
	return true

# The preview is the contribution of the book. Other sources are preserved.
func effect(id:int,rank:int,old:=0) -> String:
	var n:int = BOOKS[id][2]*rank
	var before := "+%d%% to "%(BOOKS[id][2]*old) if old else ""
	match id:
		SIZE: return before+"+%d%% reach"%n
		CHAIN:
			var scale:float = 1.0+0.08*ranks.get(SIZE,0)
			return "%d jump%s · %.1f m"%[jumps(rank),"" if jumps(rank)==1 else "s",reach(rank,scale)]
		DIP: return "+%d%% / +%d%%"%[n,n*2]
		HASTE: return before+"+%d%% cast speed"%n
		POWER: return before+"+%d%% power"%n
		CRIT: return before+"+%d%% crit chance"%n
		SPEED: return before+"+%d%% run speed"%n
	return ("+%d to "%(old*12) if old else "")+"+%d max HP"%n

func _hint(id:int,kit,rank:int) -> String:
	if id!=CHAIN and id!=SIZE: return BOOKS[id][4]
	if id==SIZE and ranks.has(CHAIN):
		return "Wider hits. Chain Reaction now jumps %.1f m."%reach(ranks[CHAIN],1.0+0.08*rank)
	var spells := {}
	for slot in kit.held:
		for spell in kit.components(slot): spells[spell] = true
	var chain := id==CHAIN
	# Describe a working pair before suggesting one to seek out.
	var fire := spells.has(B.FIREBOLT) or spells.has(B.FLAME_SWEEP)
	var fuel := spells.has(B.OIL_FLASK) or spells.has(B.SQUEEZE_BOTTLE)
	var wet := spells.has(B.BRINE_BOLT) or spells.has(B.ACID_SPRAY) or spells.has(B.BUSTED_KEG)
	var zap := spells.has(B.ARC_LIGHTNING)
	var cold := spells.has(B.SNOWBALL)
	var heavy := B.SHATTERS.any(func(code): return spells.has(code))
	for parts in [2,1]:
		if int(fire)+int(fuel)==parts:
			return "Kills splash. Ignite oil to jump to more fuel." if chain else "Wider oil pools and fire blasts."
		if int(zap)+int(wet)==parts:
			return "Kills splash. Shock wet foes to arc to another pool." if chain else "Wider pools and longer lightning jumps."
		if int(cold)+int(heavy)==parts:
			return "Kills splash. Shatter chilled foes to fling shards." if chain else "Wider hits and bigger shatters."
	return BOOKS[id][4]

func _card(id:int,kit,golden:bool,shrine:bool) -> Dictionary:
	var old:int = ranks.get(id,0)
	var rank := mini(MAX_RANK,old+(2 if golden else 1))
	var extra := golden and rank-old<2
	var book:Array = BOOKS[id]
	return {"kind":"tome","code":id,"rank":rank,"old":old,"upgrade":old>0,
		"title":book[0]+"  "+str(rank),"rarity":2 if golden or rank==MAX_RANK else (1 if shrine or old else 0),
		"effect":effect(id,rank,old),"extra":extra,
		"description":"Max rank. Gain +6% spell power for the spare rank." if extra else _hint(id,kit,rank)}

static func instant(i:int) -> Dictionary:
	var entry:Array = INSTANT[i]
	return {"kind":"stat","key":entry[0],"amount":entry[1],"title":entry[2],
		"description":"Instant bonus. Uses no tome slot.","rarity":0}

func _available(kit,id:int) -> bool:
	if ranks.get(id,0)>=MAX_RANK: return false
	if id==CRIT and kit.stats.get("CritChance",0)>=100: return false
	return ranks.has(id) or ranks.size()<LIMIT

# Build finite lists, even for four maxed books and a reroll. A reroll
# changes the cards but cannot consume a future guaranteed reoffer.
func fill(kit,hand:Array,avoid:Array,shrine:=false,golden:=false):
	var skipped := {}
	var instant_skip := {}
	for card in avoid:
		if card.kind=="tome": skipped[card.code] = true
		if card.kind=="stat": instant_skip[card.key] = true
	var fresh := []
	var owned := []
	var repeats := []
	for id in BOOKS.size():
		if not _available(kit,id): continue
		if skipped.has(id): repeats.append(id)
		elif ranks.has(id): owned.append(id)
		else: fresh.append(id)
	var fresh_level := not shrine and avoid.is_empty()
	var first := true
	while hand.size()<3 and (fresh or owned or repeats):
		var pick := -1
		if fresh_level:
			for id in pending:
				if id in owned:
					pick = id
					break
			if pick<0 and (not introduced or (prefer_new and (ranks.has(SIZE) or ranks.has(CHAIN)))):
				var signature := fresh.filter(func(id): return id in [SIZE,CHAIN] and id not in introduced)
				if signature: pick = signature[kit.rng.randi_range(0,signature.size()-1)]
		if pick<0:
			var discovery := (not first if shrine else prefer_new)
			if fresh and (discovery or not owned):
				pick = fresh[kit.rng.randi_range(0,fresh.size()-1)]
			elif owned:
				pick = owned.front()
				for id in owned:
					if id>=next_owned:
						pick = id
						break
			else: pick = repeats.front()
		if fresh_level:
			if pick in [SIZE,CHAIN]: introduced[pick] = true
			if pick in owned:
				pending.erase(pick)
				next_owned = (pick+1)%BOOKS.size()
			prefer_new = pick in owned
		hand.append(_card(pick,kit,golden,shrine))
		first = false
		owned.erase(pick)
		fresh.erase(pick)
		repeats.erase(pick)
	for i in INSTANT.size():
		if hand.size()==3: break
		if not instant_skip.has(INSTANT[i][0]): hand.append(instant(i))
