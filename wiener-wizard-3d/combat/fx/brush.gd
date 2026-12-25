extends RefCounted

# One atlas, one quad batch. Tile indices match vfxgen/game.py.
const B = preload("../spellbook.gd")
const R = preload("../rules.gd")
const Kit = preload("kit.gd")
enum { SPLAT, CROWN, DROP, BUBBLE, SHARD, RIBBON, SPARK, STAR, FLASH, GLOW, FLARE,
		CRACKS, CAUSTICS, WISPS, CLOUD, SWIPE }
enum { BURST = 16, BLAST = 32, BOLT = 48, SMOKE = 64, FLAME = 80 }
const MOTIF = [FLAME,DROP,DROP,STAR,SHARD,BUBBLE,SPARK,DROP,DROP,SMOKE,DROP]
const FRAGMENT = [SPARK,DROP,DROP,SPARK,SHARD,BUBBLE,SPARK,DROP,DROP,SPARK,DROP]
const DETAIL_SQ := 32.0*32.0
const FLAT := Basis(Vector3.RIGHT,-PI/2)
var batch
var fragments
var plates # Set up by spell_fx. Decides what each spell looks like.
var view := Basis.IDENTITY
var eye := Vector3.ZERO
var clock := 0.0

func begin(camera:Basis, point:Vector3, time:float):
	view = camera
	eye = point
	clock = time

func _tile(mask:int, progress:float) -> int:
	if mask<16: return mask
	var count := 25 if mask==FLAME else 16
	return mask+clampi(int(progress*count),0,count-1)

func _stamp(mask:int, hue:int, pos:Vector3, w:float, h:float, t:=0.0, opacity:=1.0, heat:=1.0, spin:=0.0, dissolve:=0.0):
	if opacity<=0.01 or w<=0.001 or h<=0.001: return
	var basis := view if spin==0 else view*Basis(Vector3.BACK,spin)
	batch.put(pos,basis.scaled_local(Vector3(w,h,1)),Color(hue+0.5*dissolve,_tile(mask,t),opacity,heat))

func _floor(mask:int, hue:int, pos:Vector3, size:float, t:float, opacity:float, basis:=FLAT, heat:=1.0, dissolve:=0.0):
	if opacity<=0.01 or size<=0.001: return
	batch.put(pos,basis.scaled_local(Vector3(size,size,1)),Color(hue+0.5*dissolve,_tile(mask,t),opacity,heat))

func _link(mask:int, hue:int, a:Vector3, b:Vector3, width:float, t:float, opacity:float):
	var delta := b-a
	if delta.length_squared()<0.001 or width<0.001: return
	var axis := delta.normalized()
	var side := axis.cross(eye-a).normalized()
	if side.length_squared()<0.5: side = axis.cross(view.x).normalized()
	var normal := axis.cross(side)
	var basis := Basis(delta*1.08,side*width,normal)
	if mask==BOLT or mask==SPARK: basis = Basis(side*width,-delta*1.13,normal)
	batch.put((a+b)*0.5,basis,Color(hue,_tile(mask,t),opacity,1.12))

func arc(b,t:float):
	# Damage endpoints are inside a victim. Put the glint on the near face.
	var face:Vector3 = b.target+b.target.direction_to(eye)*1.04
	if b.radius>=0.99:
		_link(BOLT,R.SHOCK,b.target+Vector3.UP*6.0,face,3.9,t*0.72,1-t*t)
	_stamp(GLOW,R.SHOCK,face,3.7,3.7,0,0.72*(1-t*t),1.16)
	_stamp(BURST,R.SHOCK,face,2.1,2.1,t,0.54*(1-t),0.8)
	_stamp(STAR,R.SHOCK,face,1.85,1.85,0,1-t*t,1.18,0.39+t)
	_stamp(FLARE,R.SHOCK,face,4.2,1.35,0,1-t,1.44,-0.06)

# The lineup uses seconds after contact. Keep the flash, expansion and
# residue on independent clocks, including when spells overlap.
func lifetime(b) -> float:
	if b.kind=="ray" and B.SPELLS[b.spell].kind in ["Strike","Thrust"]: return 0.34
	if b.kind=="ray": return 0.2
	if b.kind=="shard" or b.radius<=1.2 or b.kind in ["sweep","pour"]: return 0.55
	if b.spell==B.BACKSPLASH: return 0.55
	if B.SPELLS[b.spell].kind in ["Aura","Control","Deployable","Summon"]: return 0.55
	if b.spell in [B.KINETIC_TRAP,B.FLAME_TRAP,B.STICKY_TRAP,B.KINETIC_STRIKE,B.KILL_STREAK]: return 0.8
	match b.hue:
		R.FIRE: return 1.32
		R.GREASE,R.WATER,R.GAS: return 1.54
		R.SNOW: return 1.38
	return 0.8

