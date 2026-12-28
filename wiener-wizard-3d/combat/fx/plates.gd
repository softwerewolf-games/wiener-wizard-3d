extends RefCounted

# How each spell is plated up: which prop it throws, how that moves, what trails
# behind it and what a hit leaves. Brush draws the sprites and Props the models.
# Purely cosmetic, so every peer works it out from the spell ID alone.
const B = preload("../spellbook.gd")
const R = preload("../rules.gd")
const Kit = preload("kit.gd")
const Brush = preload("brush.gd")
const Familiars = preload("../familiars/familiars.gd")

enum { POINT, TUMBLE, FACE, ROLL, BEAT } # How a shot moves.
enum { NONE, FLAMES, DRIPS, FROST, ZAP, STINK, CRUMBS, GOO, FUSE, ORB, SPIN, SLICE, SMOKE, FIZZ } # What follows it.
enum { POOF, DRILL, DING, SLASH, SHOCK, ICE, SPLASH, GUM, FIRE, REEK, BLOOD, SEAR, CHEESY } # What a small hit does.

# Prop, size, motion, turns, wake, width of the streak behind it.
const SHOTS = {
	B.DOUBLE_SHOT: ["espresso",0.95,TUMBLE,16.0,SMOKE,0.18],
	B.GUTTER_BALL: ["bowling",1.6,ROLL,12.0,CRUMBS,0.4],
	B.FIREBOLT: ["chili",1.25,POINT,7.0,FLAMES,0.7],
	B.OIL_FLASK: ["jug",1.05,TUMBLE,10.0,DRIPS,0.2],
	B.BRINE_BOLT: ["dog",0.9,TUMBLE,6.0,ORB,0.6],
	B.SNOWBALL: ["cone",1.25,POINT,5.0,FROST,0.4],
	B.ACID_SPRAY: ["kraut",1.0,FACE,6.0,STINK,0.25],
	B.STONE_SHOT: ["bite",1.2,TUMBLE,13.0,CRUMBS,0.0],
	B.KINETIC_PIERCE: ["rod",1.2,POINT,16.0,NONE,0.3],
	B.STORM_PIERCE: ["spear",1.2,POINT,0.0,ZAP,0.4],
	B.FROST_PIERCE: ["icicle",1.35,POINT,4.0,FROST,0.3],
	B.RICOCHET: ["knot",0.95,FACE,15.0,SPIN,0.2],
	B.TIDE_BOUNCE: ["pickle",0.75,TUMBLE,5.0,ORB,0.35],
	B.STICKY_BOUNCE: ["gumball",0.95,TUMBLE,8.0,GOO,0.45],
	B.DISCUS: ["croissant",1.3,FACE,17.0,SLICE,0.0],
	B.FLAME_VOLLEY: ["scoop",0.7,TUMBLE,9.0,FLAMES,0.25],
	B.FLAME_BOMB: ["can",1.15,TUMBLE,9.0,FUSE,0.0],
	B.FROST_BOMB: ["cube",1.1,TUMBLE,7.0,FUSE,0.0],
	B.ROT_BOMB: ["egg",1.15,TUMBLE,8.0,STINK,0.0],
	B.STORM_BOMB: ["bottle",1.2,TUMBLE,10.0,ZAP,0.0],
	B.FLAME_ON_HIT: ["popper",0.85,TUMBLE,12.0,DRIPS,0.3],
	B.FROST_ON_HIT: ["scoops",0.85,TUMBLE,8.0,FROST,0.25],
	B.SENTRY: ["packet",0.8,TUMBLE,16.0,DRIPS,0.2],
	B.FLAME_DEPLOYABLE: ["bean",0.6,TUMBLE,11.0,FLAMES,0.3],
	B.BUSTED_KEG: ["keg",1.3,TUMBLE,7.0,DRIPS,0.0],
	B.ROLLER: ["grilled",1.7,ROLL,18.0,SMOKE,0.0],
	B.STORM_RANGED: ["star",0.65,FACE,11.0,ZAP,0.25],
	B.FROST_RANGED: ["chip",0.8,POINT,9.0,FROST,0.2],
	B.ROT_RANGED: ["fishbone",0.85,POINT,0.0,STINK,0.15],
	B.GRISTLE_ON_HIT: ["meatball",0.85,TUMBLE,9.0,DRIPS,0.3],
	B.BLOOD_PRICE: ["heart",0.95,BEAT,14.0,DRIPS,0.35],
	B.KILL_STREAK: ["wing",1.0,TUMBLE,12.0,FLAMES,0.4],
	B.FERMENT: ["jar",1.0,TUMBLE,7.0,FIZZ,0.15],
}
# What flies off a single target: prop, how many, size, and the accent.
const HITS = {
	B.DOUBLE_SHOT: ["crumb",4,0.23,POOF],
	B.GUTTER_BALL: ["star",5,0.3,DING],
	B.STONE_SHOT: ["crumb",13,0.42,POOF],
	B.KINETIC_PIERCE: ["crumb",6,0.22,DRILL],
	B.STORM_PIERCE: ["star",3,0.22,SHOCK],
	B.FROST_PIERCE: ["chip",8,0.4,ICE],
	B.RICOCHET: ["crumb",4,0.22,DING],
	B.TIDE_BOUNCE: ["",0,0.0,SPLASH],
	B.STICKY_BOUNCE: ["",0,0.0,GUM],
	B.DISCUS: ["flake",10,0.4,SLASH],
	B.FLAME_VOLLEY: ["bean",5,0.26,FIRE],
	B.FLAME_ON_HIT: ["crumb",4,0.2,CHEESY],
	B.FROST_ON_HIT: ["chip",4,0.2,POOF],
	B.SENTRY: ["",0,0.0,CHEESY],
	B.FLAME_DEPLOYABLE: ["bean",4,0.24,FIRE],
	B.ROLLER: ["",0,0.0,SEAR],
	B.STORM_RANGED: ["star",5,0.24,SHOCK],
	B.FLAME_RANGED: ["",0,0.0,FIRE],
	B.FROST_RANGED: ["chip",5,0.28,ICE],
	B.ROT_RANGED: ["shred",3,0.26,REEK],
	B.GRISTLE_ON_HIT: ["droplet",8,0.3,BLOOD],
}
# Pieces thrown clear of a full blast.
const DEBRIS = {
	B.FIREBOLT: ["bean",6,0.3], B.OIL_FLASK: ["fry",8,0.55], B.SNOWBALL: ["chip",7,0.34], B.ACID_SPRAY: ["shred",11,0.5],
	B.STONE_SHOT: ["crumb",18,0.5], B.FLAME_BOMB: ["bean",15,0.42], B.FROST_BOMB: ["chip",14,0.55],
	B.STORM_BOMB: ["star",10,0.4], B.BACKSPLASH: ["fry",3,0.4], B.BLOOD_PRICE: ["droplet",12,0.42],
	B.KILL_STREAK: ["crumb",8,0.24], B.FERMENT: ["chip",9,0.3], B.FLAME_TRAP: ["bean",10,0.36],
	B.KINETIC_STRIKE: ["crumb",12,0.4], B.STORM_STRIKE: ["star",8,0.36], B.FROST_STRIKE: ["chip",14,0.6],
	B.TORNADO: ["droplet",8,0.42], B.NECROMANCY: ["droplet",5,0.34], B.ONION_RING: ["crumb",12,0.4],
}
# Constructs that stand on the ground: prop, size, height of its middle.
const STANDS = {
	B.KINETIC_TRAP: ["trap",1.75,0.36], B.FLAME_TRAP: ["burner",1.5,0.34], B.STICKY_TRAP: ["wad",1.5,0.42],
	B.SENTRY: ["cart",1.8,1.15], B.FLAME_DEPLOYABLE: ["pot",1.7,0.86], B.FROST_DEPLOYABLE: ["cooler",1.7,0.58],
}
const SWORDS = {B.CLEAVE:"cleaver", B.FLAME_SWEEP:"cleaver_hot", B.FROST_SWEEP:"cleaver_ice", B.GRISTLE_SWEEP:"cleaver_blood"}
# One swing. The blade, its wake and everything it sheds share these numbers.
const SWING := 0.2 # seconds from flank to flank
const SWING_ARC := 1.1 # either side of forward, the cone arsenal.gd damages
const SPIN_TIME := 0.32 # a top Cleave takes longer to go all the way round
const WAKE := 0.17 # seconds of the swing that hang behind the blade
const BLADE := 0.46 # cleaver length as a share of the reach
const HEEL := 1-BLADE*0.58 # where the steel meets the handle, as a share of the tip's reach
const RISE := 0.35 # the tip is held above the hand, so the flat faces the camera

var brush
var props
var slashes

