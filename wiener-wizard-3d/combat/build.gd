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
	["Bite Back", "+4% chance to heal 1 HP on XP drops", 12, {"Leech": 4}],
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
# Held indices fired by the player: first and second aim button. -1 is unused.
var aimed := [-1,-1]
var stats := {}
var tickets := 0
var fraction := 0
var tray := 0
var interest := 0
var stock := [{},{},{},{}]
var rerolls := 0
var wave := 1
var percent := 100
var history := {}
var loot := []
var chests_opened := 0
var rng := RandomNumberGenerator.new()

static func item_rarity(code:int) -> int:
	if code < 0 or code >= ITEMS.size(): return 0
	var cost:int = ITEMS[code][2]
	if cost >= 15: return 3
	if cost >= 12: return 2
	if cost >= 10: return 1
	return 0

static func item_info(code:int) -> Dictionary:
	var item = ITEMS[code]
	return {
		"kind": "item",
		"code": code,
		"rarity": item_rarity(code),
		"title": item[0],
		"description": item[1],
	}

static func wage(w:int) -> int:
	return floori((25+11*w)*100.0/floori(mini(140,35+12*w)*0.5))

func price(base:int) -> int:
	var scaled = floori(base*(100+21*(wave-1))/100.0)
	return floori(floori(scaled*wage(wave)/100.0)*percent/100.0)

func face_value(ranks) -> int:
	return floori(floori((100+21*(wave-1))*0.8)*(1+0.005*ranks[P.TIPS]))

func collect(count:int,ranks) -> int:
	var face = floori(count*floori((100+21*(wave-1))*0.8)*(1+0.005*ranks[P.TIPS]))
	var bonus = mini(tray,face/4)
	tray -= bonus
	fraction += face+bonus
	var paid = floori(fraction/100.0)
	fraction %= 100
	tickets += paid
	return paid

# Mobile stats.rs, b9db8d3. Each rarity draws uniformly within its own pool.
const PERKS = {
	"Damage": ["DAMAGE", "Increase all spell damage", "% "],
	"AttackSpeed": ["ATTACK SPEED", "Spells cast more often", "% "],
	"CritChance": ["CRITICAL", "Spells sometimes hit twice as hard", "% "],
	"BurnDamage": ["BURN", "Burning enemies take more damage", " "],
	"ChargeDamage": ["SHOCK", "Shocks through charged ground deal more damage", " "],
	"BlastRadius": ["SPREAD", "Spells cover a wider area", " "],
	"FluidDepth": ["PUDDLE", "Puddles spread wider and last longer", "% "],
	"AcidPotency": ["POTENCY", "Your kraut is thicker and does more damage", "% "],
	"OilResidue": ["GREASE", "Chili Blast splatters grease where it lands", " "],
	"MaxHealth": ["MAX HEALTH", "Increase your maximum health", " "],
	"Armour": ["CRUST", "Enemy hits do less damage", " "],
	"Dodge": ["DODGE", "Enemies sometimes miss you entirely", "% "],
	"Regen": ["REGENERATION", "You regenerate health over time", " "],
	"Leech": ["LIFESTEAL", "XP drops sometimes heal you", "% "],
	"FireResistance": ["RESISTANCE", "You take less damage from fire and hazards", "% "],
	"SoakDuration": ["SOAKING", "Being soaked shields you from fire longer", " "],
	"MoveSpeed": ["SPEED", "You move faster", "% "],
	"PickupRange": ["PICKUP RADIUS", "Collect tickets from further away", " "],
	"Interest": ["INTEREST", "Unspent tickets earn interest each wave", " "],
	"ChargeLinger": ["CURRENT", "Shock charge lingers on the ground", " "],
	"OverloadDamage": ["OVERLOAD", "Shocked enemies take extra damage", " "],
	"ChillPotency": ["CHILL", "Frozen enemies stay frozen longer", "% "],
	"ShatterDamage": ["SHATTER", "Frozen enemies shatter for more damage", " "],
	"Virulence": ["CONTAGION", "Dying enemies spread poison further", " "],
	"Duration": ["SHIFT", "Carts, rings and kegs stay out longer", "% "],
	"Cling": ["CLING", "Sticky ground holds enemies longer.", "% "],
}
const POOLS = [
	[["Damage", 5], ["AttackSpeed", 4], ["BurnDamage", 1], ["ChargeDamage", 1], ["FluidDepth", 10], ["AcidPotency", 10], ["MaxHealth", 6], ["Dodge", 3], ["Regen", 1], ["Leech", 2], ["FireResistance", 4], ["SoakDuration", 30], ["MoveSpeed", 3], ["PickupRange", 8], ["ChillPotency", 10], ["Duration", 15], ["Cling", 20]],
	[["Damage", 8], ["AttackSpeed", 6], ["CritChance", 3], ["BurnDamage", 2], ["ChargeDamage", 2], ["FluidDepth", 20], ["AcidPotency", 20], ["MaxHealth", 10], ["Armour", 1], ["Dodge", 5], ["Regen", 2], ["Leech", 3], ["FireResistance", 7], ["MoveSpeed", 5], ["OverloadDamage", 2], ["ChillPotency", 20], ["ShatterDamage", 2], ["Duration", 25], ["Cling", 35]],
	[["Damage", 12], ["AttackSpeed", 9], ["CritChance", 5], ["BlastRadius", 1], ["MaxHealth", 16], ["Armour", 2], ["Interest", 1], ["OilResidue", 1], ["ChargeLinger", 1], ["Virulence", 1]],
]

