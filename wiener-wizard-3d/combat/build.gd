extends RefCounted

# Stable art/debug index. Name, description, chest rarity, effects.
const ITEMS = [
	["Lighter Fluid", "+2 burn damage per tick", 0, {"BurnDamage": 2}],
	["Greasy Chili", "+5% power. Chili Blast also lays oil.", 3, {"OilResidue": 1, "Damage": 5}],
	["Big Gulp", "+30% cast fluid depth", 2, {"FluidDepth": 30}],
	["Tin Foil", "+3 shock damage per tick", 2, {"ChargeDamage": 3}],
	["Double Ferment", "+35% poison depth and damage", 2, {"AcidPotency": 35}],
	["Cooler Ice", "+1s soak duration, +12% fire resistance", 1, {"SoakDuration": 60, "FireResistance": 12}],
	["On A Rail!", "+7% move speed", 2, {"MoveSpeed": 7}],
	["All Beef", "+14 max health", 1, {"MaxHealth": 14}],
	["Free Coffee", "+9% cast speed", 2, {"AttackSpeed": 9}],
	["Overstuffed", "+1 m impact radius", 2, {"BlastRadius": 1}],
	["Tongs", "+0.8 m pickup reach", 0, {"PickupRange": 8}],
	["Tip Jar", "+1 ticket per elite defeated by the squad.", 3, {"EliteTickets": 1}],
	["Sharp Cheddar", "+10% spell power", 2, {"Damage": 10}],
	["Perfect Sear", "+5% crit chance", 2, {"CritChance": 5}],
	["Stale Bun", "+1 armor", 1, {"Armour": 1}],
	["Slippery", "+5% dodge", 2, {"Dodge": 5}],
	["Mystery Meat", "+2 health every ten seconds", 1, {"Regen": 2}],
	["Bite Back", "+4% chance to heal 1 HP on XP drops", 2, {"Leech": 4}],
	["Static Cling", "Current lasts longer on connected pools", 2, {"ChargeLinger": 1}],
	["Electric Pickle", "+5% cast speed. Shock Mustard deals +3 on charged foes.", 2, {"OverloadDamage": 3, "AttackSpeed": 5}],
	["Freezer Burn", "+25% chill duration", 2, {"ChillPotency": 25}],
	["Crushed Ice", "+5% crit chance and +4 shatter damage.", 2, {"ShatterDamage": 4, "CritChance": 5}],
	["Outbreak", "Poison spreads further", 3, {"Virulence": 1}],
	["Grease Seeker", "+6% power. Auto Chili Blast seeks oily foes.", 2, {"OilSense": 1, "Damage": 6}],
	["Soak Seeker", "+6% power. Auto Shock Mustard seeks wet foes.", 2, {"StormSense": 1, "Damage": 6}],
	["Crowd Pleaser", "+6% power. Auto grease and grinders seek crowds.", 2, {"Volley": 1, "Damage": 6}],
	["Overtime", "+25% duration for constructs and allies", 2, {"Duration": 25}],
]
const Tomes = preload("tomes.gd")
var tomes := Tomes.new()
var offered_partner := false
var discovery_count := 0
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
var loot := []
var chests_opened := 0
var rng := RandomNumberGenerator.new()

static func item_rarity(code:int) -> int:
	if code < 0 or code >= ITEMS.size(): return 0
	return ITEMS[code][2]

static func item_info(code:int) -> Dictionary:
	var item = ITEMS[code]
	return {
		"kind": "item",
		"code": code,
		"rarity": item_rarity(code),
		"title": item[0],
		"description": item[1],
	}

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

# Debug edits bypass unlocks, merging and the normal six-slot limit.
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
			if p.hp>0: p.hp = clampf(p.hp+amount,1.0,p.max_hp)

const KEYED = {1:[B.FIREBOLT],4:[B.ACID_SPRAY],23:[B.FIREBOLT],24:[B.ARC_LIGHTNING],
	25:[B.OIL_FLASK,B.TORNADO],26:[B.SENTRY,B.ONION_RING,B.BUSTED_KEG,B.FLAME_DEPLOYABLE,
	B.FROST_DEPLOYABLE,B.KINETIC_TRAP,B.FLAME_TRAP,B.STICKY_TRAP]}
const SCHOOL = {0:"Flame",1:"Flame",2:"Tide",3:"Storm",4:"Rot",5:"Tide",17:"Gristle",18:"Storm",19:"Storm",20:"Frost",21:"Frost",22:"Rot"}

static func components(slot) -> Array:
	return [slot.x] if slot.x>=0 else RECIPES[-1-slot.x].slice(1)

static func label(slot) -> String:
	return B.SPELLS[slot.x].title+"  T"+str(slot.y) if slot.x>=0 else RECIPES[-1-slot.x][0]

