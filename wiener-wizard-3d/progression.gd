extends RefCounted

const B = preload("res://combat/spellbook.gd")
const SAVE = "user://progress.cfg"
# The first five slots match mobile sim/src/character.rs. Append only, since
# profiles and peers use the index. Names also key lifetime records.
# Name, starting spell, badge, perk, rigged model.
const HEROES = [
	["Frank", B.STONE_SHOT, "", "", "wyatt_wiener"],
	["The Brat", B.ACID_SPRAY, "", "+30% pool duration, −10% speed", "the_brat"],
	["Hot Dog", B.FIREBOLT, "Pyromancer", "+2 burn damage, −14 health", "chili_dog"],
	["Chilly Dog", B.SNOWBALL, "WintersGrip", "+5 shatter damage, −8% speed", "burnt_ranger"],
	["Raw Dog", B.ARC_LIGHTNING, "TheDeepEnd", "Soaks foes, leaves a wet trail, slides easily, +25% fire damage taken", "raw_dog"],
	["Corndog", B.SKEWER, "SkewerKey", "", "corndog"],
	["Foot Long", B.ROLLER, "FootLong", "", "foot_long"],
	["Texas Tommy", B.NACHO_PUMP, "FullSteam", "", "texas_tommy"],
	["Danger Dog", B.FLAME_BOMB, "FlameBombKey", "", "danger_dog"],
	["Pylsur", B.FROST_SWEEP, "FrostSweepKey", "", "pylsur"],
	["Sled Dog", B.FROST_PIERCE, "OnARoll", "", "sled_dog"],
	["Hipster", B.DOUBLE_SHOT, "StandingOrder", "", "hipster"],
	["KC", B.KINETIC_STRIKE, "FirstBlood", "", "kc"],
	["Coney", B.SENTRY, "Hoarder", "", "coney"],
	["Lil’ Smokie", B.FLAME_RANGED, "WaveTen", "", "lil_smokie"],
	["Detroit", B.FLAME_DEPLOYABLE, "FlameDeployableKey", "", "detroit"],
	["The Michigan", B.FROST_DEPLOYABLE, "FrostDeployableKey", "", "the_michigan"],
	["Sonoran", B.FLAME_ON_HIT, "FlameOnHitKey", "", "sonoran"],
	["Dodger Dog", B.RICOCHET, "RicochetKey", "", "dodger_dog"],
	["K-Dog", B.FLAME_BEAM, "StormRangedKey", "", "kdog"],
	["Ina Pickle", B.TIDE_BOUNCE, "TideBounceKey", "", "ina_pickle"],
	["The Big Kielbowski", B.GUTTER_BALL, "WellDone", "", "the_big_kielbowski"],
	["The Wurst", B.BLOOD_PRICE, "BloodPriceKey", "", "the_wurst"],
	["Ash Ketchup", B.STORM_RANGED, "FlameBeamKey", "", "ash_ketchup"],
	["Barbie Q", B.FLAME_SWEEP, "FlameSweepKey", "", "barbie_q"],
	["Anne Chovie", B.FROST_BOMB, "BossKiller", "", "anne_chovie"],
	["The Dogfather", B.TORNADO, "Butcher", "", "the_dogfather"],
	["Old Dog", B.ROT_RANGED, "Veteran", "", "old_dog"],
	["Top Dog", B.STORM_STRIKE, "Survivor", "", "top_dog"],
	["Paul Bunyan", B.GRISTLE_SWEEP, "GristleSweepKey", "", "paul_bunyan"],
	["Sir Linksalot", B.KINETIC_PIERCE, "KineticPierceKey", "", "linksalot"],
	["Bun DMC", B.STORM_PIERCE, "Stormcaller", "", "bun_dmc"],
	["Attila the Bun", B.CLEAVE, "GristleTankKey", "", "attila_the_bun"],
	["Chili con Carnage", B.FLAME_VOLLEY, "FlameVolleyKey", "", "chili_con_carnage"],
	["Frank N. Furter", B.STORM_BOMB, "StormBeamKey", "", "frank_n_furter"],
	["Moldy Wizard", B.ROT_AURA, "RotAuraKey", "", "moldy_wizard"],
	["Jerky Jerome", B.KILL_STREAK, "KillStreakKey", "", "jerky_jerome"],
]
# Shared by host combat, item offers and movement prediction. Each rig can
# combine periodic effects with independent modifiers to normal rules.
const PASSIVES = {
	"raw_dog": {
		"soak_radius":4.0, "trail_radius":0.5,
		"grip":14.0, "ice_grip":7.0, "fire_taken":1.25,
	},
}
const NO_PASSIVES = {}

