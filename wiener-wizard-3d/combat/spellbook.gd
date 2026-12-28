extends RefCounted

# Mobile sim/src/spell.rs @ b9db8d3. Keep the original six IDs stable.
# Spell IDs select gameplay. The smaller style index selects a shared FX ramp.
enum {
	FIREBOLT, OIL_FLASK, BRINE_BOLT, ARC_LIGHTNING, SNOWBALL, ACID_SPRAY,
	CLEAVE, FLAME_SWEEP, FROST_SWEEP, GRISTLE_SWEEP, SKEWER, STICKY_THRUST,
	STONE_SHOT, KINETIC_PIERCE, STORM_PIERCE, FROST_PIERCE, FLAME_BEAM, STORM_BEAM,
	RICOCHET, TIDE_BOUNCE, STICKY_BOUNCE, DISCUS, FLAME_VOLLEY,
	FLAME_BOMB, FROST_BOMB, ROT_BOMB, STORM_BOMB, FLAME_ON_HIT, FROST_ON_HIT,
	KINETIC_TRAP, FLAME_TRAP, STICKY_TRAP, SENTRY, FLAME_DEPLOYABLE, FROST_DEPLOYABLE,
	KINETIC_STRIKE, STORM_STRIKE, FROST_STRIKE, FROST_CONTROL, STICKY_CONTROL, TORNADO,
	SQUEEZE_BOTTLE, NACHO_PUMP, BUSTED_KEG, BACKSPLASH, ROLLER,
	FRYER, FROST_AURA, ROT_AURA, GRISTLE_AURA, ONION_RING,
	GRISTLE_TANK, NECROMANCY, STORM_RANGED, FLAME_RANGED, FROST_RANGED, ROT_RANGED,
	GRISTLE_ON_HIT, BLOOD_PRICE, KILL_STREAK, FERMENT, DOUBLE_SHOT, GUTTER_BALL,
}

const PAGES = [
	{"title":"Classics", "start":FIREBOLT, "count":6},
	{"title":"Melee", "start":CLEAVE, "count":6},
	{"title":"Piercing", "start":STONE_SHOT, "count":6},
	{"title":"Rebounds", "start":RICOCHET, "count":5},
	{"title":"Explosives", "start":FLAME_BOMB, "count":6},
	{"title":"Traps", "start":KINETIC_TRAP, "count":6},
	{"title":"Control", "start":KINETIC_STRIKE, "count":6},
	{"title":"Ground", "start":SQUEEZE_BOTTLE, "count":5},
	{"title":"Auras", "start":FRYER, "count":5},
	{"title":"Allies", "start":GRISTLE_TANK, "count":6},
	{"title":"Wildcards", "start":GRISTLE_ON_HIT, "count":6},
]