# Point a prop's +X along an axis.
func _along(axis:Vector3, roll:=0.0) -> Basis:
	var side := axis.cross(Vector3.UP).normalized()
	if side.length_squared()<0.5: side = Vector3.BACK
	return Basis(axis,side.cross(axis),side)*Basis(Vector3.RIGHT,roll)

func _facing(spin:float) -> Basis:
	return brush.view*Basis(Vector3.BACK,spin)

func _prop(kind:String, pos:Vector3, basis:Basis, size:float):
	if size>0.01: props.put(kind,pos,basis.scaled_local(Vector3.ONE*size))

func _near(pos:Vector3) -> bool:
	return brush.eye.distance_squared_to(pos)<Brush.DETAIL_SQ

# --- Shots ------------------------------------------------------------------

func blade(s):
	var turn:float = brush.clock+s.id*0.37
	var tilt := _slice(s.pos,turn,Kit.GRISTLE)
	_prop("cleaver",s.pos,tilt,1.65)

# The Cook throws steel with the same spin as Discus, edged in red.
func _slice(pos:Vector3, turn:float, edge:int) -> Basis:
	var tilt:Basis = brush.view*Basis(Vector3.RIGHT,-0.45)*Basis(Vector3.BACK,turn*17)
	for i in 2:
		brush._floor(Brush.SWIPE,edge if i else Kit.KINETIC,pos,2.1,0,0.9,tilt*Basis(Vector3.BACK,i*PI),1.05)
	return tilt

func streak(spell:int) -> float:
	if spell==B.BACKSPLASH: return 0.0
	return SHOTS[spell][5] if SHOTS.has(spell) else 0.74

func projectile(s, spell:int, hue:int, axis:Vector3) -> void:
	var pos:Vector3 = s.pos
	var turn:float = brush.clock+s.id*0.37
	var wake := NONE
	if SHOTS.has(spell):
		var row = SHOTS[spell]
		var spin:float = turn*row[3]
		wake = row[4]
		var size:float = row[1]
		var pose:Basis
		match row[2]:
			POINT:
				# Turned a little off its line, or the camera behind only sees the end.
				pose = _along(axis.rotated(Vector3.UP,-0.45),spin)
			TUMBLE: pose = _along(axis)*Basis(Vector3.BACK,-spin)*Basis(Vector3.UP,0.5)
			FACE: pose = brush.view*Basis(Vector3.RIGHT,-0.45)*Basis(Vector3.BACK,spin)
			ROLL: pose = _along(axis)*Basis(Vector3.UP,PI/2)*Basis(Vector3.RIGHT,spin)
			BEAT:
				pose = _facing(0.12*sin(spin*0.5))
				size *= 1.0+0.22*absf(sin(spin))
		_prop(row[0],pos,pose,size)
	if not _near(pos): return
	match wake:
		NONE:
			if spell==B.KINETIC_PIERCE:
				brush._stamp(Brush.SWIPE,hue,pos-axis*0.5,0.8,0.8,0,0.8,0.9,turn*16)
			elif hue==R.GREASE:
				# A flung gob of fat: heavy drops, no glow, or it looks like fire.
				for i in 5:
					var u := fposmod(turn*2.6+i*0.2,1.0)
					brush._stamp(Brush.DROP,hue,pos-axis*1.5*u+brush.view.x*sin(i*2.4)*0.3+Vector3.DOWN*0.6*u*u,0.45*(1.1-u),0.65*(1.1-u),0,1,0.65)
			else:
				# Raw flame, with nothing solid inside.
				var phase := fposmod(turn*1.6,1.0)
				brush._stamp(Brush.GLOW,hue,pos,1.7,1.7,0,0.6,1.1)
				brush._stamp(Brush.FLAME,hue,pos,0.95,1.35,phase)
				brush._stamp(Brush.FLAME,hue,pos-axis*0.6,0.6,0.9,fposmod(phase+0.4,1.0))
		FLAMES:
			var big:float = SHOTS[spell][1]
			brush._stamp(Brush.GLOW,R.FIRE,pos,1.7*big,1.7*big,0,0.5,1.1)
			for i in 3:
				var phase := fposmod(turn*1.7+i*0.31,1.0)
				brush._stamp(Brush.FLAME,R.FIRE,pos-axis*(0.35+0.42*i)*big+Vector3.UP*0.12*big,(1.1-0.22*i)*big,(1.45-0.25*i)*big,phase)
		DRIPS:
			var ink:int = {B.FLAME_ON_HIT:Kit.CHEESE,B.SENTRY:Kit.CHEESE,B.BUSTED_KEG:R.WATER}.get(spell,hue)
			for i in 4:
				var u := fposmod(turn*3.0+i*0.25,1.0)
				var side:float = sin(i*2.4+s.id)*0.25
				brush._stamp(Brush.DROP,ink,pos-axis*(0.3+1.5*u)+brush.view.x*side+Vector3.DOWN*0.8*u*u,0.34*(1.1-u),0.5*(1.1-u),0,1,1.05,0.3*side)
		FROST:
			for i in 4:
				var u := fposmod(turn*2.4+i*0.25,1.0)
				var out:Vector3 = brush.view.x*sin(i*2.4+s.id)*0.3+brush.view.y*cos(i*2.4)*0.3
				brush._stamp(Brush.STAR,R.SNOW,pos-axis*(0.3+1.7*u)+out,0.5*(1-u),0.5*(1-u),0,1,1.2,turn*4+i)
			brush._stamp(Brush.SMOKE,R.SNOW,pos-axis*0.8,0.9,0.8,fposmod(turn*1.5,1.0),0.6,1.0)
		ZAP:
			var beat := floorf(brush.clock*15)
			for i in 2:
				var angle := beat*2.4+i*PI
				var out:Vector3 = (brush.view.x*cos(angle)+brush.view.y*sin(angle))*0.55
				brush._link(Brush.BOLT,R.SHOCK,pos+out,pos-axis*1.1-out*0.6,0.9,fposmod(beat*0.17+i*0.3,0.6),1)
		STINK:
			for i in 3:
				var u := fposmod(turn*1.6+i/3.0,1.0)
				brush._stamp(Brush.SMOKE,R.GAS,pos-axis*(0.4+1.3*u)+Vector3.UP*0.4*u,0.7+0.6*u,0.7+0.5*u,u,0.85,0.8,i)
		CRUMBS:
			for i in 3:
				var u := fposmod(turn*3.2+i/3.0,1.0)
				var out:Vector3 = brush.view.x*sin(i*2.4+s.id)*0.28
				_prop("crumb",pos-axis*(0.3+1.4*u)+out+Vector3.DOWN*0.7*u*u,Basis(Vector3(1,1,0).normalized(),u*9+i),0.16*(1.15-u))
			brush._stamp(Brush.SMOKE,Kit.ASH,pos-axis*0.9,0.55,0.5,0.35+0.3*fposmod(turn*3,1.0),0.35,1.2)
		GOO:
			for i in 2:
				var sway:Vector3 = brush.view.y*sin(turn*14+i*PI)*0.22
				brush._link(Brush.RIBBON,Kit.STICKY,pos-axis*0.2,pos-axis*1.7+sway,0.55,0,1)
			brush._stamp(Brush.DROP,Kit.STICKY,pos-axis*1.75,0.3,0.42,0,1,1.05)
		FUSE:
			var tip:Vector3 = pos+Vector3.UP*0.5
			brush._stamp(Brush.GLOW,R.FIRE,tip,1.0,1.0,0,0.6,1.2)
			for i in 3:
				var u := fposmod(turn*4+i/3.0,1.0)
				brush._stamp(Brush.STAR,R.FIRE,tip-axis*1.1*u+Vector3.UP*0.25*sin(i*3.0),0.55*(1.1-u),0.55*(1.1-u),0,1,1.25,turn*9+i)
			brush._stamp(Brush.SMOKE,R.SNOW if spell==B.FROST_BOMB else Kit.ASH,pos-axis*0.9,0.9,0.8,fposmod(turn*2,1.0),0.7,0.9)
		ORB:
			# Something bobbing about in a ball of brine.
			var round:float = 1.5 if spell==B.TIDE_BOUNCE else 1.2
			var wobble:float = 0.08*sin(turn*19)
			brush._stamp(Brush.GLOW,R.WATER,pos,round*1.25,round*1.25,0,0.45,0.75)
			brush._stamp(Brush.BUBBLE,R.WATER,pos,round*(1+wobble),round*(1-wobble),0,1,0.95)
			for i in 3:
				var u := fposmod(turn*2.8+i/3.0,1.0)
				brush._stamp(Brush.DROP,R.WATER,pos-axis*(0.5+1.2*u)+Vector3.DOWN*0.5*u*u+brush.view.x*sin(i*2.4)*0.3,0.32*(1.1-u),0.46*(1.1-u))
		SPIN:
			for i in 2: brush._stamp(Brush.SWIPE,Kit.KINETIC,pos,1.75,1.75,0,0.85,1.0,turn*15+i*PI)
		SLICE: _slice(pos,turn,R.SNOW)
		SMOKE:
			for i in 2:
				var u := fposmod(turn*2+i*0.5,1.0)
				brush._stamp(Brush.SMOKE,Kit.ASH,pos-axis*(0.4+u)+Vector3.UP*0.5*u,0.8+0.5*u,0.7+0.4*u,u,0.7,1.0)
			brush._stamp(Brush.FLAME,R.FIRE,pos-axis*0.35+Vector3.UP*0.2,1.2,0.75,fposmod(turn*1.7,1.0),0.9,0.9)
		FIZZ:
			for i in 5:
				var u := fposmod(turn*2.2+i*0.2,1.0)
				var size := 0.42*sin(u*PI)
				brush._stamp(Brush.BUBBLE,R.GAS,pos-axis*1.3*u+Vector3.UP*(0.35+0.6*u)+brush.view.x*sin(i*2.4)*0.3,size,size,0,1,1.0)

