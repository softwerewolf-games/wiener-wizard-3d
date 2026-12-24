extends RefCounted

# One atlas, one quad batch. Tile indices match vfxgen/game.py.
const B = preload("../spellbook.gd")
const R = preload("../rules.gd")
const Kit = preload("kit.gd")
const Familiars = preload("../familiars/familiars.gd")
enum { SPLAT, CROWN, DROP, BUBBLE, SHARD, RIBBON, SPARK, STAR, FLASH, GLOW, FLARE,
		CRACKS, CAUSTICS, WISPS, CLOUD, SWIPE }
enum { BURST = 16, BLAST = 32, BOLT = 48, SMOKE = 64, FLAME = 80 }
const MOTIF = [FLAME,DROP,DROP,STAR,SHARD,BUBBLE,SPARK,DROP,DROP,SMOKE,DROP]
const FRAGMENT = [SPARK,DROP,DROP,SPARK,SHARD,BUBBLE,SPARK,DROP,DROP,SPARK,DROP]
const DETAIL_SQ := 32.0*32.0
const FLAT := Basis(Vector3.RIGHT,-PI/2)
var batch
var fragments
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

func projectile(s, spell:int, hue:int, axis:Vector3):
	if eye.distance_squared_to(s.pos)>DETAIL_SQ: return
	var entry = B.SPELLS[spell]
	var spin:float = clock*8+s.id
	var phase := fposmod(spin*0.16,1)
	var pos:Vector3 = s.pos
	_stamp(GLOW,hue,pos,2.3,2.3,0,0.74,1.2)
	match entry.kind:
		"Pierce":
			_link(SPARK,hue,pos-axis*0.9,pos+axis*0.73,0.28,0,1)
			if spell==B.STORM_PIERCE: _link(BOLT,hue,pos,pos-axis*2.1,1.35,phase*0.6,1)
			if spell==B.FROST_PIERCE: _stamp(SHARD,hue,pos,0.66,1.15,0,1,1.1,spin)
		"Explosive":
			_stamp(BUBBLE,hue,pos,1.28,1.28,0,1,0.92,spin)
			_stamp(FLARE,hue,pos,1.85,1.05,0,0.92,1.25,-spin)
		"Bounce","Boomerang":
			_stamp(SWIPE,hue,pos,1.52,1.52,0,1,1.13,spin*2)
			_stamp(SWIPE,hue,pos,1.25,1.25,0,1,0.85,spin*2+PI)
		"OnHit":
			for i in 4:
				var p:Vector3 = pos+view.x*0.39*cos(spin+i*PI/2)+view.y*0.39*sin(spin+i*PI/2)
				_stamp(MOTIF[hue],hue,p,0.24,0.42,phase,1,1.14,spin)
		"Gait":
			_stamp(SWIPE,hue,pos,1.4,1.4,0,1,1.15,spin*2)
			_stamp(FLAME,hue,pos-axis*0.46,1.18,1.52,phase)
		"Gimmick":
			var mask := BUBBLE if spell==B.FERMENT else (DROP if spell==B.BLOOD_PRICE else FLASH)
			_stamp(mask,hue,pos,1.13,1.13,0,0.95,1,spin)
		_:
			var size := 1.5 if spell==B.BUSTED_KEG else 1.09
			_stamp(MOTIF[hue],hue,pos,size,size*1.35,phase,1,1.08,spin if hue==Kit.KINETIC else 0.0)
			if spell==B.BACKSPLASH: _stamp(DROP,R.GREASE,pos,0.53,0.79,0,1,1.04,spin)

	_stamp(FLARE,hue,pos,1.6,1.3,0,1,1.4)