const SPELLS = [
	{"id":"firebolt", "title":"Chili Blast", "kind":"Projectile", "schools":["Flame"], "style":0},
	{"id":"oil_flask", "title":"Fryer Grease", "kind":"Pour", "schools":["Flame"], "style":1},
	{"id":"brine_bolt", "title":"Hotdog Water", "kind":"Projectile", "schools":["Tide","Storm"], "style":2},
	{"id":"arc_lightning", "title":"Shock Mustard", "kind":"Chain", "schools":["Storm"], "style":3},
	{"id":"snowball", "title":"Snow Cone", "kind":"Projectile", "schools":["Frost","Tide"], "style":4},
	{"id":"acid_spray", "title":"Expired Kraut", "kind":"Volley", "schools":["Rot"], "style":5},
	{"id":"cleave", "title":"Cleave", "kind":"Sweep", "schools":["Kinetic"], "style":1},
	{"id":"flame_sweep", "title":"Flame Cleave", "kind":"Sweep", "schools":["Flame"], "style":0},
	{"id":"frost_sweep", "title":"Chill Cleave", "kind":"Sweep", "schools":["Frost"], "style":4},
	{"id":"gristle_sweep", "title":"Blood Cleave", "kind":"Sweep", "schools":["Gristle"], "style":0},
	{"id":"skewer", "title":"Shish Kebab", "kind":"Thrust", "schools":["Kinetic"], "style":1},
	{"id":"sticky_thrust", "title":"Taffy Pull", "kind":"Thrust", "schools":["Sticky"], "style":1},
	{"id":"stone_shot", "title":"Pretzel Bite", "kind":"Projectile", "schools":["Kinetic"], "style":1},
	{"id":"kinetic_pierce", "title":"Pretzel Pierce", "kind":"Pierce", "schools":["Kinetic"], "style":1},
	{"id":"storm_pierce", "title":"Shock Spear", "kind":"Pierce", "schools":["Storm"], "style":3},
	{"id":"frost_pierce", "title":"Icicle", "kind":"Pierce", "schools":["Frost"], "style":4},
	{"id":"flame_beam", "title":"Chili Beam", "kind":"Beam", "schools":["Flame"], "style":0},
	{"id":"storm_beam", "title":"Shock Beam", "kind":"Beam", "schools":["Storm"], "style":3},
	{"id":"ricochet", "title":"Pinball Pretzel", "kind":"Bounce", "schools":["Kinetic"], "style":1},
	{"id":"tide_bounce", "title":"Brine Ball", "kind":"Bounce", "schools":["Tide"], "style":2},
	{"id":"sticky_bounce", "title":"Gum Ball", "kind":"Bounce", "schools":["Sticky"], "style":1},
	{"id":"discus", "title":"Croissant", "kind":"Boomerang", "schools":["Kinetic","Frost"], "style":1},
	{"id":"flame_volley", "title":"Extra Chili", "kind":"Volley", "schools":["Flame"], "style":0},
	{"id":"flame_bomb", "title":"Chili Bomb", "kind":"Explosive", "schools":["Flame"], "style":0},
	{"id":"frost_bomb", "title":"Ice Bomb", "kind":"Explosive", "schools":["Frost"], "style":4},
	{"id":"rot_bomb", "title":"Rot Bomb", "kind":"Explosive", "schools":["Rot"], "style":5},
	{"id":"storm_bomb", "title":"Shock Bomb", "kind":"Explosive", "schools":["Storm"], "style":3},
	{"id":"flame_on_hit", "title":"Jalapeño Popper", "kind":"OnHit", "schools":["Flame"], "style":0},
	{"id":"frost_on_hit", "title":"Chill Burst", "kind":"OnHit", "schools":["Frost"], "style":4},
	{"id":"kinetic_trap", "title":"Snap Trap", "kind":"Trap", "schools":["Kinetic"], "style":1},
	{"id":"flame_trap", "title":"Chili Trap", "kind":"Trap", "schools":["Flame"], "style":0},
	{"id":"sticky_trap", "title":"Sticky Trap", "kind":"Trap", "schools":["Sticky"], "style":1},
	{"id":"sentry", "title":"Condiment Cart", "kind":"Deployable", "schools":["Storm"], "style":3},
	{"id":"flame_deployable", "title":"Chili Pot", "kind":"Deployable", "schools":["Flame"], "style":0},
	{"id":"frost_deployable", "title":"Ice Box", "kind":"Deployable", "schools":["Frost"], "style":4},
	{"id":"kinetic_strike", "title":"Tenderizer", "kind":"Strike", "schools":["Kinetic"], "style":1},
	{"id":"storm_strike", "title":"Shock Strike", "kind":"Strike", "schools":["Storm"], "style":3},
	{"id":"frost_strike", "title":"Ice Strike", "kind":"Strike", "schools":["Frost"], "style":4},
	{"id":"frost_control", "title":"Flash Freeze", "kind":"Control", "schools":["Frost"], "style":4},
	{"id":"sticky_control", "title":"Sticky Situation", "kind":"Control", "schools":["Sticky"], "style":1},
	{"id":"tornado", "title":"Meat Grinder", "kind":"Drift", "schools":["Kinetic"], "style":1},
	{"id":"squeeze_bottle", "title":"Squeeze Bottle", "kind":"Trail", "schools":["Sticky"], "style":1},
	{"id":"nacho_pump", "title":"Nacho Pump", "kind":"Pour", "schools":["Flame"], "style":0},
	{"id":"busted_keg", "title":"Busted Keg", "kind":"Emitter", "schools":["Tide","Storm"], "style":2},
	{"id":"backsplash", "title":"Backsplash", "kind":"Thorns", "schools":["Flame","Kinetic"], "style":0},
	{"id":"roller", "title":"Roller Grill", "kind":"Gait", "schools":["Flame","Kinetic"], "style":0},
	{"id":"fryer", "title":"The Vat", "kind":"Aura", "schools":["Sticky"], "style":1},
	{"id":"frost_aura", "title":"The Walk-In", "kind":"Aura", "schools":["Frost"], "style":4},
	{"id":"rot_aura", "title":"The Stink", "kind":"Aura", "schools":["Rot"], "style":5},
	{"id":"gristle_aura", "title":"Meat Sweats", "kind":"Aura", "schools":["Gristle"], "style":0},
	{"id":"onion_ring", "title":"Onion Rings", "kind":"Orbit", "schools":["Kinetic"], "style":1},
	{"id":"gristle_tank", "title":"Beefcake", "kind":"Summon", "schools":["Gristle"], "style":0},
	{"id":"necromancy", "title":"Blood Sausage", "kind":"Summon", "schools":["Gristle"], "style":0},
	{"id":"storm_ranged", "title":"Shock Familiar", "kind":"Summon", "schools":["Storm"], "style":3},
	{"id":"flame_ranged", "title":"Fire Familiar", "kind":"Summon", "schools":["Flame"], "style":0},
	{"id":"frost_ranged", "title":"Chill Familiar", "kind":"Summon", "schools":["Frost"], "style":4},
	{"id":"rot_ranged", "title":"Rot Familiar", "kind":"Summon", "schools":["Rot"], "style":5},
	{"id":"gristle_on_hit", "title":"Blood Burst", "kind":"OnHit", "schools":["Gristle"], "style":0},
	{"id":"blood_price", "title":"Blood Price", "kind":"Gimmick", "schools":["Gristle"], "style":0},
	{"id":"kill_streak", "title":"Hot Streak", "kind":"Gimmick", "schools":["Kinetic"], "style":1},
	{"id":"ferment", "title":"Ferment", "kind":"Gimmick", "schools":["Rot"], "style":5},
	{"id":"double_shot", "title":"Double Shot", "kind":"Projectile", "schools":["Kinetic"], "style":1},
	{"id":"gutter_ball", "title":"Gutter Ball", "kind":"Pierce", "schools":["Kinetic"], "style":1},
]