static func passives(hero) -> Dictionary:
	if hero==null: return NO_PASSIVES
	return PASSIVES.get(HEROES[hero][4],NO_PASSIVES)

# Per-level gains use the same units as items. Rates are keyed by the rig
# so renaming a wizard doesn't change their progression.
const GROWTH_LABELS = {
	"Damage":"% damage", "AttackSpeed":"% cast speed", "MoveSpeed":"% move speed",
	"MaxHealth":" max HP", "CritChance":"% crit chance", "FamilySize":"% spell size",
	"AcidPotency":"% poison power", "FluidDepth":"% pool depth", "Duration":"% duration",
	"BurnDamage":" burn damage", "ChargeDamage":" shock damage", "Regen":" HP per 10s",
}
static var growth := {}

static func gains(index:int) -> Dictionary:
	var key:String = HEROES[index][4]
	if not growth.has(key):
		var row:Dictionary = B.Balance.sheet("growth").get(key,{})
		var amounts := {}
		for prefix in ["","second_"]:
			var stat:String = row.get(prefix+"stat","")
			if prefix and stat=="" and row.get("second_amount","")=="": continue
			var amount := B.Balance.number("growth",key,prefix+"amount")
			if stat not in GROWTH_LABELS or stat in amounts or amount<=0:
				B.Balance.problems.append("growth.csv, %s: invalid or duplicate gain %s" % [key,stat])
				continue
			amounts[stat] = amount
		growth[key] = amounts
	return growth[key]

static func growth_text(index:int) -> String:
	var parts := PackedStringArray()
	var amounts := gains(index)
	for stat in amounts:
		parts.append("+%s%s"%[B.Balance.tidy(amounts[stat]),GROWTH_LABELS[stat]])
	return "  ·  ".join(parts)