# --- Hits -------------------------------------------------------------------

# Throw pieces out of a hit. They bounce along the floor and shrink away.
func _bits(b, kind:String, count:int, size:float, reach:float, lift:=4.2, span:=0.55) -> void:
	for i in count:
		var u:float = b.age/(span*(0.75+0.35*fposmod(i*0.618,1.0)))
		if u>=1: continue
		var angle:float = b.phase+i*2.4
		var far:float = reach*(0.45+0.55*fposmod(i*0.382+0.2,1.0))
		var pos:Vector3 = b.pos+Vector3(cos(angle),0,sin(angle))*(0.25+far*(1-(1-u)*(1-u)))
		pos.y += lift*(0.5+0.5*absf(sin(i*1.7)))*b.age-9.0*b.age*b.age
		pos.y = maxf(pos.y,b.ground.y+size*0.25)
		var pose := Basis(Vector3(cos(i*1.3),0.6,sin(i*2.1)).normalized(),b.age*13+i*1.9)
		_prop(kind,pos,pose,size*(0.8+0.4*fposmod(i*0.27,1.0))*(1-u*u*u))

func debris(b) -> void:
	if b.kind=="ignite" or not DEBRIS.has(b.spell): return
	var row = DEBRIS[b.spell]
	_bits(b,row[0],row[1],row[2],clampf(b.radius*0.95,1.2,4.6),7.5,0.95)

# A hit on one body.
func morsel(b, t:float) -> void:
	var p:Vector3 = b.pos+b.pos.direction_to(brush.eye)*0.7
	var fade := 1.0-t*t
	var snap := maxf(0,1-b.age/0.08)
	if b.kind=="shard":
		_bits(b,"chip",6+int(4*b.radius),0.42,1.5*b.radius)
		brush._stamp(Brush.STAR,R.SNOW,p,1.6*fade,1.6*fade,0,fade,1.12,t*2)
		_accent(ICE,b,p,t,fade)
		return
	var row = HITS.get(b.spell)
	if not row:
		_accent([FIRE,CHEESY,SPLASH,SHOCK,ICE,REEK,POOF,GUM,BLOOD][mini(b.hue,8)],b,p,t,fade)
		return
	if row[1]: _bits(b,row[0],row[1],row[2],1.7)
	brush._stamp(Brush.FLASH,b.hue,p,0.95,0.95,0,snap,1.1,b.phase)
	_accent(row[3],b,p,t,fade)

func _accent(kind:int, b, p:Vector3, t:float, fade:float) -> void:
	var view:Basis = brush.view
	var r:float = 0.7+0.45*b.radius
	var out := 1-pow(1-t,3)
	match kind:
		POOF:
			var ink:int = R.SNOW if b.hue==R.SNOW else Kit.ASH
			for i in 3:
				var at:Vector3 = p+(view.x*cos(i*2.1+b.phase)+view.y*sin(i*2.1+b.phase))*0.5*out
				brush._stamp(Brush.SMOKE,ink,at,(0.7+0.5*t)*r,(0.65+0.5*t)*r,0.2+0.75*t,0.8*fade,1.25,i)
		DRILL:
			for i in 6:
				var angle:float = b.phase+i*TAU/6+t*2.5
				var way:Vector3 = view.x*cos(angle)+view.y*sin(angle)
				brush._stamp(Brush.SPARK,Kit.KINETIC,p+way*(0.3+0.9*out),0.24,1.0*fade,0,fade,1.1,angle-PI/2)
			brush._stamp(Brush.SWIPE,Kit.KINETIC,p,1.7*out,1.7*out,0,fade,1.0,t*9)
		DING:
			# A pinball bumper lighting up.
			for i in 2:
				var size := (1.0+2.0*out)*(1-0.4*i)*r
				brush._stamp(Brush.BUBBLE,R.SHOCK if i else R.FIRE,p,size,size,0,fade,0.72)
			brush._stamp(Brush.STAR,R.SHOCK,p,2.4*fade,2.4*fade,0,fade,1.25,0.4+t*3)
		SLASH:
			for i in 2:
				var lean:float = b.phase+(1.1 if i else -0.5)
				brush._stamp(Brush.SPARK,Kit.KINETIC,p,0.34*fade,3.3*(0.5+0.5*out),0,fade,1.25,lean)
				brush._stamp(Brush.SWIPE,Kit.KINETIC,p,2.2*r*out,2.2*r*out,0,fade*0.8,1.0,lean+PI*i)
		SHOCK:
			for i in 4:
				var angle:float = b.phase+i*TAU/4+floorf(b.age*20)*0.9
				var way:Vector3 = view.x*cos(angle)+view.y*sin(angle)
				brush._link(Brush.BOLT,R.SHOCK,p,p+way*1.5*r,1.0,t*0.8,fade)
			brush._stamp(Brush.GLOW,R.SHOCK,p,2.0*r,2.0*r,0,0.55*fade,1.0)
		ICE:
			for i in 6:
				var angle:float = b.phase+i*TAU/6
				var way:Vector3 = view.x*cos(angle)+view.y*sin(angle)
				brush._stamp(Brush.SHARD,R.SNOW,p+way*0.75*out*r,0.42*r,1.25*r*minf(1,t*7),0,1,0.9,angle-PI/2,t*t)
		SPLASH:
			brush._stamp(Brush.SPLAT,R.WATER,p,2.1*r*out,2.1*r*out,0,1,0.85,b.phase,t*t)
			brush._stamp(Brush.CROWN,R.WATER,p+Vector3.UP*0.4,2.0*r,2.1*sin(PI*pow(t,0.6)),0,fade)
			_ooze(b,R.WATER,t,6)
		GUM:
			brush._stamp(Brush.SPLAT,Kit.STICKY,p,2.3*r*out,2.3*r*out,0,1,0.9,b.phase,t*t*t)
			for i in 4:
				var angle:float = b.phase+i*TAU/4+0.4
				var way:Vector3 = view.x*cos(angle)+view.y*sin(angle)
				brush._link(Brush.RIBBON,Kit.STICKY,p+way*1.6*r*out,p,0.4*fade,0,1)
		FIRE:
			brush._stamp(Brush.BLAST,R.FIRE,p,2.3*r,2.1*r,t,1,0.95)
			for i in 3:
				brush._stamp(Brush.FLAME,R.FIRE,p+view.x*(i-1)*0.55*r+Vector3.UP*(0.2+0.6*t),0.8*r*fade,1.3*r*fade,fposmod(t*1.6+i*0.3,1.0),1,1.0,(1-i)*0.3)
		REEK:
			for i in 3:
				brush._stamp(Brush.SMOKE,R.GAS,p+view.x*(i-1)*0.5+Vector3.UP*(0.2+0.8*t),1.1*r,1.1*r,t,0.95,0.85,i*0.8)
				var size := 0.45*sin(PI*fposmod(t*1.6+i*0.3,1.0))
				brush._stamp(Brush.BUBBLE,R.GAS,p+view.x*sin(i*2.4)*0.8+Vector3.UP*(0.4+t),size,size,0,1,1.0)
		BLOOD:
			brush._stamp(Brush.SPLAT,Kit.GRISTLE,p,2.0*r*out,2.0*r*out,0,1,0.62,b.phase,t*t)
			_ooze(b,Kit.GRISTLE,t,5)
		SEAR:
			# Three grill marks burnt across the target.
			for i in 3:
				var at:Vector3 = p+view.y*(i-1)*0.48
				brush._stamp(Brush.SPARK,Kit.ASH,at,0.5*fade,2.7*minf(1,t*6),0,1,0.5,PI/2-0.35,t*t)
			brush._stamp(Brush.SMOKE,Kit.ASH,p+Vector3.UP*(0.5+t),1.4,1.4,t,0.75,1.0)
		CHEESY:
			var ink:int = R.GREASE if b.hue==R.GREASE else Kit.CHEESE
			brush._stamp(Brush.SPLAT,ink,p,1.9*r*out,1.9*r*out,0,1,0.9,b.phase,t*t)
			_ooze(b,ink,t,5)

