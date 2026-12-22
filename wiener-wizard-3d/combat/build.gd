extends RefCounted

# Mobile b9db8d3, sim/src/{spell,shop,stats}.rs. Indexed in 3D book order.
const COST = [7, 10, 10, 14, 9, 12, 11, 12, 12, 13, 12, 12, 5, 12, 13, 13, 14, 14, 12, 12, 12, 14, 12, 13, 13, 13, 13, 12, 12, 12, 12, 12, 16, 15, 15, 13, 13, 13, 13, 13, 15, 11, 16, 14, 11, 12, 13, 13, 13, 14, 15, 15, 16, 15, 15, 15, 15, 12, 14, 13, 13]
const ITEMS = [
	["Lighter Fluid", "+2 burn damage per tick", 8, {"BurnDamage": 2}],
	["Greasy Chili", "Chili blast pools oil.", 16, {"OilResidue": 1}],
	["Big Gulp", "+30% cast fluid depth", 12, {"FluidDepth": 30}],
	["Tin Foil", "+3 shock damage per tick", 12, {"ChargeDamage": 3}],
	["Double Ferment", "+35% poison depth and damage", 12, {"AcidPotency": 35}],
	["Cooler Ice", "+1s soak duration, +12% fire resistance", 10, {"SoakDuration": 60, "FireResistance": 12}],
	["On A Rail!", "+7% move speed", 8, {"MoveSpeed": 7}],
	["All Beef", "+14 max health", 10, {"MaxHealth": 14}],
	["Free Coffee", "-7% spell cooldown", 10, {"AttackSpeed": 7}],
	["Overstuffed", "+1 spell damage radius", 12, {"BlastRadius": 1}],
	["Tongs", "Increased ticket pickup range", 8, {"PickupRange": 8}],
	["Tip Jar", "Gain interest on banked tickets", 16, {"Interest": 1}],
	["Sharp Cheddar", "+8% spell damage", 9, {"Damage": 8}],
	["Perfect Sear", "+5% crit chance", 12, {"CritChance": 5}],
	["Stale Bun", "+1 armor", 10, {"Armour": 1}],
	["Slippery", "+5% dodge", 12, {"Dodge": 5}],
	["Mystery Meat", "+2 health every ten seconds", 10, {"Regen": 2}],
	["Bite Back", "+4% chance per kill to recover 1 health", 12, {"Leech": 4}],
	["Static Cling", "Ground stays charged longer", 12, {"ChargeLinger": 1}],
	["Electric Pickle", "+3 spell damage against shocked enemies", 12, {"OverloadDamage": 3}],
	["Freezer Burn", "+25% chill and freeze duration", 12, {"ChillPotency": 25}],
	["Crushed Ice", "+4 shatter damage", 12, {"ShatterDamage": 4}],
	["Outbreak", "Poison spreads further", 16, {"Virulence": 1}],
	["Grease Seeker", "Chili Blast targets greased enemies", 14, {"OilSense": 1}],
	["Soak Seeker", "Shock Mustard targets soaked enemies", 14, {"StormSense": 1}],
	["Crowd Pleaser", "Lobbed spells target the densest cluster", 14, {"Volley": 1}],
	["Overtime", "+25% duration on placed spells (turrets, kegs, traps)", 12, {"Duration": 25}],
]
const B = preload("res://combat/spellbook.gd")
const P = preload("res://progression.gd")
const RECIPES = [
	["Triple Fried",B.OIL_FLASK,B.FIREBOLT], ["Mustard Monsoon",B.BRINE_BOLT,B.ARC_LIGHTNING],
	["Shatter Platter",B.SNOWBALL,B.STONE_SHOT], ["Frankensausage",B.TORNADO,B.NECROMANCY],
	["Rotten Candy",B.STICKY_BOUNCE,B.ACID_SPRAY], ["Dijon Dynamo",B.ONION_RING,B.STORM_RANGED],
]
# Held slots are (book index, tier). Negative indices encode fused recipes.
var held := []
var stats := {}
var tickets := 0
var fraction := 0
var interest := 0
var stock := [{},{},{},{}]
var rerolls := 0
var wave := 1
var percent := 100
var refresh_at := 30.0
var history := {}
var loot := []
var rng := RandomNumberGenerator.new()

static func wage(w:int) -> int:
	return floori((25+11*w)*100.0/floori(mini(140,35+12*w)*0.5))

func price(base:int) -> int:
	var scaled = floori(base*(100+21*(wave-1))/100.0)
	return floori(floori(scaled*wage(wave)/100.0)*percent/100.0)

func collect(count:int,ranks) -> int:
	var face = floori(count*floori((100+21*(wave-1))*0.8)*(1+0.005*ranks[P.TIPS]))
	fraction += face
	var paid = floori(fraction/100.0)
	fraction %= 100
	tickets += paid
	return paid

func levels(p) -> Array:
	var pool := []
	var owned := []
	for slot in held:
		if slot.x>=0 and slot.y<5 and slot.x not in owned: owned.append(slot.x)
	for i in B.SPELLS.size():
		if p.usable(i) and i not in owned and Vector2i(i,5) not in held: pool.append(i)
	var result := []
	while result.size()<4 and (owned or pool):
		var upgrade = owned and (not result or held.size()==6 or not pool or rng.randf()<0.4)
		var options = owned if upgrade else pool
		var spell = options.pop_at(rng.randi_range(0,options.size()-1))
		var slot = Vector2i(spell,1)
		var replace := -1
		var note = "Learn  ·  Tier 1"
		if upgrade:
			for current in held:
				if current.x==spell and current.y<5: slot = current
			note = "Merge  ·  Tier %d" % (slot.y+1)
		elif held.size()==6:
			replace = result.size()
			note = "Replace "+label(held[replace])
		result.append({"spell":spell,"slot":slot,"replace":replace,"title":B.SPELLS[spell].title,"description":note})
	return result