func levels() -> Array:
	var result := []
	var seen := {}
	while result.size()<4:
		var roll = rng.randi_range(0,99)
		var rarity = 0 if roll<60 else (1 if roll<90 else 2)
		var pool = POOLS[rarity]
		var pick = pool[rng.randi_range(0,pool.size()-1)]
		if seen.has(pick[0]): continue
		seen[pick[0]] = true
		var perk = PERKS[pick[0]]
		result.append({"key":pick[0],"amount":pick[1],"rarity":rarity,
			"title":"+"+str(pick[1])+perk[2]+perk[0],"description":perk[1]})
	return result

# Melee and spells centred on the wizard gain nothing from a crosshair.
const SELF_CAST = ["Sweep","Thrust","Aura","Orbit","Summon","Trap","Deployable","Trail","Thorns"]

# A fused slot can be aimed when either ingredient can.
static func aimable(slot) -> bool:
	return components(slot).any(func(spell): return spell!=B.FROST_CONTROL and B.SPELLS[spell].kind not in SELF_CAST)

func can_aim(i:int) -> bool:
	return i>=0 and i<held.size() and aimable(held[i]) and (i in aimed or -1 in aimed)

func toggle_aim(i:int):
	if not can_aim(i): return
	var hand = aimed.find(i)
	if hand>=0: aimed[hand] = -1
	else: aimed[aimed.find(-1)] = i

# Remove a slot, keep the other aimed spells on their buttons and return the
# button it used so a merged or fused replacement can inherit it.
func _drop(i:int) -> int:
	var hand = aimed.find(i)
	if hand>=0: aimed[hand] = -1
	held.remove_at(i)
	for j in aimed.size():
		if aimed[j]>i: aimed[j] -= 1
	return hand

func _put(slot:Vector2i,hand:int):
	held.append(slot)
	if hand>=0: aimed[hand] = held.size()-1

func grant(slot:Vector2i):
	var hand := -1
	while slot.y<5 and slot in held:
		var freed = _drop(held.find(slot))
		if hand<0: hand = freed
		slot.y += 1
	_put(slot,hand)

func receive(p,index:int) -> String:
	loot.append(index)
	var item = ITEMS[index]
	for key in item[3]: add(p,key,item[3][key])
	return item[0]+"  ·  "+item[1]