func _ooze(b, ink:int, t:float, count:int) -> void:
	for i in count:
		var angle:float = b.phase+i*2.4
		var at:Vector3 = b.pos+Vector3(cos(angle),0,sin(angle))*(0.3+1.5*t)
		at.y += 3.2*(0.5+0.5*absf(sin(i*1.7)))*b.age-7.5*b.age*b.age
		brush._stamp(Brush.DROP,ink,at,0.34*(1-t*t),0.56*(1-t*t),0,1,0.9,cos(angle)*0.6)

# Blasts with a staging of their own. Returns false to use the one for the school.
func course(b, t:float) -> bool:
	var g:Vector3 = b.ground
	var r:float = b.radius
	var age:float = b.age
	var fade := 1.0-t*t
	var out := 1-pow(1-t,3)
	var view:Basis = brush.view
	if b.kind=="ignite": return false
	match b.spell:
		B.FRYER:
			# A ring of boiling oil with chips bobbing in it.
			brush._floor(Brush.WISPS,R.GREASE,g,r*2.0,0,0.7*fade,b.slope,1.0)
			brush._floor(Brush.BURST,R.GREASE,g,r*2.2,0.3+0.3*t,0.8*fade,b.slope,0.9)
			for i in 10:
				var at:Vector3 = g+Vector3.RIGHT.rotated(Vector3.UP,i*2.4)*r*(0.35+0.6*fposmod(i*0.382,1.0))
				var u := fposmod(brush.clock*1.7+i*0.31,1.0)
				var size := (0.35+0.4*fposmod(i*0.27,1.0))*sin(u*PI)
				brush._stamp(Brush.BUBBLE,R.GREASE,at+Vector3.UP*(0.1+0.5*u),size,size,0,1,1.0)
			for i in 5:
				var angle:float = i*TAU/5+brush.clock*0.9
				_prop("fry",g+Vector3(cos(angle),0,sin(angle))*r*0.8+Vector3.UP*(0.2+0.14*sin(brush.clock*7+i*2)),Basis(Vector3.UP,-angle+i)*Basis(Vector3.BACK,0.4*sin(brush.clock*5+i)),0.8)
		B.FROST_AURA:
			# Freezer fog rolling over the floor, snow falling through it.
			brush._floor(Brush.CRACKS,R.SNOW,g,r*2.0,0,0.7*fade,b.slope,0.9)
			for i in 7:
				var angle:float = i*TAU/7+brush.clock*0.35
				var at:Vector3 = g+Vector3(cos(angle),0,sin(angle))*r*0.86
				brush._stamp(Brush.SMOKE,R.SNOW,at+Vector3.UP*0.45,2.6,1.7,0.12+0.35*t,0.9*fade,1.0)
			for i in 9:
				var u := fposmod(brush.clock*0.6+i*0.37,1.0)
				var angle := i*2.4
				var at:Vector3 = g+Vector3(cos(angle),0,sin(angle))*r*(0.4+0.07*i)+Vector3.UP*2.6*(1-u)
				_prop("snowflake",at,_facing(brush.clock*2+i),0.6*sin(u*PI))
		B.ROT_AURA:
			# Columns of stink that waver as they rise.
			brush._floor(Brush.WISPS,R.GAS,g,r*1.9,0,0.8*fade,b.slope,1.0)
			for i in 7:
				var angle := i*TAU/7+0.4
				var base:Vector3 = g+Vector3(cos(angle),0,sin(angle))*r*(0.62+0.2*(i%2))
				for k in 4:
					var u := fposmod(brush.clock*0.8+k*0.25+i*0.13,1.0)
					var at:Vector3 = base+Vector3.UP*2.7*u+view.x*0.4*sin(u*9+i)
					brush._stamp(Brush.SMOKE,R.GAS,at,0.55+0.45*u,0.65+0.4*u,0.1+0.75*u,0.9*sqrt(fade),0.85,i+k)
		B.GRISTLE_AURA:
			brush._floor(Brush.BURST,Kit.GRISTLE,g,r*2.2,t,0.8,b.slope)
			for i in 6:
				var angle:float = i*TAU/6+b.phase
				var way := Vector3(cos(angle),0,sin(angle))
				_prop("droplet",b.pos+way*(0.6+r*0.8*out)+Vector3.UP*(1.6*t-2.6*t*t),_along(way),0.42*fade)
				brush._stamp(Brush.SMOKE,Kit.GRISTLE,g+way*r*0.55+Vector3.UP*(0.4+1.2*t),0.8,0.9,t,0.5*fade,0.8)
		B.FROST_CONTROL:
			# A wall of ice bursts outward from a snowflake that opens underfoot.
			brush._floor(Brush.CRACKS,R.SNOW,g,r*2.1*out,0,fade,b.slope,1.2)
			for i in 14:
				var angle := i*TAU/14
				var way := Vector3(cos(angle),0,sin(angle))
				var h := 2.6*sin(PI*pow(t,0.45))*(0.75+0.25*sin(i*2.4))
				brush._stamp(Brush.SHARD,R.SNOW,g+way*r*0.85*out+Vector3.UP*h*0.4,0.95,h,0,1,0.95,-way.dot(view.x)*0.35)
			_prop("snowflake",g+Vector3.UP*0.2,b.slope*Basis(Vector3.BACK,t*1.4),r*0.62*out*(1-t*t*t))
		B.STICKY_CONTROL:
			# A net of gum pinned down around its target.
			brush._floor(Brush.SPLAT,Kit.STICKY,g,r*2.0*out,0,1,b.slope,0.8,t*t*t)
			for i in 9:
				var angle := i*TAU/9
				var end:Vector3 = g+Vector3(cos(angle),0,sin(angle))*r*0.85*out
				brush._link(Brush.RIBBON,Kit.STICKY,end,g+Vector3.UP*2.5*(1-0.5*t),0.75*fade,0,1)
				_prop("gumball",end+Vector3.UP*0.2,Basis.IDENTITY,0.4*fade)
			_prop("wad",g+Vector3.UP*(2.6-1.4*t),Basis(Vector3.UP,t*3),1.5*fade)
		B.KINETIC_TRAP:
			# Two jaws of steel meet over the plate.
			var shut := minf(1,age/0.07)
			_prop("trap",g+Vector3.UP*(0.4+0.9*sin(PI*minf(1,t*1.6))),Basis(Vector3.UP,b.phase)*Basis(Vector3.BACK,t*7),1.4*fade)
			for side in [-1,1]:
				brush._stamp(Brush.SWIPE,Kit.ASH if t>0.5 else Kit.KINETIC,b.pos+view.x*side*1.6*(1-shut),4.0,4.0,0,fade,1.15,side*(PI/2-0.25*shut))
			brush._stamp(Brush.FLASH,Kit.KINETIC,b.pos,2.6,2.6,0,maxf(0,1-age/0.12),1.1)
			brush._floor(Brush.BURST,Kit.KINETIC,g,r*2.0,t,0.85,b.slope)
			for i in 6:
				var angle:float = b.phase+i*TAU/6
				var way:Vector3 = view.x*cos(angle)+view.y*sin(angle)
				brush._stamp(Brush.SPARK,Kit.KINETIC,b.pos+way*(0.8+1.9*out),0.3,1.2*fade,0,fade,1.1,angle-PI/2)
		B.FLAME_TRAP:
			# The pan goes up in one tall column.
			brush._floor(Brush.BURST,R.FIRE,g,r*2.1,t,0.9,b.slope)
			brush._stamp(Brush.GLOW,R.FIRE,b.pos,5,5,0,0.6*fade)
			for i in 12:
				var u := fposmod(i/12.0+age*2.2,1.0)
				var angle:float = i*2.4+age*8
				var at:Vector3 = g+Vector3(cos(angle),0,sin(angle))*(1.1-0.7*u)+Vector3.UP*4.2*u*minf(1,age*6)
				brush._stamp(Brush.FLAME,R.FIRE,at,1.6*(1.1-u)*fade,2.4*(1.15-u)*fade,fposmod(age*2+i*0.2,1.0),1,0.95)
		B.STICKY_TRAP:
			# One huge bubble swells and pops.
			var swell := age/0.2
			if swell<1:
				_prop("gumball",g+Vector3.UP*0.8*swell,Basis(Vector3.UP,1.0),2.3*swell)
				brush._floor(Brush.SPLAT,Kit.STICKY,g,r*swell,0,1,b.slope,0.8)
			else:
				var u:float = (age-0.2)/(b.life-0.2)
				brush._floor(Brush.SPLAT,Kit.STICKY,g,r*(1.0+0.9*(1-pow(1-u,4))),0,1,b.slope,0.8,u*u)
				for i in 9:
					var angle:float = b.phase+i*TAU/9
					var way := Vector3(cos(angle),0,sin(angle))
					var end:Vector3 = g+way*r*0.85*(1-pow(1-u,4))+Vector3.UP*1.6*sin(PI*u)
					brush._link(Brush.RIBBON,Kit.STICKY,end,g+way*0.4+Vector3.UP*0.7,0.8*(1-u),0,1)
					brush._stamp(Brush.DROP,Kit.STICKY,end,0.5*(1-u*u),0.7*(1-u*u))
		B.FLAME_DEPLOYABLE:
			# The pot boils over.
			brush._floor(Brush.BURST,R.FIRE,g,r*2.1,t,0.75,b.slope)
			_bits(b,"bean",4,0.36,1.9,6.0)
			for i in 5:
				var angle:float = i*TAU/5+b.phase
				brush._stamp(Brush.FLAME,R.FIRE,g+Vector3(cos(angle),0,sin(angle))*r*0.75*out+Vector3.UP*0.5,1.0*fade,1.5*fade,fposmod(t+i*0.2,1.0),1,0.95)
			brush._stamp(Brush.SMOKE,Kit.ASH,g+Vector3.UP*(2.0+1.2*t),1.5,1.4,t,0.7)
		B.FROST_DEPLOYABLE:
			# Cold air spills over the lid.
			brush._floor(Brush.CRACKS,R.SNOW,g,r*2.0*out,0,0.8*fade,b.slope,0.9)
			_bits(b,"cube" if b.phase>PI else "chip",2,0.3,1.8,5.0)
			for i in 6:
				var angle:float = i*TAU/6+b.phase
				brush._stamp(Brush.SMOKE,R.SNOW,g+Vector3(cos(angle),0,sin(angle))*r*0.8*out+Vector3.UP*0.35,1.6,0.9,0.2+0.7*t,0.7*fade,0.95)
		B.KINETIC_STRIKE:
			# The mallet comes down, squashes everything flat and lifts again.
			var fall := clampf(age/0.1,0,1)
			var lift := clampf((age-0.42)/0.38,0,1)
			_prop("mallet",g+Vector3.UP*(2.3+7*(1-fall*fall)+3*lift*lift),Basis(Vector3.UP,b.phase)*Basis(Vector3.BACK,0.12*sin(age*30)*maxf(0,1-age*3)),3.4*(1-lift*lift))
			if fall<1: return true
			brush._floor(Brush.CRACKS,Kit.ASH,g,r*1.7,0,fade,b.slope,1.3)
			brush._floor(Brush.BURST,Kit.KINETIC,g,r*2.2,t,0.95,b.slope)
			for i in 8:
				var angle := i*TAU/8
				brush._stamp(Brush.SMOKE,Kit.ASH,g+Vector3(cos(angle),0,sin(angle))*(1.0+r*0.7*out)+Vector3.UP*0.4,1.7,1.3,t,0.85,1.15,i)
		B.STORM_STRIKE:
			# The sky splits open over a thundercloud.
			var top:Vector3 = g+Vector3.UP*7.0
			for i in 3: brush._stamp(Brush.SMOKE,R.SHOCK,top+view.x*(i-1)*1.8,4.0,2.4,0.3+0.6*t,0.9*fade,0.6,i)
			var beat := floorf(age*18)
			for i in 5:
				var angle:float = i*TAU/5+beat*1.3
				brush._link(Brush.BOLT,R.SHOCK,top,g+Vector3(cos(angle),0,sin(angle))*r*(0.15 if i==0 else 0.65),3.6 if i==0 else 1.9,fposmod(beat*0.13+i*0.2,0.7),fade)
			brush._floor(Brush.BURST,R.SHOCK,g,r*2.2,t,0.95,b.slope)
			brush._stamp(Brush.FLASH,R.SHOCK,b.pos,4*fade,4*fade,0,maxf(0,1-age/0.2),1.1,b.phase)
		B.FROST_STRIKE:
			# One icicle the size of a lamp post, driven into the floor.
			var fall := clampf(age/0.09,0,1)
			var melt := smoothstep(0.75,1.0,t)
			_prop("icicle",g+Vector3.UP*(1.9+8*(1-fall*fall)-2.2*melt),_along(Vector3(0.12,-1,0.06).normalized(),b.phase),3.7*(1-0.6*melt))
			if fall<1: return true
			brush._floor(Brush.CRACKS,R.SNOW,g,r*2.0*(1-pow(1-minf(1,t*4),3)),0,fade,b.slope,1.2)
			for i in 9:
				var angle:float = i*TAU/9+b.phase
				var way := Vector3(cos(angle),0,sin(angle))
				var h := (1.4+0.7*sin(i*2.4))*minf(1,age*9)*(1-melt)
				brush._stamp(Brush.SHARD,R.SNOW,g+way*r*0.42+Vector3.UP*h*0.4,0.7,h,0,1,0.95,-way.dot(view.x)*0.7)
			brush._floor(Brush.BURST,R.SNOW,g,r*2.2,minf(1,age/0.5),0.9,b.slope)
		B.STORM_BOMB:
			# Mustard everywhere, and all of it live.
			brush._floor(Brush.SPLAT,R.SHOCK,g,r*1.8*out,0,1,b.slope,1.0,t*t)
			brush._stamp(Brush.GLOW,R.SHOCK,b.pos,5,5,0,0.6*fade)
			var beat := floorf(age*18)
			for i in 7:
				var angle:float = i*TAU/7+beat*0.8
				var end:Vector3 = g+Vector3(cos(angle),0,sin(angle))*r*0.85
				brush._link(Brush.BOLT,R.SHOCK,b.pos+Vector3.UP*1.4,end,2.0,fposmod(beat*0.13+i*0.2,0.7),fade)
			_ooze(b,R.SHOCK,minf(1,t*1.3),9)
		B.ROT_BOMB:
			brush._floor(Brush.SPLAT,Kit.CHEESE,g,r*0.95*out,0,1,b.slope,0.85,t*t)
			brush._kraut(b,age,1.1)
			brush._floor(Brush.BURST,R.GAS,g,r*2.2,minf(1,age/0.5),0.8,b.slope)
			_bits(b,"flake",9,0.4,3.0,7.0,0.9)
		B.FERMENT:
			# The lid goes and it all comes up at once.
			brush._floor(Brush.SPLAT,R.GAS,g,r*2.0*out,0,1,b.slope,0.75,t*t)
			for i in 16:
				var u:float = age*1.5-i*0.035
				if u<=0 or u>=1: continue
				var at:Vector3 = b.pos+view.x*sin(i*2.4)*(0.3+1.3*u)+Vector3.UP*(3.6*u-3.1*u*u)
				var size := (0.45+0.4*fposmod(i*0.382,1.0))*sin(PI*u)
				brush._stamp(Brush.BUBBLE,R.GAS,at,size,size,0,1,1.05)
			_prop("jar",b.pos+Vector3.UP*0.2,Basis(Vector3.BACK,0.3*sin(age*40)),1.1*maxf(0,1-age/0.14))
			_bits(b,"shred",7,0.4,2.2,7.0,0.8)
		B.BLOOD_PRICE:
			# The heart swells once more and bursts.
			_prop("heart",b.pos+Vector3.UP*0.8*t,_facing(0),2.0*sin(PI*minf(1,0.3+t*1.4)))
			brush._floor(Brush.SPLAT,Kit.GRISTLE,g,r*1.7*out,0,1,b.slope,0.6,t*t)
			brush._floor(Brush.BURST,Kit.GRISTLE,g,r*2.1,t,0.8,b.slope)
			_ooze(b,Kit.GRISTLE,t,7)
		B.KILL_STREAK:
			brush._stamp(Brush.BLAST,R.FIRE,b.pos,r*1.8,r*1.6,t,1,0.95)
			for i in 3:
				var size := r*(0.7+0.5*i)*(0.4+0.6*out)
				brush._stamp(Brush.SWIPE,Kit.KINETIC,b.pos,size,size,0,fade,1.1,t*8+i*2.1)
			for i in 5:
				var at:Vector3 = g+Vector3.RIGHT.rotated(Vector3.UP,i*TAU/5)*r*0.55*out+Vector3.UP*0.6
				brush._stamp(Brush.FLAME,R.FIRE,at,0.9*fade,1.5*fade,fposmod(t*1.6+i*0.23,1.0))
		B.STONE_SHOT:
			brush._floor(Brush.BURST,Kit.KINETIC,g,r*2.1,t,0.85,b.slope)
			for i in 6:
				var angle:float = i*TAU/6+b.phase
				brush._stamp(Brush.SMOKE,Kit.ASH,b.pos+Vector3(cos(angle),0.2,sin(angle))*r*0.55*out,1.6,1.4,t,0.8,1.25,i)
		B.TORNADO:
			brush._floor(Brush.SPLAT,Kit.GRISTLE,g,r*1.5*out,0,0.9,b.slope,0.55,t*t)
			_ooze(b,Kit.GRISTLE,t,8)
		B.NECROMANCY:
			# A pair of jaws snaps shut.
			var shut := minf(1,age/0.1)
			for side in [-1,1]:
				brush._stamp(Brush.SWIPE,Kit.GRISTLE,b.pos+view.y*side*(0.15+1.1*(1-shut)),r*1.3,r*1.3,0,fade,1.05,0.0 if side>0 else PI)
				for i in 4:
					brush._stamp(Brush.SPARK,R.SNOW,b.pos+view.y*side*(0.3+1.1*(1-shut))+view.x*(i-1.5)*0.42,0.24,0.55,0,fade,1.2,PI if side>0 else 0.0)
			brush._floor(Brush.SPLAT,Kit.GRISTLE,g,r*1.2,0,0.8*fade,b.slope,0.55,t*t)
		B.ONION_RING:
			brush._floor(Brush.BURST,R.SHOCK,g,r*2.2,t,0.9,b.slope)
			for i in 3: _prop("onion",b.pos+Vector3.UP*0.7*i*out,Basis(Vector3.UP,t*5+i)*Brush.FLAT,(1.6+r*0.5*out)*fade)
			for i in 5:
				var end:Vector3 = g+Vector3.RIGHT.rotated(Vector3.UP,i*TAU/5+floorf(age*18))*r*0.8
				brush._link(Brush.BOLT,R.SHOCK,b.pos,end,1.7,fposmod(t+i*0.2,0.7),fade)
		B.STICKY_BOUNCE:
			brush._floor(Brush.SPLAT,Kit.STICKY,g,r*1.8*out,0,1,b.slope,0.85,t*t)
			_accent(GUM,b,b.pos,t,fade)
			_accent(REEK,b,b.pos,t,fade)
		B.BUSTED_KEG:
			_prop("keg",g+Vector3.UP*0.55,Basis(Vector3.UP,b.phase+age*2)*Basis(Vector3.BACK,PI/2+0.2*sin(age*14)*fade),1.35*(1-t*t*t))
			return false
		_: return false
	debris(b)
	return true