# Numbers from balance/spells.csv, by spell. Blank ones are zero.
const Balance = preload("balance.gd")
static var DAMAGE := _column("damage")
static var TOP_DAMAGE := _column("tier_5_damage")
static var COOLDOWN := _column("cooldown")
static var REACH := _column("reach")
static var DURATION := _column("duration")
static var DURATION_STEP := _column("duration_per_tier")
static var TOP_DURATION := _column("tier_5_duration")
static var COOLDOWN_FLOOR := Balance.rule("cooldown_floor")
static var TIER_SPEED := Balance.rule("tier_speed")

static func _column(head:String) -> PackedFloat64Array:
	return Balance.column("spells",SPELLS.map(func(s): return s.id),head,head!="cooldown")

static func duration(spell:int,tier:int) -> float:
	if tier>=5 and TOP_DURATION[spell]: return TOP_DURATION[spell]
	return DURATION[spell]+DURATION_STEP[spell]*(tier-1)

static func page_for(spell:int) -> int:
	for index in PAGES.size():
		if spell < PAGES[index].start + PAGES[index].count: return index
	return 0

static func next_slot(spell:int, step:int) -> int:
	var page = PAGES[page_for(spell)]
	return page.start + posmod(spell - page.start + step, page.count)

static func cooldown(spell:int, haste:float) -> float:
	return maxf(COOLDOWN_FLOOR,Balance.seconds(COOLDOWN[spell])/haste)