func grant(slot:Vector2i):
	while slot.y<5 and slot in held:
		held.erase(slot)
		slot.y += 1
	held.append(slot)

func loot_item(p) -> String:
	var index = rng.randi_range(0,ITEMS.size()-1)
	return receive(p,index)

func receive(p,index:int) -> String:
	loot.append(index)
	var item = ITEMS[index]
	for key in item[3]: add(p,key,item[3][key])
	return item[0]+"  ·  "+item[1]

func add(p,key:String,amount:int):
	stats[key] = stats.get(key,0)+amount
	match key:
		"Damage": p.power += amount*0.01
		"AttackSpeed": p.haste += amount*0.01
		"MoveSpeed": p.speed_mult += amount*0.01
		"MaxHealth":
			p.max_hp += amount
			p.hp += amount

func open(p,heat:int,elapsed:float):
	refresh_at = (floorf(elapsed/30.0)+1)*30
	percent = floori((125 if heat>=2 else 100)*(1-0.005*p.ranks[P.LOYALTY]))
	var eligible = mini(tickets,price(50)) if stock[0] else 0
	interest += eligible*p.ranks[P.JAR]
	tickets += mini(eligible,floori(eligible*stats.get("Interest",0)/12.0)+floori(interest/100.0))
	interest %= 100
	rerolls = 0
	for i in 4:
		if not stock[i].get("locked",false): stock[i] = {}
	restock(p)

func restock(p):
	var depth := {}
	for slot in held:
		for spell in components(slot):
			for school in B.SPELLS[spell].schools: depth[school] = depth.get(school,0)+1
	for key in history: history[key] = maxi(0,history[key]-1)
	var shown := {}
	for row in stock:
		if row.get("locked",false): shown[row.code] = true
	for i in 4:
		if stock[i].get("locked",false) or stock[i].get("sold",false): continue
		var roll = rng.randi_range(0,99)
		var four = clampi(wave-8,0,8)
		var three = four+clampi((wave-3)*2,0,25)
		var tier = 4 if roll<four else (3 if roll<three else (2 if roll<three+mini(60,(wave-1)*6) else 1))
		var candidates := []
		var weights := PackedFloat32Array()
		for code in B.SPELLS.size():
			if shown.has(code) or not p.usable(code): continue
			var weight := 24.0
			for school in B.SPELLS[code].schools: weight += 8*depth.get(school,0)
			weight = minf(weight,48)
			if held.size()==6 and Vector2i(code,tier) not in held: weight /= 60
			candidates.append(code)
			weights.append(weight/(1+history.get(code,0)))
		var code = candidates[rng.rand_weighted(weights)]
		history[code] = history.get(code,0)+2
		shown[code] = true
		var cost = COST[code]+9*(tier-1)
		stock[i] = {"code":code,"tier":tier,"price":price(cost),"locked":false}

static func components(slot) -> Array:
	return [slot.x] if slot.x>=0 else RECIPES[-1-slot.x].slice(1)

static func label(slot) -> String:
	return B.SPELLS[slot.x].title+"  T"+str(slot.y) if slot.x>=0 else RECIPES[-1-slot.x][0]

func sale(i:int,ranks) -> int:
	var slot = held[i]
	if slot.x<0 or held.size()==1: return 0
	return floori(price(COST[slot.x]+9*(slot.y-1))*(0.35+0.005*ranks[P.SCRAPS]))

func reroll_cost(ranks) -> int:
	return floori(price(3+3*rerolls)*(1-0.01*ranks[P.REGULARS]))

func recipes() -> Array:
	var available := []
	for i in RECIPES.size():
		var pair = RECIPES[i]
		if Vector2i(-1-i,5) not in held and Vector2i(pair[1],5) in held and Vector2i(pair[2],5) in held:
			available.append(i)
	return available

func transact(p,action:String,i:int):
	match action:
		"roll":
			var cost = reroll_cost(p.ranks)
			if tickets<cost or stock.all(func(row): return row.get("sold",false) or row.get("locked",false)): return
			tickets -= cost
			rerolls += 1
			restock(p)
		"sell":
			if i<0 or i>=held.size(): return
			var value = sale(i,p.ranks)
			if value>0:
				tickets += value
				held.remove_at(i)
		"fuse":
			if i not in recipes(): return
			for spell in RECIPES[i].slice(1): held.erase(Vector2i(spell,5))
			held.append(Vector2i(-1-i,5))
		"lock","buy":
			if i<0 or i>=4 or not stock[i].has("code"): return
			var row = stock[i]
			if action=="lock":
				row.locked = not row.locked
				return
			if tickets<row.price: return
			var slot = Vector2i(row.code,row.tier)
			if held.size()>=6 and slot not in held: return
			grant(slot)
			tickets -= row.price
			stock[i] = {"sold":true}

func view(p) -> Dictionary:
	var sales := []
	for i in held.size(): sales.append(sale(i,p.ranks))
	return {"held":held,"stock":stock,"bank":tickets,"roll":reroll_cost(p.ranks),
		"sales":sales,"recipes":recipes(),"loot":loot,"refresh":refresh_at}
