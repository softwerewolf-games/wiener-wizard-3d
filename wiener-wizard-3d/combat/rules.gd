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
const HP = [19,30,24,85,680,850]
const SIZE = [1.0,1.12,0.97,1.62,2.55,2.75]
const SPEED = [3.45,5.25,3.2,2.9,4.8,5.2]
# Seconds by action. Recovery starts after the strike, rush or landing.
const WIND = [0.0,0.18,0.45,0.32,0.55,0.68,0.68,0.5]
const RECOVERY = [0.0,0.28,1.2,1.05,1.0,1.55,1.0,0.95]
const BITE_GRACE = 0.15
# Shock Mustard jumps directly between enemies, including dry ones.
const ARC_TARGETS = 6
const ARC_TARGETS_TOP = 14
const ARC_REACH = 8.0
const ARC_FALLOFF = 0.8
const ARC_FLOOR = 0.35
# A shocked body takes three pulses, tripled while soaked.
const JOLT = 3.0
const SOAKED = 3.0
# Cold builds up while a body is chilled, twice as fast on ice. Past the limit
# it is encased and cannot move. Bosses break out four times sooner.
const ENCASE_COLD = 3.0
const ENCASE_HOLD = 2.5
const POWER = [24,7,12,18,14,6]
const RADIUS = [2.55,3.8,4.25,2.5,3.15,3.9]
const HUE = [Color("ff4422"),Color("ffad1d"),Color("1ad5fe"),Color("fff73a"),Color("bcfbff"),Color("8cef38"),Color("d12870"),Color("ff304d"),Color("ff6228"),Color("ff8523"),Color("27ffd5"),Color("ff4471")]

static func reach(type:int,action:int) -> float:
	if action==SLAM: return 4.5
	if action==RUSH: return 24.0 if type==BILL else 11.04
	return 1.95

# Is a point this far along Bill's wall in one of its gaps?
static func gap(along:float,phase:float) -> bool:
	var cycle := fposmod(along-phase,WALL_STEP)
	return minf(cycle,WALL_STEP-cycle)<WALL_GAP