# Heavy physical hits break ice. Everything else leaves a frozen body frozen.
const SHATTERS = [STONE_SHOT,DISCUS,ONION_RING,FROST_SWEEP,KINETIC_STRIKE,KINETIC_TRAP,RICOCHET,KINETIC_PIERCE,SKEWER,CLEAVE,GUTTER_BALL]

const TIPS = {
	DOUBLE_SHOT:"Two espresso beans converge on the target.",
	GUTTER_BALL:"Bowls through enemies. Gains damage on each of the first four hits.",
	FIREBOLT:"Projectile. Impact damage. Ignites the ground.",
	OIL_FLASK:"Pools flammable oil on the ground.",
	BRINE_BOLT:"Soaks enemies and leaves a puddle.",
	ARC_LIGHTNING:"Chains between enemies. Triples damage on soaked targets.",
	SNOWBALL:"Chills enemies until they freeze solid. Turns water to ice.",
	ACID_SPRAY:"Splash acid that corrodes, conducts and fumes.",
	GRISTLE_TANK:"Draw nearby enemies toward an ally.",
	NECROMANCY:"Raise an ally from blood on the ground.",
	BLOOD_PRICE:"Spend 4 HP. Recover 3 on hit.",
	FERMENT:"Wait 2–10 seconds to build damage.",
	KILL_STREAK:"Team kills add power until you’re hit.",
	ROLLER:"Move faster to fire harder shots.",
	BACKSPLASH:"Take a hit to spray hot grease.",
	DISCUS:"Slice outward and return in an arc.",
	STICKY_THRUST:"Pull enemies toward you.",
	TORNADO:"Drag enemies and pools together.",
	FRYER:"Slow foes inside your aura.",
	SENTRY:"Build a turret that fires at enemies.",
	BUSTED_KEG:"Throw a keg to flood the ground.",
	NACHO_PUMP:"Pour molten cheese. It lights fuel, water sets it.",
	SQUEEZE_BOTTLE:"Leave a flammable trail.",
	FROST_CONTROL:"Chill everyone around you.",
	STICKY_CONTROL:"Pin a group around your target.",
	ONION_RING:"Two rings orbit you, damaging enemies. Each rank adds one.",
	STONE_SHOT:"Hit one enemy hard. Shatters frozen ones.",
	FLAME_VOLLEY:"Fire five shots in a fan.",
}

const CLASS_TIPS = {
	"Sweep":"Strike a wide arc in front of you.",
	"Thrust":"Skewer enemies in a short line.",
	"Pierce":"Shoot through a line of enemies.",
	"Beam":"Pulse toward the nearest enemy.",
	"Bounce":"Bounce between up to four foes.",
	"OnHit":"Hits split into four smaller shots.",
	"Explosive":"Blast a five-metre radius.",
	"Trap":"Leave a trap at your feet.",
	"Deployable":"Place a device that pulses nearby.",
	"Strike":"Strike a group from above.",
	"Aura":"Pulse around your wizard.",
	"Summon":"Call an ally that attacks nearby foes.",
}

