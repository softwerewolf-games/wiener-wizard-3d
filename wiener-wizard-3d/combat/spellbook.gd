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
	GRISTLE_ON_HIT, BLOOD_PRICE, KILL_STREAK, FERMENT,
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
	{"title":"Wildcards", "start":GRISTLE_ON_HIT, "count":4},
]

const SPELLS = [
	{"id":"firebolt", "title":"Chili Blast", "kind":"Projectile", "schools":["Flame"], "style":0, "ticks":44},
	{"id":"oil_flask", "title":"Fryer Grease", "kind":"Pour", "schools":["Flame"], "style":1, "ticks":156},
	{"id":"brine_bolt", "title":"Hotdog Water", "kind":"Projectile", "schools":["Tide","Storm"], "style":2, "ticks":140},
	{"id":"arc_lightning", "title":"Shock Mustard", "kind":"Chain", "schools":["Storm"], "style":3, "ticks":92},
	{"id":"snowball", "title":"Snow Cone", "kind":"Projectile", "schools":["Frost","Tide"], "style":4, "ticks":150},
	{"id":"acid_spray", "title":"Expired Kraut", "kind":"Volley", "schools":["Rot"], "style":5, "ticks":68},
	{"id":"cleave", "title":"Cleave", "kind":"Sweep", "schools":["Kinetic"], "style":1, "ticks":40},
	{"id":"flame_sweep", "title":"Flame Cleave", "kind":"Sweep", "schools":["Flame"], "style":0, "ticks":44},
	{"id":"frost_sweep", "title":"Chill Cleave", "kind":"Sweep", "schools":["Frost"], "style":4, "ticks":44},
	{"id":"gristle_sweep", "title":"Blood Cleave", "kind":"Sweep", "schools":["Gristle"], "style":0, "ticks":46},
	{"id":"skewer", "title":"Shish Kebab", "kind":"Thrust", "schools":["Kinetic"], "style":1, "ticks":52},
	{"id":"sticky_thrust", "title":"Taffy Pull", "kind":"Thrust", "schools":["Sticky"], "style":1, "ticks":60},
	{"id":"stone_shot", "title":"Pretzel Bite", "kind":"Projectile", "schools":["Kinetic"], "style":1, "ticks":34},
	{"id":"kinetic_pierce", "title":"Pretzel Pierce", "kind":"Pierce", "schools":["Kinetic"], "style":1, "ticks":70},
	{"id":"storm_pierce", "title":"Shock Spear", "kind":"Pierce", "schools":["Storm"], "style":3, "ticks":72},
	{"id":"frost_pierce", "title":"Icicle", "kind":"Pierce", "schools":["Frost"], "style":4, "ticks":74},
	{"id":"flame_beam", "title":"Chili Beam", "kind":"Beam", "schools":["Flame"], "style":0, "ticks":240},
	{"id":"storm_beam", "title":"Shock Beam", "kind":"Beam", "schools":["Storm"], "style":3, "ticks":240},
	{"id":"ricochet", "title":"Pinball Pretzel", "kind":"Bounce", "schools":["Kinetic"], "style":1, "ticks":64},
	{"id":"tide_bounce", "title":"Brine Ball", "kind":"Bounce", "schools":["Tide"], "style":2, "ticks":70},
	{"id":"sticky_bounce", "title":"Gum Ball", "kind":"Bounce", "schools":["Sticky"], "style":1, "ticks":68},
	{"id":"discus", "title":"Croissant", "kind":"Boomerang", "schools":["Kinetic","Frost"], "style":1, "ticks":110},
	{"id":"flame_volley", "title":"Extra Chili", "kind":"Volley", "schools":["Flame"], "style":0, "ticks":80},
	{"id":"flame_bomb", "title":"Chili Bomb", "kind":"Explosive", "schools":["Flame"], "style":0, "ticks":110},
	{"id":"frost_bomb", "title":"Ice Bomb", "kind":"Explosive", "schools":["Frost"], "style":4, "ticks":116},
	{"id":"rot_bomb", "title":"Rot Bomb", "kind":"Explosive", "schools":["Rot"], "style":5, "ticks":116},
	{"id":"storm_bomb", "title":"Shock Bomb", "kind":"Explosive", "schools":["Storm"], "style":3, "ticks":116},
	{"id":"flame_on_hit", "title":"Jalapeño Popper", "kind":"OnHit", "schools":["Flame"], "style":0, "ticks":60},
	{"id":"frost_on_hit", "title":"Chill Burst", "kind":"OnHit", "schools":["Frost"], "style":4, "ticks":62},
	{"id":"kinetic_trap", "title":"Snap Trap", "kind":"Trap", "schools":["Kinetic"], "style":1, "ticks":90},
	{"id":"flame_trap", "title":"Chili Trap", "kind":"Trap", "schools":["Flame"], "style":0, "ticks":96},
	{"id":"sticky_trap", "title":"Sticky Trap", "kind":"Trap", "schools":["Sticky"], "style":1, "ticks":96},
	{"id":"sentry", "title":"Condiment Cart", "kind":"Deployable", "schools":["Storm"], "style":3, "ticks":300},
	{"id":"flame_deployable", "title":"Chili Pot", "kind":"Deployable", "schools":["Flame"], "style":0, "ticks":300},
	{"id":"frost_deployable", "title":"Ice Box", "kind":"Deployable", "schools":["Frost"], "style":4, "ticks":300},
	{"id":"kinetic_strike", "title":"Tenderizer", "kind":"Strike", "schools":["Kinetic"], "style":1, "ticks":120},
	{"id":"storm_strike", "title":"Shock Strike", "kind":"Strike", "schools":["Storm"], "style":3, "ticks":124},
	{"id":"frost_strike", "title":"Ice Strike", "kind":"Strike", "schools":["Frost"], "style":4, "ticks":124},
	{"id":"frost_control", "title":"Flash Freeze", "kind":"Control", "schools":["Frost"], "style":4, "ticks":220},
	{"id":"sticky_control", "title":"Sticky Situation", "kind":"Control", "schools":["Sticky"], "style":1, "ticks":180},
	{"id":"tornado", "title":"Meat Grinder", "kind":"Drift", "schools":["Kinetic"], "style":1, "ticks":220},
	{"id":"squeeze_bottle", "title":"Squeeze Bottle", "kind":"Trail", "schools":["Sticky"], "style":1, "ticks":14},
	{"id":"nacho_pump", "title":"Nacho Pump", "kind":"Pour", "schools":["Flame"], "style":0, "ticks":84},
	{"id":"busted_keg", "title":"Busted Keg", "kind":"Emitter", "schools":["Tide","Storm"], "style":2, "ticks":190},
	{"id":"backsplash", "title":"Backsplash", "kind":"Thorns", "schools":["Flame","Kinetic"], "style":0, "ticks":54},
	{"id":"roller", "title":"Roller Grill", "kind":"Gait", "schools":["Flame","Kinetic"], "style":0, "ticks":34},
	{"id":"fryer", "title":"The Vat", "kind":"Aura", "schools":["Sticky"], "style":1, "ticks":24},
	{"id":"frost_aura", "title":"The Walk-In", "kind":"Aura", "schools":["Frost"], "style":4, "ticks":24},
	{"id":"rot_aura", "title":"The Stink", "kind":"Aura", "schools":["Rot"], "style":5, "ticks":24},
	{"id":"gristle_aura", "title":"Meat Sweats", "kind":"Aura", "schools":["Gristle"], "style":0, "ticks":30},
	{"id":"onion_ring", "title":"Onion Rings", "kind":"Orbit", "schools":["Kinetic"], "style":1, "ticks":330},
	{"id":"gristle_tank", "title":"Beefcake", "kind":"Summon", "schools":["Gristle"], "style":0, "ticks":420},
	{"id":"necromancy", "title":"Blood Sausage", "kind":"Summon", "schools":["Gristle"], "style":0, "ticks":170},
	{"id":"storm_ranged", "title":"Shock Familiar", "kind":"Summon", "schools":["Storm"], "style":3, "ticks":360},
	{"id":"flame_ranged", "title":"Fire Familiar", "kind":"Summon", "schools":["Flame"], "style":0, "ticks":360},
	{"id":"frost_ranged", "title":"Chill Familiar", "kind":"Summon", "schools":["Frost"], "style":4, "ticks":360},
	{"id":"rot_ranged", "title":"Rot Familiar", "kind":"Summon", "schools":["Rot"], "style":5, "ticks":360},
	{"id":"gristle_on_hit", "title":"Blood Burst", "kind":"OnHit", "schools":["Gristle"], "style":0, "ticks":62},
	{"id":"blood_price", "title":"Blood Price", "kind":"Gimmick", "schools":["Gristle"], "style":0, "ticks":90},
	{"id":"kill_streak", "title":"Hot Streak", "kind":"Gimmick", "schools":["Kinetic"], "style":1, "ticks":38},
	{"id":"ferment", "title":"Ferment", "kind":"Gimmick", "schools":["Rot"], "style":5, "ticks":30},
]

static func page_for(spell:int) -> int:
	for index in PAGES.size():
		if spell < PAGES[index].start + PAGES[index].count: return index
	return 0

static func next_slot(spell:int, step:int) -> int:
	var page = PAGES[page_for(spell)]
	return page.start + posmod(spell - page.start + step, page.count)

static func cooldown(spell:int, haste:float) -> float:
	var seconds:float = 0.52 if spell < PAGES[0].count else SPELLS[spell].ticks / 60.0
	return maxf(0.155, seconds / haste)

# Heavy physical hits break ice. Everything else leaves a frozen body frozen.
const SHATTERS = [STONE_SHOT,DISCUS,ONION_RING,FROST_SWEEP,KINETIC_STRIKE,KINETIC_TRAP,RICOCHET,KINETIC_PIERCE,SKEWER,CLEAVE]

const TIPS = {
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

static func hint(spell:int) -> Array:
	var entry = SPELLS[spell]
	return [entry.title,TIPS.get(spell,CLASS_TIPS.get(entry.kind,entry.kind))]