# --- Swings, beams and pours ------------------------------------------------

# Returns true when the plain ribbon under a ray should be drawn too.
func line(b, t:float) -> bool:
	var delta:Vector3 = b.target-b.pos
	var fade := 1.0-t*t
	var axis := delta.normalized()
	var view:Basis = brush.view
	if b.kind in ["sweep","spin"]:
		_swing(b,axis)
		return false
	if b.kind=="pour":
		_pour(b,t)
		return false
	match b.spell:
		B.SKEWER:
			var u := sin(PI*pow(t,0.6))
			var reach := delta.length()
			# Held high and wide, or a close victim hides the whole skewer.
			var from:Vector3 = b.pos+view.x*1.3+view.y*0.75
			var way := from.direction_to(b.target+Vector3.UP*0.3)
			var at:Vector3 = from+way*(reach-3.4)*0.5*u
			# Tipped across the view so the whole stick shows, not just its end.
			_prop("kebab",at+way*1.3,_along((way-view.x*0.75+view.y*0.45).normalized(),t*7),1.9)
			brush._link(Brush.SPARK,Kit.KINETIC,at,b.target,0.5*fade,t,fade)
			for i in 2:
				brush._stamp(Brush.SWIPE,Kit.KINETIC,at+way*2.7,1.5*u,1.5*u,0,0.8*fade,1.0,t*8+i*PI)
		B.STICKY_THRUST:
			# Out fast, then the slow pull back.
			var u := minf(1,t*4) if t<0.35 else 1-pow((t-0.35)/0.65,2)
			var from:Vector3 = b.pos+view.x*0.9+view.y*0.4
			var tip:Vector3 = from.lerp(b.target+Vector3.UP*0.5,maxf(0.08,u))
			var length:float = from.distance_to(tip)
			axis = from.direction_to(tip)
			var girth := 1.5-0.6*u
			props.put("taffy",(from+tip)*0.5,_along(axis,t*9).scaled_local(Vector3(length/1.1,girth,girth)))
			_prop("wad",tip,_along(-axis)*Basis(Vector3.BACK,PI/2),0.75)
			brush._stamp(Brush.SPLAT,Kit.STICKY,tip,1.5,1.5,0,fade,0.95,t*2)
			for i in 3:
				brush._stamp(Brush.DROP,Kit.STICKY,from.lerp(tip,(i+1)/4.0)+Vector3.DOWN*(0.3+0.8*t),0.25,0.45,0,fade)
		B.FLAME_BEAM:
			# A hose of chili, beans and all.
			brush._link(Brush.RIBBON,R.FIRE,b.target,b.pos,1.3*fade,t,fade)
			for i in 12:
				var u := fposmod(brush.clock*2.0+i/12.0,1.0)
				var sway:Vector3 = (view.x*sin(i*2.4+brush.clock*9)+view.y*cos(i*2.4+brush.clock*9))*0.5
				if i%3: _prop("bean" if i%3==1 else "chili",b.pos+delta*u+sway,Basis(Vector3.ONE.normalized(),brush.clock*12+i),0.6)
				else: brush._stamp(Brush.FLAME,R.FIRE,b.pos+delta*u+sway,0.8,1.2,fposmod(u*3+i*0.2,1.0),fade)
		B.STORM_BEAM:
			# Coils of live mustard round a solid squirt.
			var beat := floorf(brush.clock*16)
			var side := axis.cross(Vector3.UP).normalized()
			var up := side.cross(axis)
			var last:Vector3 = b.pos
			for i in range(1,9):
				var angle := i*2.0+beat*1.1
				var next:Vector3 = b.pos+delta*i/8.0+(side*cos(angle)+up*sin(angle))*(0.65 if i<8 else 0.0)
				brush._link(Brush.BOLT,R.SHOCK,last,next,1.2,fposmod(beat*0.17+i*0.11,0.6),fade)
				if i%2: brush._stamp(Brush.BUBBLE,R.SHOCK,b.pos+delta*i/8.0,0.9+0.3*t,0.9+0.3*t,0,0.8*fade,1.1)
				last = next
			return true
		B.KINETIC_STRIKE,B.FROST_STRIKE,B.STORM_STRIKE:
			# The blow itself belongs to the blast. Only the wind of it shows here.
			for i in 3:
				var off:Vector3 = view.x*(i-1)*1.3
				brush._link(Brush.SPARK,b.hue,b.pos.lerp(b.target,0.25)+off,b.pos.lerp(b.target,0.8)+off,0.3*fade,0,0.7*fade)
		B.STICKY_CONTROL:
			var tip:Vector3 = b.pos.lerp(b.target,minf(1,t*5))
			brush._link(Brush.RIBBON,Kit.STICKY,tip,b.pos,0.7*fade,0,1)
			_prop("gumball",tip,Basis(axis,t*9),0.7*fade)
		_:
			var width:float = b.radius*(1.0-0.72*t)
			brush._link(Brush.RIBBON,b.hue,b.target,b.pos,width,t,fade)
			for i in 6:
				var u := (i+t)/6.0
				brush._stamp(Brush.MOTIF[b.hue],b.hue,b.pos+delta*u,width*0.74,width,t,fade,1.1,u*TAU)
			brush._stamp(Brush.FLARE,b.hue,b.target,2.2,1.4,0,fade,1.35)
			return true
	return false