# What tier 5 adds, for its upgrade card. Croissant, Squeeze Bottle and Blood
# Sausage only get the usual power and speed.
static var TOP_TIPS := {
	DOUBLE_SHOT:"Fires a third bean down the middle.",
	GUTTER_BALL:"Rolls through the entire crowd without stopping.",
	FIREBOLT:"Each hit leaves a pool of fire.",
	OIL_FLASK:"Grease pools keep refilling for 15 seconds.",
	BRINE_BOLT:"Floods a much wider area.",
	ARC_LIGHTNING:"Hits up to %d enemies instead of %d."%[Balance.rule("chain_targets_tier_5"),Balance.rule("chain_targets")],
	SNOWBALL:"Hits a much wider area and leaves a sheet of ice.",
	ACID_SPRAY:"Dying enemies pass on their poison at full strength.",
	CLEAVE:"Swings all the way around you.",
	FLAME_SWEEP:"Each swing leaves fire on the ground.",
	FROST_SWEEP:"Hits enemies straight ahead twice.",
	GRISTLE_SWEEP:"Kills leave extra pools of blood.",
	SKEWER:"Reaches twice as far and knocks enemies back harder.",
	STICKY_THRUST:"Pulls enemies twice as hard.",
	STONE_SHOT:"Explodes on impact, hitting everyone nearby.",
	KINETIC_PIERCE:"Goes through every enemy in its path.",
	STORM_PIERCE:"Also hits shocked enemies near each target.",
	FROST_PIERCE:"Every hit chills enemies for longer.",
	FLAME_BEAM:"Reaches 50% further.",
	STORM_BEAM:"Reaches 50% further.",
	RICOCHET:"Bounces up to 24 times and can hit the same enemy again.",
	TIDE_BOUNCE:"Each bounce leaves a much bigger puddle.",
	STICKY_BOUNCE:"Each hit holds the enemy in place for a second.",
	FLAME_VOLLEY:"Fires 16 shots at once.",
	FLAME_BOMB:"Sets off three more blasts around the first.",
	FROST_BOMB:"Chills enemies for more than twice as long.",
	ROT_BOMB:"A second blast hits another group nearby.",
	STORM_BOMB:"Electrifies pools in a wider area for longer.",
	FLAME_ON_HIT:"Hits split into six shots that leave fire behind.",
	FROST_ON_HIT:"Hits split into eight smaller shots.",
	KINETIC_TRAP:"The blast is 50% wider.",
	FLAME_TRAP:"Also spills a pool of grease that catches fire.",
	STICKY_TRAP:"The blast is 50% wider.",
	SENTRY:"Lasts %d seconds."%TOP_DURATION[SENTRY],
	FLAME_DEPLOYABLE:"Lasts %d seconds and shoots at distant enemies."%TOP_DURATION[FLAME_DEPLOYABLE],
	FROST_DEPLOYABLE:"Lasts %d seconds and chills enemies for longer."%TOP_DURATION[FROST_DEPLOYABLE],
	KINETIC_STRIKE:"Also strikes on both sides of the target.",
	STORM_STRIKE:"Also strikes every wet enemy, however far away.",
	FROST_STRIKE:"Hits a wider area and leaves a sheet of ice.",
	FROST_CONTROL:"Also covers the ground around you in ice.",
	STICKY_CONTROL:"Pins enemies in a wider area.",
	TORNADO:"Lasts longer and drags enemies in harder.",
	NACHO_PUMP:"Pours a bigger pool of cheese.",
	BUSTED_KEG:"Keeps flowing for a full minute.",
	BACKSPLASH:"Sprays twice as much grease, and it catches fire.",
	ROLLER:"Each cast also hits a second enemy.",
	FRYER:"Each pulse briefly holds enemies in place.",
	FROST_AURA:"Frozen enemies shatter for extra damage.",
	ROT_AURA:"The poison deals double damage.",
	GRISTLE_AURA:"Heals twice as much while you're below half health.",
	ONION_RING:"Six rings orbit you.",
	GRISTLE_TANK:"You can have two at once.",
	STORM_RANGED:"You can have two at once.",
	FLAME_RANGED:"You can have two at once, and they attack twice as fast.",
	FROST_RANGED:"You can have two at once.",
	ROT_RANGED:"You can have two at once, and they leave bigger acid pools.",
	GRISTLE_ON_HIT:"Heals twice as much.",
	BLOOD_PRICE:"Costs no health while you're below half health.",
	KILL_STREAK:"Counts every kill this run, and getting hit no longer resets it.",
	FERMENT:"Fires five shots when fully brewed.",
}

static func hint(spell:int) -> Array:
	var entry = SPELLS[spell]
	return [entry.title,TIPS.get(spell,CLASS_TIPS.get(entry.kind,entry.kind))]
