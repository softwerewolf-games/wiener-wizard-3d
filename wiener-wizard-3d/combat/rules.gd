extends RefCounted
const GAP = 0.42

enum { GRUNT, CHARGER, SPITTER, BRUTE, BILL, COOK }
enum { WALK, BITE, RUSH, SPIT, SLAM, WAVE, FAN }
enum { FIRE, GREASE, WATER, SHOCK, SNOW, GAS, GLOB, PAN, FIRE_WAVE, INFERNO, XP, HEART }
# Field types below this are ground. Constructs start at their spell index.
const GROUND_TYPES = 16
const SYRUP = 13
const ICE = SNOW
const CRUST = 11 # Molten cheese gone cold.
const LAVA = 12
const BLOOD = 14
const ACID = 15
const HP = [19,30,24,85,680,850]
const SIZE = [1.0,1.12,0.97,1.62,2.55,2.75]
const SPEED = [3.45,5.25,3.2,2.9,4.8,5.2]
const WIND = [0.0,0.32,0.8,0.64,1.05,1.35,0.95]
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
	if action==SLAM: return 7.0 if type==COOK else 4.5
	if action==RUSH: return 19.5 if type==BILL else 11.04
	return 1.95