# Debug edits bypass prices, unlocks, merging and the normal six-slot limit.
# Keep the slot order so the other spells retain their aim buttons and timers.
func debug_spell(p,code:int,delta:int,timers:Array) -> bool:
	if code < -RECIPES.size() or code >= B.SPELLS.size(): return false
	var i := held.find_custom(func(slot): return slot.x==code)
	var tier:int = held[i].y if i>=0 else 0
	var target := tier+delta*(5 if code<0 else 1)
	if target<0 or target>5: return false
	if target==0:
		_drop(i)
		if i<timers.size(): timers.remove_at(i)
	elif i<0:
		held.append(Vector2i(code,target))
		if held.size()<=timers.size(): timers[held.size()-1] = 0.0
	else:
		held[i] = Vector2i(code,target)
	update_sets(p)
	return true

func debug_item(p,code:int,delta:int) -> bool:
	if code<0 or code>=ITEMS.size(): return false
	if delta>0:
		if loot.count(code)>=9: return false
		receive(p,code)
	else:
		if code not in loot: return false
		loot.erase(code)
		# Undo only this copy, leaving level rewards and set bonuses intact.
		for key in ITEMS[code][3]:
			add(p,key,-ITEMS[code][3][key])
			if stats[key]==0: stats.erase(key)
	return true

func add(p,key:String,amount:int):
	stats[key] = stats.get(key,0)+amount
	match key:
		"Damage": p.power += amount*0.01
		"AttackSpeed": p.haste += amount*0.01
		"MoveSpeed": p.speed_mult += amount*0.01
		"MaxHealth":
			p.max_hp += amount
			p.hp += amount

func settle_wave(p,heat:int):
	percent = floori((125 if heat>=2 else 100)*(1-0.005*p.ranks[P.LOYALTY]))
	var eligible = mini(tickets,price(50))
	interest += eligible*p.ranks[P.JAR]
	tickets += mini(eligible,floori(eligible*stats.get("Interest",0)/12.0)+floori(interest/100.0))
	interest %= 100

func open(p):
	rerolls = 0
	for key in history: history[key] = maxi(0,history[key]-1)
	for i in 4:
		if stock[i].get("sold",false): stock[i] = {}
	restock(p)

const KEYED = {1:[B.FIREBOLT],4:[B.ACID_SPRAY],23:[B.FIREBOLT],24:[B.ARC_LIGHTNING],
	25:[B.OIL_FLASK,B.TORNADO],26:[B.SENTRY,B.ONION_RING,B.BUSTED_KEG,B.FLAME_DEPLOYABLE,
	B.FROST_DEPLOYABLE,B.KINETIC_TRAP,B.FLAME_TRAP,B.STICKY_TRAP]}
const SCHOOL = {0:"Flame",1:"Flame",2:"Tide",3:"Storm",4:"Rot",5:"Tide",17:"Gristle",18:"Storm",19:"Storm",20:"Frost",21:"Frost",22:"Rot"}