func impact(b):
	var hue:int = b.hue
	var p:Vector3 = b.pos
	var r:float = b.radius
	var age:float = b.age
	var kind:String = B.SPELLS[b.spell].kind
	var close := eye.distance_squared_to(p)<DETAIL_SQ
	var t:float = age/b.life
	var fade := 1.0-t*t
	var flash := maxf(0,1-age/0.18)
	if b.kind=="shard" or r<=1.2:
		if close: plates.morsel(b,t)
		else: _stamp(STAR,hue,p,1.6*fade,1.6*fade,0,fade,1.12,t*2)
		return
	if not close:
		_floor(BURST,hue,b.ground,r*2.24,t,0.94,b.slope,0.92)
		_stamp(FLASH,hue,p,4.2,4.2,0,flash)
		return
	if plates.course(b,t): return
	plates.debris(b)
	if age<0.52 and hue!=R.GREASE and (hue!=R.GAS or kind=="Explosive"):
		_floor(BURST,hue,b.ground,r*2.24,age/0.52,0.94,b.slope,0.92)
	# A single quad mesh emits the 34 velocity-aligned fragments and
	# their glints. Keep the silhouette compact on rapid secondary hits.
	var size := clampf(r/float(R.RADIUS[b.type]),0.62,1.28)
	var secondary:bool = b.kind=="ignite" or b.spell==B.BACKSPLASH
	if secondary: size *= 0.62
	if age<1.02 and not secondary:
		var mask:int = FRAGMENT[hue]
		fragments.put(p,Basis(Vector3.UP,b.phase).scaled(Vector3.ONE*size),Color(hue,mask,age,1.0))
	if age<0.58:
		_stamp(GLOW,hue,p,6*size,6*size,0,0.61*(1-age/0.58),0.93)
	match hue:
		R.FIRE: _chili(b,age,size)
		R.GREASE,R.WATER: _splash(b,age,size)
		R.SNOW:
			if b.spell==B.SNOWBALL: plates.slush(b,age,size)
			else: _frost(b,age,size)
		R.GAS: _kraut(b,age,size)
		R.SHOCK:
			for i in 4:
				var at:Vector3 = p+Vector3.RIGHT.rotated(Vector3.UP,i*PI/2)*r*0.8
				_link(BOLT,hue,p,at,2.0,t,fade)
		Kit.KINETIC:
			_stamp(SMOKE,Kit.ASH,p,r*1.28,r*1.04,t,fade*0.66,0.95)
			_stamp(FLASH,hue,p,r*fade,r*fade,0,fade,0.77,t)
		_:
			_floor(SPLAT,hue,b.ground,r*1.74,t,fade,b.slope,0.94,t*t)
			_jets(b,age,size)
	if flash>0 and not secondary:
		var width := (5.6-2.6*flash)*size
		_stamp(FLASH,hue,p,width,width,0,flash,1.0,0.22)
		_stamp(FLARE,hue,p,8.5*size,3.5*size,0,flash,1.8,-0.06)

func _chili(b,age:float,size:float):
	var base:Vector3 = b.ground
	var hit:Vector3 = b.pos
	if age<1.04:
		_floor(WISPS,R.FIRE,base,5.4*size,0,0.94,b.slope,0.84,age*age)
	# Back to front within the batch. Smoke must never hide the core.
	if age>0.18:
		var a := (age-0.18)/1.14
		for i in 3:
			var at := hit+(view.x*(i-1)*(0.57+a)+Vector3.UP*(0.5+1.75*a+0.43*(i%2)))*size
			var width := (2.6+a*1.8)*size
			_stamp(SMOKE,Kit.ASH,at,width,width,a,0.89,0.84,0.5*i)
	if age<0.86:
		_stamp(BLAST,R.FIRE,hit+Vector3.UP*(0.48+age)*size,5.8*size,4.9*size,age/0.86,1,0.78)
	for i in 9:
		var u := age/(1.09+0.32*sin(i*12.3))
		if u>=1: continue
		var offset := Vector3.RIGHT.rotated(Vector3.UP,i*2.4)*(0.48+i*0.18)*(1.0-pow(1.0-u,5))*size
		var h := (1.05+1.41*absf(sin(i*1.2)))*sin(PI*pow(u,0.65))*size
		_stamp(FLAME,R.FIRE,base+offset+Vector3.UP*h*0.42,h*0.97,h,fposmod(clock*1.3+i*0.21,1),1,0.80,-offset.dot(view.x)*0.17,u*u*0.68)