# Where the blade points this long after the cast. Right to left, slowing at the end.
static func swing_angle(age:float, arc:=SWING_ARC, span:=SWING) -> float:
	return arc*(1-2*pow(1-clampf(age/span,0,1),2))

# When the blade passes an angle. The inverse of the above.
static func swing_time(angle:float, arc:=SWING_ARC, span:=SWING) -> float:
	return span*(1-sqrt((1-angle/arc)*0.5))

func _swing(b, axis:Vector3) -> void:
	var age:float = b.age
	var forward := Vector3(axis.x,0,axis.z).normalized()
	if forward==Vector3.ZERO: forward = Vector3.FORWARD
	var spin:bool = b.kind=="spin"
	# Left to left by way of the back, so it slows down in view and not at the camera.
	if spin: forward = forward.rotated(Vector3.UP,-PI/2)
	var arc := PI if spin else SWING_ARC
	var span := SPIN_TIME if spin else SWING
	var angle := swing_angle(age,arc,span)
	var radial := forward.rotated(Vector3.UP,angle)
	var ahead := Vector3.UP.cross(radial)
	var out := radial*cos(RISE)+Vector3.UP*sin(RISE)
	var centre:Vector3 = b.pos+Vector3.DOWN*0.3
	var rest := clampf((age-span)/0.12,0,1)
	# The back half passes close to the player's own camera. Keep it from filling the view.
	var room := clampf(brush.eye.distance_to(centre+out*b.radius*0.75)/6.0,0.5,1.0)
	var blade := BLADE*room
	var size:float = blade*b.radius*(1-rest*rest)
	# The cutting edge is the prop's underside. It leads and the spine follows.
	if rest<1: _prop(SWORDS.get(b.spell,"cleaver"),centre+out*b.radius*(1-blade*0.5),Basis(out,-ahead,out.cross(-ahead)),size)
	var tail := swing_angle(age-WAKE,arc,span)
	if angle-tail>0.01:
		var facing := Basis(forward.cross(Vector3.UP),Vector3.UP,-forward)
		slashes.put(centre,facing.scaled_local(Vector3(cos(RISE),sin(RISE),cos(RISE))*b.radius),Color(b.hue,tail,angle,room*(1-0.5*rest)))
	# Whatever the blade is made of stays hanging in the air behind it.
	var pieces := 14 if spin else 7
	for i in pieces:
		var past := lerpf(-arc,arc,(i+0.5)/pieces)
		# Each piece starts its own clock as the blade goes by.
		var t:float = (age-swing_time(past,arc,span))/(b.life-span)
		if t<0 or t>=1: continue
		var fade := 1.0-t*t
		var way := forward.rotated(Vector3.UP,past)
		var at:Vector3 = centre+(way*cos(RISE)+Vector3.UP*sin(RISE))*b.radius*0.82
		match b.spell:
			B.FLAME_SWEEP:
				brush._stamp(Brush.FLAME,R.FIRE,at+Vector3.UP*(0.2+0.6*t),1.3*fade,2.0*fade,fposmod(t*1.7+i*0.23,1.0),1,1,0,t*t)
			B.FROST_SWEEP:
				var h := 1.9*fade
				brush._stamp(Brush.SHARD,R.SNOW,at+Vector3.DOWN*0.4,0.8*fade,h,0,1,0.95,-way.dot(brush.view.x)*0.5)
			B.GRISTLE_SWEEP:
				_prop("droplet",at+way*t+Vector3.UP*(0.5*sin(i*2.4)-2.2*t*t),_along(way),0.5*fade)
				if i%2: brush._stamp(Brush.SPLAT,Kit.GRISTLE,at,1.3*fade,1.3*fade,0,fade,0.6,i,t*t)
			_:
				if i%2==0: brush._stamp(Brush.STAR,R.SNOW,at,1.1*fade,1.1*fade,0,fade,1.2,t*4+i)