func restock(p):
	var depth := schools(held)
	var owned := {}
	for slot in held:
		for spell in components(slot):
			owned[spell] = true
	for i in 4:
		if stock[i].get("locked",false) or stock[i].get("sold",false): continue
		stock[i] = {}
		var item = rng.randi_range(0,99)>=38
		var roll = rng.randi_range(0,99)
		var four = clampi(wave-8,0,8)
		var three = four+clampi((wave-3)*2,0,25)
		var tier = 4 if roll<four else (3 if roll<three else (2 if roll<three+mini(60,(wave-1)*6) else 1))
		if not item and held.size()==6 and not held.any(func(slot): return slot.x>=0 and slot.y==tier):
			item = rng.randi_range(0,99)<85
		var weights := PackedFloat32Array()
		for code in (ITEMS.size() if item else B.SPELLS.size()):
			if stock.any(func(row): return row.get("code",-1)==code and row.get("item",false)==item) or (not item and not p.usable(code)):
				weights.append(0)
				continue
			var pull = 0
			var divisor = 1
			if item:
				pull = depth.get(SCHOOL.get(code,""),0)
				if KEYED.has(code):
					if KEYED[code].any(func(key): return owned.has(key)): pull = 3
					else: divisor = 5
			else:
				for school in B.SPELLS[code].schools: pull += depth.get(school,0)
				if held.size()==6 and Vector2i(code,tier) not in held: divisor = 55
			var key = ~code if item else code
			weights.append(maxi(1,(24+8*mini(pull,3))/divisor/(1+history.get(key,0))))
		var code = rng.rand_weighted(weights)
		history[~code if item else code] = 2
		var cost = ITEMS[code][2] if item else COST[code]+9*(tier-1)
		stock[i] = {"code":code,"item":item,"tier":0 if item else tier,"price":price(cost),"locked":false}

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
				_drop(i)
		"fuse":
			if i not in recipes(): return
			var hand := -1
			for spell in RECIPES[i].slice(1):
				var freed = _drop(held.find(Vector2i(spell,5)))
				if hand<0: hand = freed
			_put(Vector2i(-1-i,5),hand)
		"lock","buy":
			if i<0 or i>=4 or not stock[i].has("code"): return
			var row = stock[i]
			if action=="lock":
				row.locked = not row.locked
				return
			if tickets<row.price: return
			if row.get("item",false):
				receive(p,row.code)
			else:
				var slot = Vector2i(row.code,row.tier)
				if held.size()>=6 and slot not in held: return
				grant(slot)
			tickets -= row.price
			stock[i] = {"sold":true}
	update_sets(p)

func view(p) -> Dictionary:
	var sales := []
	for i in held.size(): sales.append(sale(i,p.ranks))
	return {"held":held,"aimed":aimed,"stock":stock,"bank":tickets,"roll":reroll_cost(p.ranks),
		"sales":sales,"recipes":recipes(),"loot":loot}

const SETS = {
	"Kinetic":[{"ShatterDamage":4},{"ShatterDamage":6,"Damage":8}],
	"Flame":[{"BurnDamage":2},{"BurnDamage":3,"OilResidue":1}],
	"Tide":[{"FluidDepth":25},{"FluidDepth":40,"SoakDuration":60}],
	"Storm":[{"ChargeDamage":3},{"ChargeDamage":4,"ChargeLinger":1}],
	"Sticky":[{"Cling":30},{"Cling":50,"Damage":6}],
	"Frost":[{"ChillPotency":25},{"ChillPotency":40,"ShatterDamage":4}],
	"Rot":[{"Virulence":1},{"Virulence":2,"AcidPotency":20}],
	"Gristle":[{"Leech":4},{"Leech":6,"MaxHealth":10}],
}
var bonuses := {}

static func schools(slots:Array) -> Dictionary:
	var depth := {}
	for slot in slots:
		for spell in components(slot):
			for school in B.SPELLS[spell].schools: depth[school] = depth.get(school,0)+1
	return depth

func update_sets(p):
	var depth = schools(held)
	var next := {}
	for school in depth:
		if depth[school]<2: continue
		var effects = SETS[school][mini(depth[school],3)-2]
		for key in effects: next[key] = next.get(key,0)+effects[key]
	for key in bonuses:
		add(p,key,-bonuses[key])
		if stats[key]==0: stats.erase(key)
	for key in next: add(p,key,next[key])
	bonuses = next

# Pick-1-of-3 level-up cards for the continuous run loop:
# combines Master Fusions, Spell unlocks / +1 Tier upgrades, and chunky stat tomes.
# Each wizard gets a few level-up rerolls a run. Only their own rerolls raise
# their price, so nobody can drain the squad's tickets or price out a teammate.
const REROLL_LIMIT := 5
const REROLL_STEP := 5
var level_rerolls := 0