func recipes() -> Array:
	var available := []
	for i in RECIPES.size():
		var pair = RECIPES[i]
		if Vector2i(-1-i,5) not in held and Vector2i(pair[1],5) in held and Vector2i(pair[2],5) in held:
			available.append(i)
	return available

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
	# Apply the net change once, including when reordering an unchanged set.
	for key in bonuses:
		if key not in next:
			add(p,key,-bonuses[key])
			if stats[key]==0: stats.erase(key)
	for key in next:
		var difference:int = next[key]-bonuses.get(key,0)
		if difference: add(p,key,difference)
	bonuses = next

# Pick-1-of-3 level-up cards for the continuous run loop:
# combines Master Fusions, Spell unlocks / +1 Tier upgrades, and chunky stat tomes.
# Each wizard gets a few level-up rerolls a run. Only their own rerolls raise
# their price, so nobody can drain the squad's tickets or price out a teammate.
const REROLL_LIMIT := 5
const REROLL_STEP := 5
var level_rerolls := 0

static func level_reroll_cost(used:int,ranks) -> int:
	return maxi(0,REROLL_STEP*(used+1)-ranks[P.REGULARS])

# A timeout never commits an empty slot or consumes recipe ingredients.
static func safe_choice(pool:Array) -> int:
	for kind in ["spell","tome","stat"]:
		for i in pool.size():
			if pool[i].kind==kind and (kind=="stat" or pool[i].get("upgrade",false)): return i
	return -1

# Interactions available before a fusion. Keep the edges symmetric so either
# half of a pairing can be a starter, and respect the player's active book.
const PAIRS = [
	[B.STONE_SHOT,B.SNOWBALL],[B.FIREBOLT,B.OIL_FLASK],[B.ARC_LIGHTNING,B.BRINE_BOLT],
	[B.ARC_LIGHTNING,B.ACID_SPRAY],[B.FIREBOLT,B.SQUEEZE_BOTTLE],
	[B.SNOWBALL,B.KINETIC_PIERCE],[B.SNOWBALL,B.CLEAVE],[B.OIL_FLASK,B.FLAME_SWEEP],
	[B.ARC_LIGHTNING,B.BUSTED_KEG],[B.OIL_FLASK,B.NACHO_PUMP],
]

func partners(only:=-1) -> Array:
	var mates := []
	for s in held:
		if only>=0 and s.x!=only: continue
		for pair in PAIRS:
			if s.x in pair: mates.append(pair[1-pair.find(s.x)])
	return mates

func _partner_hint(code:int) -> String:
	for pair in PAIRS:
		if code not in pair: continue
		var mate:int = pair[1-pair.find(code)]
		if not held.any(func(s): return s.x==mate): continue
		var other:String = B.SPELLS[mate].title
		if B.SNOWBALL in pair:
			return "Chill a group for %s to shatter."%other if code==B.SNOWBALL else "Shatter foes chilled by Snow Cone."
		if B.ARC_LIGHTNING in pair:
			return "Electrify pools left by %s."%other if code==B.ARC_LIGHTNING else "Leave pools for Shock Mustard to electrify."
		return "Light the fuel from %s."%other if code in [B.FIREBOLT,B.FLAME_SWEEP,B.NACHO_PUMP] else "Lay fuel for %s to ignite."%other
	return B.hint(code)[1]

func level_choices(p,avoid:=[]) -> Array:
	var result := []
	var seen := {}
	for card in avoid:
		if card.kind=="spell": seen[card.code] = true
	var available := recipes()
	if available:
		for card in avoid:
			if card.kind=="fusion" and available.size()>1: available.erase(card.recipe)
		var rid:int = available[0]
		result.append({"kind":"fusion","recipe":rid,"rarity":3,
			"title":RECIPES[rid][0],"description":"Fuse two tier 5 spells and free a slot."})
	# Prefer an upgrade and a discovery. A fusion takes the discovery spot.
	# Two or more shrines between levels can queue multiple first upgrades.
	var spell_cards := 1 if avoid.is_empty() and tomes.pending.size()>=2 else 2
	while result.size()<spell_cards:
		var card := _roll_spell_card(p,seen,result.is_empty() or not available.is_empty(),avoid.is_empty())
		if card.is_empty(): break
		seen[card.code] = true
		result.append(card)
	tomes.fill(self,result,avoid)
	return result

func boon_choices(golden:bool,avoid:=[]) -> Array:
	var result := []
	tomes.fill(self,result,avoid,true,golden)
	return result