# Badge name, counter(s), target, objective. Class counters sum all member spells.
const BADGES = {
	"FrostRangedKey": ["Chill Familiar Key", "Summon", 200, "Kill 200 enemies with summons"],
	"RotRangedKey": ["Rot Familiar Key", "Summon", 120, "Kill 120 enemies with summons"],
	"FlameRangedKey": ["Fire Familiar Key", "storm_ranged", 60, "Kill 60 enemies with the Shock Familiar"],
	"FermentKey": ["Ferment Key", "acid_spray", 300, "Kill 300 enemies with the Expired Kraut"],
	"BloodPriceKey": ["Blood Price Key", "kills", 1200, "Kill 1,200 enemies"],
	"KillStreakKey": ["Hot Streak Key", "wave", 8, "Survive 3 min 30 s"],
	"StickyControlKey": ["Sticky Situation Key", "fryer", 200, "Kill 200 enemies with The Vat"],
	"GristleAuraKey": ["Meat Sweats Key", "raised", 30, "Stand up 30 allies"],
	"FrostAuraKey": ["The Walk-In Key", "fryer", 100, "Kill 100 enemies with The Vat"],
	"FrostStrikeKey": ["Ice Strike Key", "Strike", 160, "Kill 160 enemies with a strike"],
	"StormStrikeKey": ["Shock Strike Key", "Strike", 80, "Kill 80 enemies with a strike"],
	"StickyTrapKey": ["Sticky Trap Key", "kinetic_trap flame_trap", 160, "Kill 160 enemies with Snap Trap or Chili Trap"],
	"FlameTrapKey": ["Chili Trap Key", "kinetic_trap", 80, "Kill 80 enemies with Snap Trap"],
	"StormBeamKey": ["Shock Beam Key", "flame_beam", 160, "Kill 160 enemies with Chili Beam"],
	"FrostDeployableKey": ["Ice Box Key", "sentry flame_deployable", 80, "Kill 80 enemies with Condiment Cart or Chili Pot"],
	"FlameDeployableKey": ["Chili Pot Key", "sentry", 100, "Kill 100 enemies with the Condiment Cart"],
	"GristleOnHitKey": ["Blood Burst Key", "flame_on_hit frost_on_hit", 160, "Kill 160 enemies with Jalapeño Popper or Chill Burst"],
	"FrostOnHitKey": ["Chill Burst Key", "flame_on_hit", 80, "Kill 80 enemies with Jalapeño Popper"],
	"FlameOnHitKey": ["Jalapeño Popper Key", "firebolt", 100, "Kill 100 enemies with Chili Blast"],
	"StormBombKey": ["Shock Bomb Key", "Explosive", 240, "Kill 240 enemies with an explosive"],
	"RotBombKey": ["Rot Bomb Key", "Explosive", 160, "Kill 160 enemies with an explosive"],
	"FrostBombKey": ["Ice Bomb Key", "Explosive", 80, "Kill 80 enemies with an explosive"],
	"FlameBombKey": ["Chili Bomb Key", "firebolt", 200, "Kill 200 enemies with the Chili Blast"],
	"FlameVolleyKey": ["Extra Chili Key", "acid_spray", 120, "Kill 120 enemies with the Expired Kraut"],
	"StickyBounceKey": ["Gum Ball Key", "Bounce", 160, "Kill 160 enemies with a bounce"],
	"TideBounceKey": ["Brine Ball Key", "Bounce", 80, "Kill 80 enemies with a bounce"],
	"FrostPierceKey": ["Icicle Key", "Pierce", 160, "Kill 160 enemies with a pierce"],
	"StormPierceKey": ["Shock Spear Key", "Pierce", 80, "Kill 80 enemies with a pierce"],
	"FlameSweepKey": ["Flame Cleave Key", "Sweep", 320, "Kill 320 enemies with a cleave"],
	"RotAuraKey": ["The Stink Key", "acid_spray", 200, "Kill 200 enemies with the Expired Kraut"],
	"FrostControlKey": ["Flash Freeze Key", "snowball", 220, "Kill 220 enemies with Snow Cone"],
	"StickyThrustKey": ["Taffy Pull Key", "Thrust", 80, "Kill 80 enemies with Shish Kebab or Taffy Pull"],
	"GristleSweepKey": ["Blood Cleave Key", "Sweep", 160, "Kill 160 enemies with Cleave, Chill Cleave, Blood Cleave, or Flame Cleave"],
	"FrostSweepKey": ["Chill Cleave Key", "Sweep", 80, "Kill 80 enemies with Cleave, Chill Cleave, Blood Cleave, or Flame Cleave"],
	"StormRangedKey": ["Shock Familiar Key", "sentry", 150, "Kill 150 enemies with Condiment Cart"],
	"GristleTankKey": ["Beefcake Key", "necromancy", 100, "Kill 100 enemies with the Blood Sausage"],
	"FlameBeamKey": ["Chili Beam Key", "firebolt", 150, "Kill 150 enemies with the Chili Blast"],
	"RicochetKey": ["Pinball Pretzel Key", "stone_shot", 250, "Kill 250 enemies with the Pretzel Bite"],
	"KineticPierceKey": ["Pretzel Pierce Key", "stone_shot", 120, "Kill 120 enemies with the Pretzel Bite"],
	"SkewerKey": ["Shish Kebab Key", "kills", 300, "Kill 300 enemies"],
	"FirstBlood": ["Amuse-Bouche", "kills", 1, "Kill your first enemy"],
	"WaveTen": ["Half-Smoke", "wave", 10, "Survive 4 min 30 s"],
	"Survivor": ["Uneaten", "wins", 1, "Defeat The Cook"],
	"BossKiller": ["Whopper", "boss", 1, "Bring down a boss"],
	"Pyromancer": ["Flame Broiled", "fire", 500, "500 kills by fire"],
	"Stormcaller": ["Shock Value", "arc_lightning", 250, "250 kills by lightning and shock"],
	"Alchemist": ["Health Code Violation", "acid_spray poison", 250, "250 kills by rot and poison"],
	"WintersGrip": ["Served Cold", "snowball", 150, "150 kills with ice"],
	"Hoarder": ["Big Tipper", "tickets", 5000, "Earn 5000 tickets over a lifetime"],
	"Veteran": ["Repeat Customer", "runs", 10, "Start ten runs"],
	"OnARoll": ["On A Roll", "distance", 4000, "Travel 4 km"],
	"FullSteam": ["Boiling Point", "boiled", 10, "Boil away 10 m² of water"],
	"TheDeepEnd": ["The Deep End", "water", 4, "Cover 4 m² of ground with water at once"],
	"WellDone": ["Well Done", "hits", 300, "Take 300 hits"],
	"FootLong": ["Foot Long", "distance", 12000, "Travel 12 km"],
	"StandingOrder": ["Standing Order", "still", 180, "Stand still for a total of 3 minutes"],
	"Butcher": ["The Butcher", "blood", 30000, "Soak 30,000 m² of ground in blood"],
	"Meat": ["Blood Sausage Mastery", "necromancy", 60, "Kill 60 enemies with Blood Sausage"],
}
const GATES = {
	"double_shot": "StandingOrder",
	"gutter_ball": "WellDone",
	"frost_ranged": "FrostRangedKey",
	"rot_ranged": "RotRangedKey",
	"flame_ranged": "FlameRangedKey",
	"ferment": "FermentKey",
	"blood_price": "BloodPriceKey",
	"kill_streak": "KillStreakKey",
	"sticky_control": "StickyControlKey",
	"gristle_aura": "GristleAuraKey",
	"frost_aura": "FrostAuraKey",
	"frost_strike": "FrostStrikeKey",
	"storm_strike": "StormStrikeKey",
	"sticky_trap": "StickyTrapKey",
	"flame_trap": "FlameTrapKey",
	"storm_beam": "StormBeamKey",
	"frost_deployable": "FrostDeployableKey",
	"flame_deployable": "FlameDeployableKey",
	"gristle_on_hit": "GristleOnHitKey",
	"frost_on_hit": "FrostOnHitKey",
	"flame_on_hit": "FlameOnHitKey",
	"storm_bomb": "StormBombKey",
	"rot_bomb": "RotBombKey",
	"frost_bomb": "FrostBombKey",
	"flame_bomb": "FlameBombKey",
	"flame_volley": "FlameVolleyKey",
	"sticky_bounce": "StickyBounceKey",
	"tide_bounce": "TideBounceKey",
	"frost_pierce": "FrostPierceKey",
	"storm_pierce": "StormPierceKey",
	"flame_sweep": "FlameSweepKey",
	"rot_aura": "RotAuraKey",
	"frost_control": "FrostControlKey",
	"sticky_thrust": "StickyThrustKey",
	"gristle_sweep": "GristleSweepKey",
	"frost_sweep": "FrostSweepKey",
	"storm_ranged": "StormRangedKey",
	"gristle_tank": "GristleTankKey",
	"flame_beam": "FlameBeamKey",
	"ricochet": "RicochetKey",
	"kinetic_pierce": "KineticPierceKey",
	"skewer": "SkewerKey",
	"nacho_pump": "FullSteam",
	"busted_keg": "TheDeepEnd",
	"sentry": "Hoarder",
	"fryer": "Pyromancer",
	"backsplash": "WellDone",
	"roller": "FootLong",
	"discus": "WintersGrip",
	"onion_ring": "BossKiller",
	"necromancy": "Butcher",
}

