extends RefCounted
# Bill's sheet of flame: half its width, how often it has a gap and how wide.
const WALL = 30.0
const WALL_STEP = 14.0
const WALL_GAP = 2.4
const WALL_SPEED = 11.5
const WALL_BEHIND = 8.0
# The Cook's blades and leap.
const BLADES = 2 # Either side of the middle one.
const BLADE_STEP = 0.26
const LEAP_REACH = 36.0
const LEAP_TIME = 0.47
const LEAP_HEIGHT = 4.5
const LEAP_BLAST = 5.4

enum { GRUNT, CHARGER, SPITTER, BRUTE, BILL, COOK }
enum { WALK, BITE, RUSH, SPIT, SLAM, WAVE, FAN, LEAP }
enum { FIRE, GREASE, WATER, SHOCK, SNOW, GAS, GLOB, PAN, FIRE_WAVE, INFERNO, XP, HEART }
# Field types below this are ground. Constructs start at their spell index.
const GROUND_TYPES = 16
const SYRUP = 13
const MARK = 10 # Where The Cook will land.
const ICE = SNOW
const CRUST = 11 # Molten cheese gone cold.
const LAVA = 12
const BLOOD = 14
const ACID = 15
# Numbers from balance/enemies.csv and balance/rules.csv.
const Balance = preload("balance.gd")
const ENEMIES = ["grunt","charger","spitter","brute","bill","cook"]
static var HP := Balance.column("enemies",ENEMIES,"hp")
static var SPEED := Balance.column("enemies",ENEMIES,"speed")
static var DAMAGE := Balance.column("enemies",ENEMIES,"damage")
static var SPECIAL := Balance.column("enemies",ENEMIES,"special_damage",true)
const SIZE = [1.0,1.12,0.97,1.62,2.55,2.75]
# Seconds by action. Recovery starts after the strike, rush or landing.
const WIND = [0.0,0.18,0.45,0.32,0.55,0.68,0.68,0.5]
const RECOVERY = [0.0,0.28,1.2,1.05,1.0,1.55,1.0,0.95]
const BITE_GRACE = 0.15
# Shock Mustard jumps directly between enemies, including dry ones.
static var ARC_TARGETS := int(Balance.rule("chain_targets"))
static var ARC_TARGETS_TOP := int(Balance.rule("chain_targets_tier_5"))
static var ARC_FALLOFF := Balance.rule("chain_falloff")
static var ARC_FLOOR := Balance.rule("chain_floor")
# A shocked body takes three pulses, stronger while soaked.
static var JOLT := Balance.rule("shock_damage")
static var SOAKED := Balance.rule("shock_soaked")
# Cold builds up while a body is chilled, twice as fast on ice. Past the limit
# it is encased and cannot move. Bosses break out four times sooner.
const ENCASE_COLD = 3.0
const ENCASE_HOLD = 2.5
static var BURN := Balance.rule("burn_damage")
static var BURN_OIL := Balance.rule("burn_oil")
static var POISON := Balance.rule("poison_damage")
static var GAS_POISON := Balance.rule("gas_damage")
static var ACID_POISON := Balance.rule("acid_damage")
static var LAVA_HEAT := Balance.rule("lava_damage")
static var GROUND_BURN := Balance.rule("ground_burn")
static var CHILLED := Balance.rule("shatter_chilled")
static var FROZEN := Balance.rule("shatter_frozen")
static var SHARDS := Balance.rule("shatter_shards")
static var SECOND_SHOT := Balance.rule("second_shot")
static var CRIT := Balance.rule("crit_damage")
# The size each splash was drawn at. How far one hits is in balance/spells.csv.
const RADIUS = [2.55,3.8,4.25,2.5,3.15,3.9]
const HUE = [Color("ff4422"),Color("ffad1d"),Color("1ad5fe"),Color("ffd926"),Color("bcfbff"),Color("8cef38"),Color("d12870"),Color("ff304d"),Color("ff6228"),Color("ff8523"),Color("27ffd5"),Color("ff4471")]

static func reach(type:int,action:int) -> float:
	if action==SLAM: return 4.5
	if action==RUSH: return 24.0 if type==BILL else 11.04
	return 1.95

# Is a point this far along Bill's wall in one of its gaps?
static func gap(along:float,phase:float) -> bool:
	var cycle := fposmod(along-phase,WALL_STEP)
	return minf(cycle,WALL_STEP-cycle)<WALL_GAP