static func level_reroll_cost(used:int,ranks) -> int:
	return roundi(REROLL_STEP*(used+1)*(1-0.01*ranks[P.REGULARS]))

# What an absent player gets: a better version of a spell they own, else a stat.
# New spells take a slot and fusions spend ingredients, so leave those alone.
static func safe_choice(pool:Array) -> int:
	for i in pool.size():
		if pool[i].kind=="spell" and pool[i].upgrade: return i
	for i in pool.size():
		if pool[i].kind=="stat": return i
	return 0

# A reroll passes the old cards as avoid. An available fusion stays on offer.
func level_choices(p,avoid:=[]) -> Array:
	var result := []
	var seen_spells := {}
	var seen_perks := {}
	for card in avoid:
		if card.kind=="spell": seen_spells[card.code] = true
		elif card.kind=="stat": seen_perks[card.key] = true
	var avail_recipes := recipes()
	if not avail_recipes.is_empty():
		var rid:int = avail_recipes[0]
		result.append({
			"kind": "fusion",
			"recipe": rid,
			"rarity": 3,
			"title": RECIPES[rid][0],
			"description": "Fuse Tier 5 spells into a Master Spell!",
		})
	# Offer up to 2 spell cards (upgrade owned < T5 or unlock new spell if < 6 slots).
	var spell_target := 2 if result.is_empty() else 1
	for _s in spell_target:
		var card := _roll_spell_card(p, seen_spells)
		if not card.is_empty():
			seen_spells[card.code] = true
			result.append(card)
	# Fill remaining slots (up to 3 total) with chunky stat tomes.
	while result.size() < 3:
		var roll = rng.randi_range(0, 99)
		var card := _stat_card(0 if roll < 45 else (1 if roll < 82 else 2), 1.4, seen_perks)
		if not card.is_empty(): result.append(card)
	return result

# A charged shrine deals three stats, never Standard. A golden one doubles up.
func boon_choices(golden:bool,avoid:=[]) -> Array:
	var seen := {}
	for card in avoid: seen[card.key] = true
	var result := []
	while result.size() < 3:
		var card := _stat_card(2 if golden or rng.randi_range(0,99)<30 else 1, 2.0 if golden else 1.4, seen)
		if not card.is_empty(): result.append(card)
	return result

func _stat_card(rarity:int,boost:float,seen:Dictionary) -> Dictionary:
	var pool = POOLS[rarity]
	var pick = pool[rng.randi_range(0, pool.size() - 1)]
	if seen.has(pick[0]): return {}
	seen[pick[0]] = true
	var perk = PERKS[pick[0]]
	var amt:int = maxi(pick[1], roundi(pick[1] * boost))
	return {
		"kind": "stat",
		"key": pick[0],
		"amount": amt,
		"rarity": rarity,
		"title": "+" + str(amt) + perk[2] + perk[0],
		"description": perk[1],
	}

func _roll_spell_card(p, seen_spells:Dictionary) -> Dictionary:
	var depth := schools(held)
	var upgradeable := []
	for i in held.size():
		var s:Vector2i = held[i]
		if s.x >= 0 and s.y < 5 and not seen_spells.has(s.x):
			upgradeable.append(i)
	var can_add_new := held.size() < 6
	var want_upgrade := not upgradeable.is_empty() and (not can_add_new or rng.randf() < (0.45 if held.size() < 4 else 0.72))
	if want_upgrade:
		var idx:int = upgradeable[rng.randi_range(0, upgradeable.size() - 1)]
		var s:Vector2i = held[idx]
		var next_tier := mini(5, s.y + 1)
		return {
			"kind": "spell",
			"code": s.x,
			"tier": next_tier,
			"slot_index": idx,
			"upgrade": true,
			"rarity": clampi(next_tier - 1, 0, 3),
			"title": B.SPELLS[s.x].title + "  T" + str(next_tier),
			"description": B.hint(s.x)[1],
		}
	if not can_add_new:
		return {}
	var owned := {}
	for s in held:
		if s.x >= 0: owned[s.x] = true
	var weights := PackedFloat32Array()
	var any_valid := false
	for code in B.SPELLS.size():
		if seen_spells.has(code) or owned.has(code) or (p != null and not p.usable(code)):
			weights.append(0.0)
			continue
		any_valid = true
		var pull := 0
		for school in B.SPELLS[code].schools:
			pull += depth.get(school, 0)
		weights.append(24.0 + 10.0 * mini(pull, 3))
	if not any_valid:
		return {}
	var code:int = rng.rand_weighted(weights)
	return {
		"kind": "spell",
		"code": code,
		"tier": 1,
		"slot_index": -1,
		"upgrade": false,
		"rarity": 0,
		"title": B.SPELLS[code].title,
		"description": B.hint(code)[1],
	}