var totals := {}
var records := {}

func record_character(delta:Dictionary):
	var name = HEROES[hero][0]
	if not records.has(name): records[name] = {}
	var row = records[name]
	for key in delta:
		if key in ["wave","water"]: row[key] = max(row.get(key,0),delta[key])
		else: row[key] = row.get(key,0)+delta[key]

var hero := 0
var disabled := 0
var path := ""

func restore(file := SAVE):
	path = file
	var cfg := ConfigFile.new()
	if cfg.load(path)!=OK: return
	totals = cfg.get_value("profile","totals",{})
	for old in RENAMED:
		if totals.has(old):
			totals[RENAMED[old]] = maxi(totals.get(RENAMED[old],0),totals[old])
			totals.erase(old)
	records = cfg.get_value("profile","records",{})
	hero = cfg.get_value("profile","hero",0)
	disabled = cfg.get_value("profile","disabled",0)
	if not valid(hero,earned_mask()): hero = 0
	if count(available())<12: disabled = 0

func save():
	if not path.is_empty() and _write(path,totals,hero,disabled)!=OK:
		push_warning("Could not save wizard progress")

func _write(file:String,counters:Dictionary,selected:int,mask:int) -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value("profile","totals",counters)
	cfg.set_value("profile","records",records)
	cfg.set_value("profile","hero",selected)
	cfg.set_value("profile","disabled",mask)
	return cfg.save(file)