func line(b,t:float):
	var delta:Vector3 = b.target-b.pos
	var hue:int = b.hue
	var opacity := 1.0-t*t
	if b.kind=="sweep":
		# Point the arc down local -Z and sweep the tapered ends across the cone.
		var dir := delta.normalized()
		var right := dir.cross(Vector3.UP).normalized()
		if right.length_squared()<0.5: right = Vector3.RIGHT
		var facing := Basis(right,right.cross(dir),-dir)
		var scale:float = 2.13*b.radius*(0.66+0.34*(1-pow(1-t,3)))
		var swing := facing*Basis(Vector3.UP,(0.5-t)*0.62)*Basis(Vector3.BACK,0.24-0.52*t)*FLAT
		_floor(SWIPE,hue,b.pos,scale,t,opacity,swing,1.15,t*t)
		_floor(SWIPE,hue,b.pos,scale*0.77,t,opacity*0.58,swing,0.8)
		for i in 12:
			var angle := (i-5.5)*0.17
			var radial := facing*Vector3.FORWARD.rotated(Vector3.UP,angle)
			var at:Vector3 = b.pos+radial*scale*0.43+Vector3.UP*(sin(i*2.4)*0.46+t*0.46)
			var h := (0.84+1.1*absf(cos(i*1.7)))*opacity
			_stamp(MOTIF[hue],hue,at,h*0.71,h,fposmod(t+i*0.23,1),opacity,1.02,angle-0.67,t*t)
			if i%3==0:
				_stamp(STAR,hue,at+Vector3.UP*h*0.52,h*0.5,h*0.5,0,opacity,1.3,t*4)
				fragments.put(at,Basis.IDENTITY.scaled(Vector3.ONE*0.43),Color(hue,FRAGMENT[hue],t,0.47))
	elif b.kind=="pour":
		var pos:Vector3 = b.pos.lerp(b.target,minf(1,t*2.4))
		_link(RIBBON,hue,pos,b.pos,0.57,t,opacity)
		_stamp(CROWN,hue,b.target+Vector3.UP*0.46,1.35,1.45,t,opacity,1)
	elif b.spell in [B.SKEWER,B.STICKY_THRUST]:
		# A close victim can obscure the entire shaft. Wrap a rotating pair
		# of crescents around the wand and leave the reticle clear.
		var pull:bool = b.spell==B.STICKY_THRUST
		var u := 1.0-t if pull else t
		var at:Vector3 = b.pos+delta*0.11*u
		var size := 1.8+2.1*u
		_link(SPARK,hue,b.pos,b.target,1.04,t,opacity)
		for i in 2:
			var angle := u*2.7+i*PI
			_stamp(SWIPE,hue,at,size*0.76,size*0.76,0,opacity*0.6,0.86,angle-0.53)
			_stamp(SWIPE,hue,at,size,size,0,opacity,1.12,angle)
			var offset := (view.y*cos(angle)-view.x*sin(angle))*size*0.44
			_stamp(DROP if pull else STAR,hue,at+offset,0.67,0.87,0,opacity,1.19,angle)
			fragments.put(at+offset,Basis.IDENTITY.scaled(Vector3.ONE*0.27),Color(hue,FRAGMENT[hue],t,0.39))
	elif b.spell in [B.STORM_BEAM,B.STORM_STRIKE]:
		_link(BOLT,hue,b.pos,b.target,minf(4.5,delta.length()*0.47),t,opacity)
	else:
		var width:float = b.radius*(1.0-0.72*t)
		_link(RIBBON,hue,b.target,b.pos,width,t,opacity)
		for i in 6:
			var u := (i+t)/6.0
			_stamp(MOTIF[hue],hue,b.pos+delta*u,width*0.74,width,t,opacity,1.1,u*TAU)
	_stamp(FLARE,hue,b.target,2.2,1.4,0,opacity,1.35)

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
	if B.SPELLS[b.spell].kind in ["Aura","Control"]: return 0.55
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
	if kind in ["Aura","Control"]:
		_floor(BURST,hue,b.ground,r*2.22,t,0.94,b.slope)
		_floor(WISPS,hue,b.ground,r*1.72,t,0.43*fade,b.slope,1.24,t)
		if close:
			fragments.put(p,Basis.IDENTITY.scaled(Vector3(r*0.31,0.74,r*0.31)),Color(hue,FRAGMENT[hue],t,0.87))
			for i in 8:
				var angle := i*PI/4+t*0.66
				var at:Vector3 = b.ground+Vector3.RIGHT.rotated(Vector3.UP,angle)*r*(0.6+t*0.35)
				_stamp(MOTIF[hue],hue,at+Vector3.UP*(0.26+t),0.52,0.92,t,fade,1.06,angle)
		return
	if b.kind=="shard" or r<=1.2:
		var size := minf(2.5,r*1.75)
		if close:
			fragments.put(p,Basis(Vector3.UP,b.phase).scaled(Vector3.ONE*size*0.28),Color(hue,FRAGMENT[hue],t,0.61))
			_stamp(GLOW,hue,p,size*2.2,size*2.2,0,fade*0.6,0.82)
		_stamp(FLASH,hue,p,size,size,0,flash,1.22,b.phase)
		_stamp(STAR,hue,p,size*fade,size*fade,0,fade,1.12,t*2)
		_stamp(FLARE,hue,p,size*2,size,0,flash,1.55,-0.06)
		return
	if age<0.52 and hue!=R.GREASE and (hue!=R.GAS or kind=="Explosive"):
		_floor(BURST,hue,b.ground,r*2.24,age/0.52,0.94,b.slope,0.92)
	if not close:
		_stamp(FLASH,hue,p,4.2,4.2,0,flash)
		return
	# A single quad mesh emits the 34 velocity-aligned fragments and
	# their glints. Keep the silhouette compact on rapid secondary hits.
	var size := clampf(r/float(R.RADIUS[b.type]),0.62,1.28)
	if kind=="Strike":
		# Break above a clustered target and land the outer spikes at its feet.
		var peak:Vector3 = p+Vector3.UP*2.65
		_stamp(FLASH,hue,peak,4.6*fade,4.6*fade,0,fade,1.12,b.phase+t)
		_stamp(FLARE,hue,peak,8.8,3.3,0,fade,1.45,-0.18)
		for i in 7:
			var spoke := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/7+b.phase)
			var end:Vector3 = b.ground+spoke*r*(0.55+0.37*t)
			if hue==R.SHOCK:
				_link(BOLT,hue,peak,end,2.65,t,fade)
			else:
				var height := (1.8+1.35*absf(sin(i*3.7)))*sin(PI*pow(t,0.56))
				_stamp(SHARD if hue==R.SNOW else SPARK,hue,end+Vector3.UP*height*0.43,1.0,height,0,fade,1.14,-spoke.dot(view.x)*0.54)
		if age<0.72:
			fragments.put(peak,Basis.IDENTITY.scaled(Vector3.ONE*0.81),Color(hue,FRAGMENT[hue],age/0.72,1.1))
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
		R.SNOW: _frost(b,age,size)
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