func _pour(b, t:float) -> void:
	var fade := 1.0-t*t
	if b.spell==B.SQUEEZE_BOTTLE:
		var at:Vector3 = b.pos.lerp(b.target,0.75)+Vector3.UP*0.75
		var squeeze := 1+0.14*sin(t*26)
		props.put("syrup",at,Basis(Vector3.BACK,0.25*sin(t*13)).scaled_local(Vector3(1.0/squeeze,squeeze,1.0/squeeze)*1.05*fade))
		brush._link(Brush.RIBBON,Kit.STICKY,b.target,at+Vector3.DOWN*0.4,0.5*fade,t,1)
		brush._floor(Brush.SPLAT,Kit.STICKY,b.target+Vector3.UP*0.15,2.2*minf(1,t*3),0,fade,Brush.FLAT,0.95)
		return
	# Nacho cheese: a thick rope through the air, then chips raining into it.
	var head := minf(1,t*2.6)
	var last:Vector3 = b.pos
	for i in range(1,7):
		var u := head*i/6.0
		var next:Vector3 = b.pos.lerp(b.target,u)+Vector3.UP*2.2*sin(PI*u)
		brush._link(Brush.RIBBON,Kit.CHEESE,next,last,0.75*fade,0,1)
		last = next
	for i in 7:
		var u := t*1.5-i*0.07
		if u<=0 or u>=1: continue
		var angle := i*2.4
		var goal:Vector3 = b.target+Vector3(cos(angle),0,sin(angle))*b.radius*0.7
		_prop("nacho",b.pos.lerp(goal,u)+Vector3.UP*2.8*sin(PI*u),Basis(Vector3(1,0.4,sin(i)).normalized(),t*11+i),0.7)
	if head>=1:
		brush._stamp(Brush.CROWN,Kit.CHEESE,b.target+Vector3.UP*0.6,2.2,1.8*fade,0,fade)

# --- Constructs -------------------------------------------------------------

# The way something is walking, remembered between frames.
func _heading(f) -> Vector3:
	var step:Vector3 = f.pos-f.get("was",f.pos)
	f.was = f.pos
	step.y = 0
	if step.length_squared()>0.00001: f.way = step.normalized().lerp(f.get("way",step.normalized()),0.8).normalized()
	var way:Vector3 = f.get("way",Vector3.FORWARD)
	return way if way!=Vector3.ZERO else Vector3.FORWARD

# Count strides from ground covered, so feet keep time with any speed. gait is
# the step in radians and pace runs from 0 standing to 1 at a summon's top speed.
func _march(f, stride:float) -> Vector3:
	var gone:Vector3 = f.pos-f.get("was",f.pos)
	gone.y = 0
	var dt:float = clampf(brush.clock-f.get("seen",brush.clock),0,0.1)
	f.seen = brush.clock
	f.gait = fposmod(f.get("gait",f.id*1.3)+gone.length()*PI/stride,TAU)
	if dt>0: f.pace = lerpf(f.get("pace",0.0),minf(gone.length()/dt/6,1),1-exp(-10*dt))
	f.way = _heading(f)
	return f.way

func _limb(kind:String, body:Transform3D, joint:Vector3, turn:Basis) -> void:
	props.put(kind,body*joint,body.basis*turn)

# Joints below match the bodies in tools/build_props.py, in metres before scaling.
# Both stand a little high, clear of the splats drawn under them.
# He lumbers after them, then stands and pounds with the big fist.
func _beefcake(f, clock:float) -> void:
	var way := _march(f,1.5)
	var pace:float = f.get("pace",0.0)
	var step := sin(f.gait)
	var pound := pow(maxf(0,sin(clock*TAU)),2)*(1-pace)
	var sway := Basis(Vector3.UP,0.16*step*pace)*Basis(Vector3.BACK,0.1*step*pace)*Basis(Vector3.RIGHT,0.1*pace+0.16*pound)
	var root := Transform3D(Basis(Vector3.UP,atan2(way.x,way.z)).scaled_local(Vector3.ONE*2.1),f.pos+Vector3.UP*0.1)
	var body := root*Transform3D(sway,Vector3.UP*(0.05*absf(cos(f.gait))*pace+0.012*sin(clock*5)))
	props.put("beefcake",body.origin,body.basis)
	_limb("beef_fist",body,Vector3(-0.39,0.7,0),Basis(Vector3.RIGHT,-0.5*step*pace-1.9*pound))
	_limb("beef_coil",body,Vector3(0.38,0.69,0),Basis(Vector3.RIGHT,0.3*step*pace-0.25*pound))
	for side in [-1,1]:
		var lift := maxf(0,cos(f.gait)*side)*0.09*pace
		_limb("beef_leg",root,Vector3(0.155*side,0.293+lift,0),Basis(Vector3.RIGHT,-0.6*step*side*pace))

# It scuttles upright, claws out, head lolling.
func _sausage(f, clock:float, grow:float) -> void:
	var way := _march(f,0.8*grow)
	var pace:float = f.get("pace",0.0)
	var step := sin(f.gait)
	var twitch := sin(clock*23)*maxf(0,sin(clock*3.1))
	var sway := Basis(Vector3.BACK,0.12*step*pace+0.08*sin(clock*2.3))*Basis(Vector3.RIGHT,0.08+0.2*pace+0.03*twitch)
	var root := Transform3D(Basis(Vector3.UP,atan2(way.x,way.z)).scaled_local(Vector3.ONE*1.45*grow),f.pos+Vector3.UP*0.16)
	var body := root*Transform3D(sway,Vector3.UP*0.05*absf(cos(f.gait))*pace)
	props.put("sausage",body.origin,body.basis)
	for side in [-1,1]:
		var grab := 1.35+0.22*sin(clock*7+side*1.3)+0.12*twitch
		_limb("sausage_arm",body,Vector3(0.145*side,0.66,0.03),Basis(Vector3.UP,0.28*side)*Basis(Vector3.RIGHT,-grab))
		var lift := maxf(0,cos(f.gait)*side)*0.12*pace
		_limb("sausage_leg",root,Vector3(0.075*side,0.367+lift,-0.04),Basis(Vector3.RIGHT,-0.75*step*side*pace))