func reset_unlocks() -> bool:
	# Badge counters share the save with tokens and purchased power-ups.
	var kept := totals.duplicate()
	for rule in BADGES.values():
		for counter in rule[1].split(" "): kept.erase(counter)
	kept.erase("cleared")
	# Commit the replacement before changing the active profile.
	if not path.is_empty():
		var target := ProjectSettings.globalize_path(path)
		var staged := target+".reset"
		if _write(staged,kept,0,0)!=OK or DirAccess.rename_absolute(staged,target)!=OK:
			DirAccess.remove_absolute(staged)
			return false
	totals = kept
	hero = 0
	disabled = 0
	heat = 0
	return true

func value(key:String):
	var amount = 0
	for counter in BADGES[key][1].split(" "):
		amount += totals.get(counter,0)
	return amount

func earned_mask() -> int:
	var result := 0
	var bit := 1
	for key in BADGES:
		if value(key)>=BADGES[key][2]: result |= bit
		bit <<= 1
	return result

static func earned(key:String,mask:int) -> bool:
	return key=="" or bool(mask & (1 << BADGES.keys().find(key)))

static func valid(index:int,mask:int) -> bool:
	return index>=0 and index<HEROES.size() and earned(HEROES[index][2],mask)

static func unlocked(mask:int) -> int:
	var result := 0
	for i in B.SPELLS.size():
		if earned(GATES.get(B.SPELLS[i].id,""),mask): result |= 1 << i
	return result

func available() -> int:
	return unlocked(earned_mask()) & ~disabled

static func count(bits:int) -> int:
	var n := 0
	for i in B.SPELLS.size():
		if bits & (1 << i): n += 1
	return n

func apply(delta:Dictionary) -> Array:
	var before := earned_mask()
	for key in delta:
		var old = totals.get(key,0)
		totals[key] = max(old,delta[key]) if key in ["wave","water"] else old+delta[key]
	var fresh := earned_mask() & ~before
	var rewards := []
	if fresh:
		for key in BADGES:
			if earned(key,fresh):
				var spells := GATES.keys().filter(func(id): return GATES[id]==key)
				if spells.is_empty(): rewards.append(BADGES[key][0])
				for id in spells: rewards.append(B.SPELLS[spell_index(id)].title)
		for row in HEROES:
			if row[2]!="" and earned(row[2],fresh): rewards.append(row[0])
	return rewards