func construct(f,spell:int):
	var pos:Vector3 = f.pos+Vector3.UP*0.16
	if eye.distance_squared_to(pos)>DETAIL_SQ:
		if spell==B.TORNADO:
			_stamp(SMOKE,Kit.ASH,pos+Vector3.UP*1.8,5.4,5.2,0.36)
		return
	var hue := Kit.ramp(spell)
	var phase := fposmod(clock+f.id*0.21,1.0)
	# Fused parts are larger or smaller versions of the ordinary construct.
	var grow:float = clampf(f.radius/4.0,0.7,1.6)
	match B.SPELLS[spell].kind:
		"Bounce":
			var lift:Vector3 = pos+Vector3.UP*(f.radius*0.6+absf(sin(clock*9+f.id))*0.5)
			_floor(SPLAT,Kit.ramp(B.ACID_SPRAY),pos,f.radius*2.6,phase,0.5,FLAT,0.9)
			_stamp(MOTIF[hue],hue,lift,f.radius*1.7,f.radius*1.7,phase,1,1.2,clock*6)
			_stamp(STAR,hue,lift,f.radius*2.2,f.radius*2.2,0,0.8,1.2,-clock*4)
		"Orbit":
			_floor(SWIPE,hue,pos,1.87*grow,0,1,FLAT*Basis(Vector3.BACK,clock*6),1.21)
			_stamp(STAR,hue,pos,0.61*grow,0.61*grow,0,1,1.25,clock*3)
		"Drift":
			_floor(BURST,hue,pos,12.8*grow,1.0-phase,0.78)
			# Read as one tapering funnel even when viewed side-on.
			for i in 6:
				var height := (i*0.89+0.78)*grow
				var drift := 0.24*sin(clock*8+i)
				var band:Vector3 = pos+Vector3.UP*height+view.x*drift*2
				var width:float = (2.5+i*1.12)*grow
				_stamp(SMOKE,Kit.ASH,band,width,3.2,0.32+0.12*sin(clock*6+i),0.91,1.1,drift)
				_stamp(SWIPE,hue,band+Vector3.UP*1.34,width,4.2,0,1,1.23,PI+drift)
				_stamp(STAR,hue,band+view.x*width*0.44*cos(clock*7+i),0.86,1.3,0,0.98,1.15,clock*3)
			for i in 9:
				var u := fposmod(phase+i/9.0,1.0)
				var angle := clock*7+i*2.4
				var at:Vector3 = pos+Vector3.UP*5.84*u*grow
				var size:float = (1.4+7.9*u)*grow
				var spiral := Basis(Vector3.UP,angle)*Basis(Vector3.RIGHT,0.38)*FLAT
				_floor(SWIPE,hue,at,size,0,sin(u*PI),spiral,1.12)
				var dust := Vector3.RIGHT.rotated(Vector3.UP,angle)*size*0.33
				_stamp(SMOKE,Kit.ASH,at+dust,size*0.55,2.4,u,0.68,0.93)
				_stamp(SPARK,hue,at-dust,0.27,1.08,0,sin(u*PI),1.14,angle)
		"Trap":
			_floor(SPLAT,hue,pos,3.58,0,0.61,FLAT,0.84)
			_stamp(MOTIF[hue],hue,pos+Vector3.UP*0.56,0.83,1.07,phase,1,1.08)
		"Deployable":
			_stamp(MOTIF[hue],hue,pos+Vector3.UP*1.28,1.1,1.3,phase,1,1.12)
			_floor(BURST,hue,pos,f.radius*2.2,phase,0.63)
		"Summon":
			var tank := spell==B.GRISTLE_TANK
			var height := 2.07 if tank else 1.43
			for i in 3:
				var rise := fposmod(phase+i/3.0,1.0)
				var angle := clock*4.0+i*TAU/3.0
				var sparkle := pos+Vector3(cos(angle)*0.73,height*rise+0.52,sin(angle)*0.73)
				_stamp(STAR,hue,sparkle,0.38,0.58,0,sin(rise*PI),1.24,angle)
			# Familiars have models of their own.
			if spell in Familiars.SCENES: return
			_stamp(MOTIF[hue],hue,pos+Vector3.UP*height,0.85,1.04,phase,1,1.14)
			if tank or spell==B.NECROMANCY:
				_floor(BURST,hue,pos,6.6 if tank else 4.8,1.0-phase if tank else phase,0.74)
			else:
				for i in [-1,1]:
					var at:Vector3 = pos+Vector3.UP*(0.96+0.2*sin(clock*6))+view.x*i*0.53
					_stamp(SWIPE,hue,at,0.88,1.1,0,1,1.09,-i*1.34)