func construct(f, spell:int) -> void:
	var pos:Vector3 = f.pos+Vector3.UP*0.16
	var clock:float = brush.clock+f.id*0.21
	var phase := fposmod(clock,1.0)
	var close := _near(pos)
	# Fused parts are larger or smaller versions of the ordinary construct.
	var grow:float = clampf(f.radius/4.0,0.7,1.6)
	if STANDS.has(spell):
		var row = STANDS[spell]
		var sway := Basis(Vector3.UP,f.id*1.3 if B.SPELLS[spell].kind=="Trap" else 0.45)
		_prop(row[0],f.pos+Vector3.UP*row[2],sway,row[1])
	match spell:
		B.KINETIC_TRAP:
			if close: brush._stamp(Brush.STAR,Kit.KINETIC,pos+Vector3.UP*0.75,0.7*sin(phase*PI),0.7*sin(phase*PI),0,1,1.2,clock)
		B.FLAME_TRAP:
			if not close: return
			for i in 4:
				var angle := i*TAU/4+0.6
				brush._stamp(Brush.FLAME,R.FIRE,pos+Vector3(cos(angle),0,sin(angle))*0.55+Vector3.UP*0.2,0.55,0.8,fposmod(clock*1.4+i*0.27,1.0))
			brush._stamp(Brush.SMOKE,Kit.ASH,pos+Vector3.UP*(0.9+phase),0.9,0.9,phase,0.7)
		B.STICKY_TRAP:
			if close: brush._floor(Brush.SPLAT,Kit.STICKY,pos,3.6,0,0.9,Brush.FLAT,0.85)
		B.SENTRY:
			if close: brush._stamp(Brush.STAR,R.SHOCK,pos+Vector3.UP*2.4,0.8*sin(phase*PI),0.8*sin(phase*PI),0,1,1.2,clock*3)
		B.FLAME_DEPLOYABLE:
			if not close: return
			for i in 5:
				var angle := i*TAU/5
				brush._stamp(Brush.FLAME,R.FIRE,pos+Vector3(cos(angle),0,sin(angle))*0.75+Vector3.UP*0.2,0.7,1.0,fposmod(clock*1.4+i*0.23,1.0))
			for i in 2:
				var u := fposmod(clock*0.9+i*0.5,1.0)
				brush._stamp(Brush.SMOKE,Kit.ASH,pos+Vector3.UP*(1.9+1.3*u),1.0+0.5*u,1.0+0.5*u,u,0.7)
		B.FROST_DEPLOYABLE:
			if not close: return
			for i in 3:
				var u := fposmod(clock*0.8+i/3.0,1.0)
				brush._stamp(Brush.SMOKE,R.SNOW,pos+brush.view.x*(i-1)*(0.7+0.5*u)+Vector3.UP*(1.1-0.7*u),1.1,0.7,0.2+0.6*u,0.75)
				brush._stamp(Brush.STAR,R.SNOW,pos+brush.view.x*sin(i*2.4)+Vector3.UP*(1.2+0.5*u),0.5*sin(u*PI),0.5*sin(u*PI),0,1,1.2)
		B.ONION_RING:
			var lift:float = 0.84 if grow==1.0 else 0.9
			if grow==1.0: grow = 0.65
			var at:Vector3 = pos+Vector3.UP*lift
			_prop("onion",at,Basis(brush.view.x,0.75+0.25*sin(clock*3))*Basis(Vector3.UP,clock*9)*Brush.FLAT,1.55*grow)
			if not close: return
			brush._floor(Brush.SWIPE,Kit.KINETIC,at,2.4*grow,0,0.8,Brush.FLAT*Basis(Vector3.BACK,clock*9),1.0)
			for i in 2:
				var u := fposmod(clock*2.5+i*0.5,1.0)
				_prop("crumb",at+Vector3(sin(i*2.4+clock),-0.9*u*u,cos(i*2.4+clock))*0.7*minf(grow,1.0),Basis(Vector3.RIGHT,u*9),0.14*(1-u))
		B.STICKY_BOUNCE:
			var at:Vector3 = pos+Vector3.UP*(f.radius*0.6+absf(sin(brush.clock*9+f.id))*0.5)
			_prop("gumball",at,Basis(_heading(f).cross(Vector3.UP),-clock*9),f.radius*1.9)
			if not close: return
			brush._floor(Brush.SPLAT,R.GAS,pos,f.radius*2.6,phase,0.6,Brush.FLAT,0.9)
			for i in 3:
				var u := fposmod(clock+i/3.0,1.0)
				brush._stamp(Brush.SMOKE,R.GAS,at+Vector3.UP*(0.4+u)*f.radius+brush.view.x*sin(i*2.4)*f.radius*0.6,f.radius,f.radius,u,0.75)
		B.TORNADO: _grinder(f,pos,clock,phase,grow,close)
		B.GRISTLE_TANK:
			_beefcake(f,clock)
			if close: brush._floor(Brush.BURST,Kit.GRISTLE,pos,6.6,1.0-phase,0.74)
		B.NECROMANCY:
			_sausage(f,clock,grow)
			if not close: return
			brush._floor(Brush.SPLAT,Kit.BLOOD,pos,1.7*grow,0,0.8,Brush.FLAT,0.9)
			brush._stamp(Brush.DROP,Kit.GRISTLE,pos+f.way*0.55*grow+Vector3.UP*(0.15+0.5*(1-phase))*grow,0.2,0.34,0,1-phase)
		_:
			if not close or not spell in Familiars.SCENES: return
			var hue:int = Kit.ramp(spell)
			for i in 3:
				var rise := fposmod(phase+i/3.0,1.0)
				var angle := clock*4.0+i*TAU/3.0
				brush._stamp(Brush.MOTIF[hue],hue,pos+Vector3(cos(angle)*0.73,1.43*rise+0.52,sin(angle)*0.73),0.34,0.5,rise,sin(rise*PI),1.2)

# The mincer rides above the crowd on a funnel of flying scraps.
func _grinder(f, pos:Vector3, clock:float, phase:float, grow:float, close:bool) -> void:
	_prop("grinder",f.pos+Vector3.UP*3.5*grow,Basis(Vector3.UP,clock*3)*Basis(Vector3.BACK,0.07*sin(clock*20)),2.6*grow)
	if not close:
		brush._stamp(Brush.SMOKE,Kit.ASH,pos+Vector3.UP*2.4,5.4,5.2,0.36,0.7)
		return
	brush._floor(Brush.BURST,Kit.KINETIC,pos,12.8*grow,1.0-phase,0.78)
	for i in 9:
		var u := fposmod(phase+i/9.0,1.0)
		var angle:float = clock*7+i*2.4
		var at:Vector3 = pos+Vector3.UP*5.6*u*grow
		var size:float = (2.4+6.4*u)*grow
		brush._floor(Brush.SWIPE,Kit.GRISTLE if i%3==0 else Kit.KINETIC,at,size,0,sin(u*PI),Basis(Vector3.UP,angle)*Basis(Vector3.RIGHT,0.38)*Brush.FLAT,1.05)
		var out := Vector3.RIGHT.rotated(Vector3.UP,angle)*size*0.38
		brush._stamp(Brush.SMOKE,Kit.ASH,at+out,size*0.55,2.2,u,0.85*sin(u*PI),1.0)
		_prop("droplet" if i%2 else "meatball",at-out,Basis(Vector3.ONE.normalized(),clock*8+i),(0.5 if i%2 else 0.42)*sin(u*PI)*grow)

# Shaved ice: soft drifts with the syrup still in them, not spikes.
func slush(b, age:float, size:float) -> void:
	var fade := smoothstep(0.7,1.38,age)
	var out := 1-pow(1-minf(age*3,1),3)
	brush._floor(Brush.SPLAT,R.SNOW,b.ground,b.radius*2.1*out,0,0.96,b.slope,1.15,fade)
	for i in 10:
		var a := (age-(i%4)*0.02)/1.2
		if a<0 or a>1: continue
		var way := Vector3.RIGHT.rotated(Vector3.UP,i*2.4)
		var at:Vector3 = b.ground+way*(0.4+0.19*i)*out*size+Vector3.UP*(0.45+1.5*sin(PI*minf(1,a*1.6))*(1-0.07*i))*size
		var ink:int = [R.SNOW,Kit.STICKY,R.SNOW,R.WATER,R.SNOW][i%5]
		var width:float = (1.5+0.8*a)*size
		brush._stamp(Brush.SMOKE,ink,at,width,width,0.12+0.8*a,1,1.15 if ink==R.SNOW else 0.95,i*0.7)
	for i in 6:
		var shine := sin(age*11+i*13.0)*0.7*(1-fade)
		if shine>0: brush._stamp(Brush.STAR,R.SNOW,b.ground+Vector3(sin(i*2.4)*1.7,0.7+0.3*i,cos(i*2.4)*1.7)*size,shine,shine,0,1,1.2,age)