static func spell_index(id:String) -> int:
	for i in B.SPELLS.size():
		if B.SPELLS[i].id==id: return i
	return -1

func objective(key:String) -> String:
	if key=="": return "Available from the start"
	var rule = BADGES[key]
	return "%s  ·  %s  ·  %d / %d" % [rule[0],rule[3],mini(value(key),rule[2]),rule[2]]

# The host sets the difficulty. A clear opens the next rung.
const HOT_CHEST_MARKUP := 25
const HEATS = ["Mild","Medium","Hot","Extra Hot","Five Alarm"]
const MODIFIERS = ["Standard difficulty","+2 enemy damage","+%d%% chest prices"%HOT_CHEST_MARKUP,"The Cook has more health","33% shorter spawn intervals"]
var heat := 0
var payout := 0

func highest() -> int:
	return mini(totals.get("cleared",0),4)

func finish(wave:int,difficulty:int,won:bool,stages_cleared:=0):
	var first = won and totals.get("cleared",0)<=difficulty
	payout = wave*2+floori(wave*wave/10.0)+difficulty*8+stages_cleared*25
	if won: payout += 25
	if first:
		payout += 100
		totals.cleared = difficulty+1
	totals.tokens = totals.get("tokens",0)+payout
	save()

# Names are save keys and indices travel with the party. Keep both stable.
# Ranks saved under an old name move to the new one. A tome took this one.
const RENAMED = {"Loyalty Card":"Coupon Book"}
const COUPON_DISCOUNT := 5
const SCRAPS_CHANCE := 5
const BUN_HEAL := 2
enum { PADDING, CRUST, APRON, COOKER, BITE, MITTS, RAIL, ARMS, TOWEL, FEET,
	FLOAT_XP, JAR, COUPONS, REGULARS, SCRAPS, TIPS, CUP, BUN, WIND }
const PRIZES = [
	["Extra Padding",10,"+0.6 maximum health"],
	["Stale Crust",24,"+0.2 armour"],
	["Greasy Apron",14,"+0.5% dodge chance"],
	["Slow Cooker",14,"Regenerate 0.4 HP per second"],
	["Bite Back",12,"Heal 0.5% of team damage dealt"],
	["Asbestos Mitts",8,"−0.5% fire wave damage"],
	["On a Rail",12,"+0.5% movement speed"],
	["Long Arms",8,"+0.5 m pickup range"],
	["Towel Off",6,"Enemies you soak stay wet 4% longer"],
	["Quick Feet",14,"One extra invulnerable tick after a hit"],
	["Opening Float",10,"Start with 2 tickets"],
	["Tip Jar",20,"+1 ticket per elite the squad defeats"],
	["Coupon Book",18,"−%d%% chest prices"%COUPON_DISCOUNT],
	["Regulars",12,"Pay 1 fewer ticket per reroll"],
	["Good Scraps",10,"+%d%% chance of a bonus item per chest"%SCRAPS_CHANCE],
	["Fat Tips",16,"+0.5% tickets from XP pickups"],
	["Bottomless Cup",16,"+0.5% XP earned"],
	["Warm Bun",12,"Heal %d%% of max HP on each level-up"%BUN_HEAL],
	["Second Wind",26,"Survive a lethal hit once per run with 1 HP per rank"],
]

func ranks() -> PackedByteArray:
	var result := PackedByteArray()
	for row in PRIZES: result.append(clampi(totals.get(row[0],0),0,5))
	return result

func buy(i:int) -> bool:
	if i<0 or i>=PRIZES.size(): return false
	var rank = ranks()[i]
	var price = PRIZES[i][1]*(rank+1)
	if rank>=5 or totals.get("tokens",0)<price: return false
	totals.tokens -= price
	totals[PRIZES[i][0]] = rank+1
	save()
	return true