func apply_choice(p, choice:Dictionary) -> String:
	var kind:String = choice.get("kind", "stat")
	match kind:
		"fusion":
			var rid:int = choice.recipe
			if rid in recipes():
				var hand := -1
				for sp in RECIPES[rid].slice(1):
					var freed = _drop(held.find(Vector2i(sp, 5)))
					if hand < 0: hand = freed
				_put(Vector2i(-1 - rid, 5), hand)
				update_sets(p)
				return "Fused " + RECIPES[rid][0] + "!"
		"spell":
			var code:int = choice.code
			if choice.get("upgrade", false):
				var idx := -1
				for i in held.size():
					if held[i].x == code and held[i].y < 5:
						idx = i
						break
				if idx >= 0:
					var next_slot := Vector2i(code, held[idx].y + 1)
					var hand := _drop(idx)
					while next_slot.y < 5 and next_slot in held:
						var freed = _drop(held.find(next_slot))
						if hand < 0: hand = freed
						next_slot.y += 1
					_put(next_slot, hand)
					update_sets(p)
					return B.SPELLS[code].title + " → T" + str(next_slot.y)
			if held.size() < 6:
				grant(Vector2i(code, choice.get("tier", 1)))
				update_sets(p)
				return B.SPELLS[code].title
		_:
			add(p, choice.key, choice.amount)
			return choice.title
	return ""

func roll_item(p, rare_only:bool = false) -> int:
	var depth := schools(held)
	var owned := {}
	for s in held:
		for sp in components(s): owned[sp] = true
	var weights := PackedFloat32Array()
	for code in ITEMS.size():
		if rare_only and ITEMS[code][2] < 12:
			weights.append(0.0)
			continue
		var pull:int = depth.get(SCHOOL.get(code, ""), 0)
		var divisor := 1.0
		if KEYED.has(code):
			if KEYED[code].any(func(k): return owned.has(k)): pull = 3
			else: divisor = 4.0
		weights.append(maxf(1.0, (24.0 + 8.0 * mini(pull, 3)) / divisor))
	return rng.rand_weighted(weights)

func upgrade_best_spell(p) -> String:
	var avail := recipes()
	if not avail.is_empty():
		return apply_choice(p, {"kind": "fusion", "recipe": avail[0]})
	var recipe_spells := {}
	for r in RECIPES:
		recipe_spells[r[1]] = true
		recipe_spells[r[2]] = true
	var best_idx := -1
	var best_score := -1
	for i in held.size():
		var s:Vector2i = held[i]
		if s.x < 0 or s.y >= 5: continue
		var score := s.y * 10 + (5 if recipe_spells.has(s.x) else 0)
		if score > best_score:
			best_score = score
			best_idx = i
	if best_idx >= 0:
		var s:Vector2i = held[best_idx]
		return apply_choice(p, {"kind": "spell", "code": s.x, "tier": s.y + 1, "upgrade": true})
	add(p, "Damage", 15)
	return "+15% Spell Damage"