func _roll_spell_card(p,seen_spells:Dictionary,upgrade_first:bool,fresh:bool) -> Dictionary:
	var upgradeable := []
	var owned := {}
	for i in held.size():
		var slot:Vector2i = held[i]
		owned[slot.x] = true
		if slot.x>=0 and slot.y<5 and not seen_spells.has(slot.x): upgradeable.append(i)
	var candidates := []
	if held.size()<6:
		for code in B.SPELLS.size():
			if seen_spells.has(code) or owned.has(code) or (p!=null and not p.usable(code)): continue
			candidates.append(code)
	if upgradeable and (upgrade_first or candidates.is_empty()):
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
	if candidates.is_empty(): return {}
	var starter:int = P.HEROES[p.hero][1] if p and p.get("hero")!=null else -1
	var mates := partners(starter)
	var valid := candidates.filter(func(code): return code in mates)
	if not valid and starter>=0:
		mates = partners()
		valid = candidates.filter(func(code): return code in mates)
	if fresh:
		discovery_count += 1
		if not offered_partner and valid and (discovery_count>=2 or rng.randf()<0.5):
			candidates = valid
	var depth := schools(held)
	var weights := PackedFloat32Array()
	for code in candidates:
		var pull := 0
		for school in B.SPELLS[code].schools: pull += depth.get(school,0)
		weights.append(24.0+10.0*mini(pull,3))
	var code:int = candidates[rng.rand_weighted(weights)]
	if fresh and code in valid: offered_partner = true
	return {
		"kind": "spell",
		"code": code,
		"tier": 1,
		"slot_index": -1,
		"upgrade": false,
		"rarity": 0,
		"title": B.SPELLS[code].title,
		"description": _partner_hint(code),
	}

func apply_choice(p, choice:Dictionary) -> String:
	var kind:String = choice.get("kind", "stat")
	match kind:
		"tome":
			var id:int = choice.code
			if tomes.ranks.get(id,0)!=choice.old: return ""
			if not tomes.change(p,id,choice.rank-choice.old): return ""
			if choice.extra: add(p,"Damage",6)
			return choice.title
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

# Only grant a specialty when an actual cast can use it. A fusion is
# its own spell and does not necessarily run its ingredients' cast paths.
func _item_sources() -> Dictionary:
	var sources := {}
	for slot in held:
		sources[slot.x] = true
		if slot.x<0: continue
		var info = B.SPELLS[slot.x]
		sources[info.schools[0]] = true
		if info.schools[0]=="Flame" and slot.x not in [B.OIL_FLASK,B.NACHO_PUMP,B.BACKSPLASH]:
			sources["burn"] = true
		if slot.x in B.SHATTERS: sources["shatter"] = true
		if info.kind in ["Beam","Orbit","Summon","Deployable","Drift","Trap"]:
			sources["construct"] = true
	return sources

func item_eligible(code:int,p,s:Dictionary) -> bool:
	var wet:bool = B.BRINE_BOLT in s or B.BUSTED_KEG in s or B.TIDE_BOUNCE in s or B.ACID_SPRAY in s or -2 in s or (p and p.get("hero")==4)
	match code:
		0: return "burn" in s or -1 in s
		1: return B.FIREBOLT in s and not stats.has("OilResidue")
		2: return B.OIL_FLASK in s or B.BRINE_BOLT in s or B.ACID_SPRAY in s or B.BACKSPLASH in s
		3: return "Storm" in s or -2 in s or -6 in s
		4: return B.ACID_SPRAY in s
		5: return stats.get("FireResistance",0)<35
		9: return B.FIREBOLT in s or B.SNOWBALL in s or item_eligible(2,p,s)
		11: return false # Tip Jar is a permanent power. Keep this ID for debug loadouts.
		13: return stats.get("CritChance",0)<100
		15: return stats.get("Dodge",0)+(0.5*p.ranks[P.APRON] if p and p.get("ranks") else 0)<80
		17: return stats.get("Leech",0)<100
		18: return ("Storm" in s and wet) or -2 in s
		19: return B.ARC_LIGHTNING in s
		20: return "Frost" in s
		21: return ("Frost" in s and "shatter" in s) or -3 in s
		22: return "Rot" in s or -5 in s
		23:
			var fuel := stats.has("OilResidue") or B.OIL_FLASK in s or B.FRYER in s or B.BACKSPLASH in s
			return not stats.has("OilSense") and B.FIREBOLT in s and fuel
		24: return not stats.has("StormSense") and B.ARC_LIGHTNING in s and wet
		25: return not stats.has("Volley") and (B.OIL_FLASK in s or B.TORNADO in s)
		26: return "construct" in s or -4 in s
	return code>=0 and code<ITEMS.size()

func roll_item(p, rare_only:bool = false, exclude:=-1) -> int:
	var sources := _item_sources()
	var weights := PackedFloat32Array()
	for code in ITEMS.size():
		if code==exclude or (rare_only and item_rarity(code)<2) or not item_eligible(code,p,sources):
			weights.append(0.0)
			continue
		# Diminish repeats without banning useful stacks.
		var weight := 3.0 if code in [8,12,13] else (2.0 if code in SCHOOL or code in KEYED else 1.5)
		weights.append(weight/(1+loot.count(code)))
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