func _jets(b,age:float,size:float):
	for i in 8:
		var u := age/(0.39+0.35*absf(sin(i*2.15)))
		if u>=1: continue
		var dir := Vector3.RIGHT.rotated(Vector3.UP,i*2.4)
		var jet := dir*(0.44+2.44*u)
		jet.y = (1.02+0.9*absf(sin(i*1.2)))*u*(1-u)*4.0
		var w := size*(1-u*u)
		_stamp(DROP,b.hue,b.ground+jet*size,0.8*w,1.69*w,0,1,0.84,-dir.dot(view.x)*(1.2-u*0.7))

func _splash(b,age:float,size:float):
	var oil:bool = b.hue==R.GREASE
	var w:float = b.radius*(0.38+1.59*(1-pow(1-minf(1,age*2.5),3)))
	var fade := smoothstep(0.97,1.54,age)
	_floor(SPLAT,b.hue,b.ground,w,0,0.96,b.slope,0.68,fade)
	if oil:
		_floor(WISPS,b.hue,b.ground,w*0.57,0,0.4*(1-fade),b.slope,0.96)
		_jets(b,age,size)
	else:
		_floor(CAUSTICS,b.hue,b.ground,w*0.4,0,0.84*(1-fade),b.slope,2.1)
		if age<0.67:
			var u := age/0.67
			var h := 4.2*sin(PI*pow(u,0.64))*size
			_floor(BURST,b.hue,b.ground,w*0.68,u,0.76,b.slope,1.05)
			for side in [-1,1]:
				var point:Vector3 = b.ground+view.x*side*w*0.136+Vector3.UP*h*0.37
				_stamp(CROWN,b.hue,point,(3.05+u)*size,h*(1+0.12*side),0,1,1,-side*(0.23+0.55*u),u*u)

func _frost(b,age:float,size:float):
	var fade := smoothstep(0.72,1.38,age)
	var w := 4.15*(1.0-pow(1-minf(age*3,1),4))*size
	_floor(CRACKS,R.SNOW,b.ground,w,0,0.84*(1-fade),b.slope,1.08,fade)
	for i in 11:
		var time := age-(i%4)*0.031
		if time<0: continue
		var reach := 0.23+0.16*i
		var p := Vector3.RIGHT.rotated(Vector3.UP,i*2.4)*reach
		var rise := 1.0-pow(1-minf(time*4.6,1),4)
		var h := (3.85-reach*1.25)*rise*(1-fade*0.66)*size
		var tilt := -p.dot(view.x)*0.44
		var axis := -view.x*sin(tilt)+Vector3.UP*cos(tilt)
		var at:Vector3 = b.ground+p*size+axis*h*0.39
		_stamp(SHARD,R.SNOW,at,0.52*size+h*0.19,h,0,1,0.76+0.13*sin(i),tilt,fade)
		var shine := sin(time*11+i*13.0)*0.86*(1-fade)
		if shine>0: _stamp(STAR,R.SNOW,at+axis*h*0.38,shine,shine,0,1,1,time)

func _kraut(b,age:float,size:float):
	var fade := smoothstep(0.94,1.54,age)
	var w := 6.3*(1.0-pow(1-minf(age*3,1),3))*size
	_floor(SPLAT,R.GAS,b.ground,w,0,0.96,b.slope,0.68,fade)
	for i in 7:
		var a := (age-i*0.057)/1.09
		if a<0 or a>1: continue
		var local := Vector3(sin(i*9.2)*(1.9-a),0.72+a*(1.88+cos(i)),cos(i*8.1))
		var width := (3.0+a)*size
		_stamp(SMOKE,R.GAS,b.ground+local*size,width,width,a,0.95,0.77,i*0.5)
	for i in 16:
		var u := fposmod(age*0.85+i*0.31,1)
		var local := Vector3(sin(i*5.3)*2.1,0.13+u*(1.1+0.98*cos(i)),cos(i*1.4)*1.3)
		var width := (0.23+0.42*absf(sin(i)))*sin(PI*u)*(1-fade)*minf(age*4,1)*size
		_stamp(BUBBLE,R.GAS,b.ground+local*size,width,width,0,1,0.92)

func flame(pos:Vector3,height:float,phase:float):
	_stamp(FLAME,R.FIRE,pos+Vector3.UP*height*0.43,1.52,height,phase,1,1.07)
