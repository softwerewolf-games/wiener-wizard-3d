extends RefCounted

# Small fairground models, built into whatever batch the caller is filling.
# Origin at the foot, front facing local +z. art is a paint.gd builder.
const Tiles = preload("res://arena/tiles.gd")
const U := Vector3.UP
const BRICK := Color("d8432f")
const CREAM := Color("f2d79a")
const TEAL := Color("139aa6")
const MUSTARD := Color("f0a41c")
const PLUM := Color("8b43b0")
const SAGE := Color("7fae35")
const INK := Color("3a2740")
const WOOD := Color("b8743c")
const TIMBER := Color("8a5230")
const IRON := Color("6d6480")
const GOLD := Color("f4b63c")
const BUN := Color("e0a058")
const SAUSAGE := Color("c4502f")
const PINK := Color("ee7f9a")
const HUES := [BRICK,TEAL,MUSTARD,PLUM,SAGE]
# Parts of the shared picture tile.
const GAUGE := Rect2(0,0,0.25,1)
const SHELVES := Rect2(0.25,0,0.75,0.5)
const TARGET := Rect2(0.25,0.5,0.5,0.5)
const DOOR := Rect2(0.75,0.5,0.25,0.5)
const LAST_CALL := Rect2(0.06,0.81,0.88,0.135)
enum {HOT_DOGS, POPCORN, PRETZELS, SODA, DONUTS, SNO_CONES, TICKETS, PRIZES}

static func bottle(art, p:Vector3, hue:Color, size := 1.0):
	art.lathe(p,[Vector2(0.13,0)*size,Vector2(0.13,0.34)*size,Vector2(0.05,0.46)*size,Vector2(0.0,0.62)*size],hue,6)

static func hot_dog(art, p:Vector3, size:float, rot := Basis.IDENTITY):
	for side in [-1,1]: art.oval(p+rot*Vector3(0,-0.10,side*0.20)*size,Vector3(1.0,0.26,0.27)*size,BUN,10,6,rot,true)
	art.oval(p+rot*Vector3(0,0.06,0)*size,Vector3(1.22,0.23,0.23)*size,SAUSAGE,10,6,rot,true)
	var last := Vector3.INF
	for i in 11:
		var x := i/5.0-1.0
		var next:Vector3 = p+rot*Vector3(x*0.98,0.06+0.235*sqrt(1-x*x*0.66),0.09*(1 if i%2 else -1))*size
		if last!=Vector3.INF: art.pipe(last,next,0.05*size,Color("ffc72e"),4)
		last = next

static func popcorn(art, p:Vector3, size:float):
	for i in 8:
		var a := TAU*i/8
		var b := TAU*(i+1)/8
		var lo := [Vector3(sin(a),0,cos(a))*0.42*size,Vector3(sin(b),0,cos(b))*0.42*size]
		var hi := [Vector3(sin(a),0,cos(a))*0.62*size+U*1.2*size,Vector3(sin(b),0,cos(b))*0.62*size+U*1.2*size]
		art.quad(p+lo[0],p+lo[1],p+hi[1],p+hi[0],BRICK if i%2 else CREAM)
	for i in 9:
		var a := TAU*i/8
		var out := 0.0 if i==8 else 0.38
		art.oval(p+Vector3(sin(a)*out,1.24+(0.26 if i==8 else 0.06*(i%2)),cos(a)*out)*size,Vector3.ONE*0.25*size,Color("ffe9a8"),5,4)

static func pretzel(art, p:Vector3, size:float):
	var brown := Color("b5692f")
	# One arm, from the bend at the bottom, round a lobe, across and back down.
	var arm := [Vector3(0,-0.8,0),Vector3(0.55,-0.68,0),Vector3(0.92,-0.2,0),Vector3(0.95,0.3,0),Vector3(0.65,0.72,0),
		Vector3(0.3,0.66,0),Vector3(0.08,0.35,0.04),Vector3(-0.1,0.02,0.1),Vector3(-0.3,-0.35,0.12),Vector3(-0.5,-0.72,0.16)]
	for side in [1,-1]:
		for i in range(1,arm.size()):
			var a:Vector3 = arm[i-1]*Vector3(side,1,1)
			var b:Vector3 = arm[i]*Vector3(side,1,1)
			art.pipe(p+a*size,p+b*size,0.17*size,brown,6,-1.0,false,true)
			if i<6: art.box(p+(a.lerp(b,0.5)+Vector3(0,0,0.17))*size,Vector3.ONE*0.09*size,Color("fff3d6"))

static func soda(art, p:Vector3, size:float, hue:Color):
	art.lathe(p,[Vector2(0.38,0)*size,Vector2(0.52,1.2)*size],hue,10)
	art.lathe(p,[Vector2(0.455,0.45)*size,Vector2(0.50,0.8)*size],CREAM,10)
	art.lathe(p,[Vector2(0.58,1.2)*size,Vector2(0.58,1.3)*size,Vector2(0.3,1.42)*size,Vector2(0,1.42)*size],CREAM,10)
	art.pipe(p+U*1.4*size,p+Vector3(0.12,2.0,0)*size,0.06*size,BRICK,5)
	art.pipe(p+Vector3(0.12,2.0,0)*size,p+Vector3(0.5,2.15,0)*size,0.06*size,BRICK,5)

static func donut(art, p:Vector3, size:float):
	art.hoop(p,0.72*size,0.34*size,BUN,12,7)
	art.hoop(p+Vector3(0,0,0.09)*size,0.72*size,0.31*size,PINK,12,7)
	for i in 12:
		var a := TAU*(i+0.3)/12
		art.box(p+Vector3(sin(a)*(0.62+0.2*(i%2)),cos(a)*(0.62+0.2*(i%2)),0.37)*size,Vector3(0.14,0.05,0.05)*size,[CREAM,TEAL,MUSTARD][i%3],Basis(Vector3.BACK,a*2.3))

static func sno_cone(art, p:Vector3, size:float):
	art.lathe(p,[Vector2(0.0,0)*size,Vector2(0.56,1.25)*size],CREAM,10)
	art.oval(p+U*1.42*size,Vector3(0.62,0.56,0.62)*size,Color("6fd0ea"),10,6,Basis.IDENTITY,true,0.15)
	art.oval(p+Vector3(0.12,1.72,0.1)*size,Vector3(0.42,0.36,0.42)*size,PINK,8,5,Basis.IDENTITY,true,0.15)

static func topper(art, kind:int, p:Vector3):
	match kind:
		HOT_DOGS: hot_dog(art,p+U*0.75,1.55,Basis(Vector3.RIGHT,0.6)*Basis(Vector3.BACK,0.12))
		POPCORN: popcorn(art,p,1.45)
		PRETZELS: pretzel(art,p+U*1.0,1.3)
		SODA: soda(art,p,1.2,BRICK)
		DONUTS: donut(art,p+U*1.25,1.2)
		SNO_CONES: sno_cone(art,p,1.3)

static func barrel(art, p:Vector3, hue := WOOD, size := 1.0):
	art.use(Tiles.GRAIN)
	art.lathe(p,[Vector2(0.38,0)*size,Vector2(0.50,0.55)*size,Vector2(0.38,1.1)*size,Vector2(0.33,1.1)*size,Vector2(0.33,1.02)*size,Vector2(0,1.02)*size],hue,9)
	art.use(Tiles.METAL)
	for y in [0.22,0.80]: art.lathe(p,[Vector2(0.45,y)*size,Vector2(0.49,y+0.05)*size,Vector2(0.45,y+0.12)*size],IRON,9)
	art.use(Tiles.PAINTED)

static func crate(art, p:Vector3, size:float, hue := WOOD, yaw := 0.0):
	art.cube(p+U*size/2,Vector3.ONE*size,hue,Tiles.CRATE,yaw)

static func bale(art, p:Vector3, yaw := 0.0):
	var rot := Basis(U,yaw)
	art.use(Tiles.STRAW)
	art.box(p+U*0.45,Vector3(1.7,0.9,0.95),Color("e8b850"),rot)
	art.use(Tiles.PAINTED)
	for x in [-0.45,0.45]: art.box(p+rot*Vector3(x,0.45,0),Vector3(0.07,0.93,0.98),BRICK,rot)

static func pumpkin(art, p:Vector3, size:float):
	for i in 6:
		var d := Vector3(sin(TAU*i/6),0,cos(TAU*i/6))
		art.oval(p+(d*0.22+U*0.36)*size,Vector3(0.34,0.36,0.34)*size,Color("e8802a"),6,5,Basis.IDENTITY,true)
	art.pipe(p+U*0.66*size,p+Vector3(0.08,0.92,0)*size,0.07*size,SAGE,4)

static func lantern(art, p:Vector3, tall:float, hue := INK):
	art.use(Tiles.METAL)
	art.pipe(p-U*0.3,p+U*0.45,0.26,hue,6,0.18)
	art.pipe(p+U*0.4,p+U*tall,0.10,hue,5,0.08,false)
	art.pipe(p+U*(tall*0.5),p+U*(tall*0.5+0.14),0.17,GOLD,6)
	art.pipe(p+U*tall,p+U*(tall+0.12),0.34,hue,6)
	art.pipe(p+U*(tall+0.78),p+U*(tall+1.12),0.46,hue,6,0.05)
	for i in 3: art.pipe(p+U*tall+Vector3(sin(TAU*i/3),0,cos(TAU*i/3))*0.30,p+U*(tall+0.8)+Vector3(sin(TAU*i/3),0,cos(TAU*i/3))*0.34,0.035,hue,3,-1.0,false)
	art.use(Tiles.GLOW)
	art.oval(p+U*(tall+0.44),Vector3(0.26,0.34,0.26),Color("ffe08a"),6,4)
	art.use(Tiles.PAINTED)

# A sagging rope of pennants, with a lamp between every other pair.
static func bunting(art, a:Vector3, b:Vector3, start := 0):
	var hues := [BRICK,CREAM,TEAL,MUSTARD,PLUM]
	var count := maxi(1,int(a.distance_to(b)/1.5))
	var points := []
	for i in count+1: points.append(a.lerp(b,float(i)/count)-U*1.7*sin(PI*i/count))
	art.wire(points,0.035,INK)
	for i in count:
		var p:Vector3 = points[i]
		var q:Vector3 = points[i+1]
		if i%2==0 and i: art.bulb(p-U*0.12,0.13)
		art.use(Tiles.CANVAS)
		art.tri(p.lerp(q,0.12),p.lerp(q,0.5)-U*0.95,p.lerp(q,0.88),hues[(i+start)%5])
		art.use(Tiles.PAINTED)

static func flag(art, p:Vector3, tall:float, hue:Color, wide := 1.8):
	art.pipe(p,p+U*tall,0.07,INK,4)
	art.oval(p+U*tall,Vector3.ONE*0.16,GOLD,5,3)
	art.use(Tiles.CANVAS)
	var top := p+U*(tall-0.1)
	art.quad(top-U*0.9,top+Vector3(wide*0.5,-0.72,0.18),top+Vector3(wide*0.5,0.02,0.18),top,hue)
	art.tri(top+Vector3(wide*0.5,-0.72,0.18),top+Vector3(wide,-0.42,-0.05),top+Vector3(wide*0.5,0.02,0.18),hue)
	art.use(Tiles.PAINTED)

# Tongues of cloth along an edge. down is how far they hang.
static func scallops(art, a:Vector3, b:Vector3, down:float, count:int, first:Color, second:Color):
	art.use(Tiles.CANVAS)
	for i in count:
		var p := a.lerp(b,float(i)/count)
		var q := a.lerp(b,float(i+1)/count)
		var hue := second if i%2 else first
		art.quad(p-U*down*0.6,q-U*down*0.6,q,p,hue)
		art.quad(p.lerp(q,0.28)-U*down,p.lerp(q,0.72)-U*down,q-U*down*0.6,p-U*down*0.6,hue)
	art.use(Tiles.PAINTED)

# A food stand 5.6 metres wide. kind is also its row in the SIGNS tile.
static func stall(art, kind:int, hue:Color):
	art.use(Tiles.STONE)
	art.box(U*0.08,Vector3(5.9,0.24,3.7),Color("a98a86"))
	art.use(Tiles.GRAIN)
	# Counter: planked front with painted panels, and a thick worktop.
	art.box(Vector3(0,0.68,1.5),Vector3(5.4,1.2,0.5),hue)
	art.box(Vector3(0,1.42,1.55),Vector3(5.8,0.16,1.05),WOOD)
	art.box(Vector3(0,0.25,1.76),Vector3(5.5,0.16,0.08),CREAM)
	for i in 4: art.box(Vector3(-2.7+i*1.8,0.72,1.78),Vector3(0.16,1.1,0.1),CREAM)
	art.box(Vector3(0,1.8,-1.55),Vector3(5.4,3.6,0.18),hue)
	for x in [-1,1]:
		art.box(Vector3(x*2.62,1.8,-0.1),Vector3(0.16,3.6,2.9),hue)
		art.box(Vector3(x*2.66,1.9,1.72),Vector3(0.22,3.8,0.22),CREAM)
	art.picture(Vector3(-2.5,1.3,-1.44),Vector3(2.5,1.3,-1.44),Vector3(2.5,3.5,-1.44),Vector3(-2.5,3.5,-1.44),Tiles.GAUGE,SHELVES)
	art.use(Tiles.PAINTED)
	for i in 3: art.picture(Vector3(-2.6+i*1.8+0.35,0.4,1.80),Vector3(-2.6+i*1.8+1.35,0.4,1.80),Vector3(-2.6+i*1.8+1.35,1.15,1.80),Vector3(-2.6+i*1.8+0.35,1.15,1.80),Tiles.BUNTING,Rect2(0,0,0.25,0.25),hue)
	# On the counter.
	bottle(art,Vector3(-2.2,1.5,1.75),Color("ffc72e"))
	bottle(art,Vector3(-1.85,1.5,1.62),BRICK)
	art.use(Tiles.METAL)
	art.box(Vector3(1.75,1.78,1.45),Vector3(1.1,0.55,0.6),Color("b9b4c4"))
	art.use(Tiles.PAINTED)
	hot_dog(art,Vector3(1.75,2.16,1.5),0.34)
	soda(art,Vector3(0.75,1.5,1.7),0.32,TEAL)
	popcorn(art,Vector3(0.15,1.5,1.7),0.36)
	# Curved awning in stripes, with a scalloped edge and a row of lamps.
	art.use(Tiles.CANVAS)
	var fall := [Vector3(0,3.15,2.85),Vector3(0,3.75,1.9),Vector3(0,4.25,0.4),Vector3(0,4.45,-1.75)]
	for j in 8:
		var stripe := CREAM if j%2 else hue
		var x0 := -3.2+j*0.8
		for k in 3:
			var lo:Vector3 = fall[k]
			var hi:Vector3 = fall[k+1]
			art.quad(lo+Vector3(x0,0,0),lo+Vector3(x0+0.8,0,0),hi+Vector3(x0+0.8,0,0),hi+Vector3(x0,0,0),stripe)
	scallops(art,Vector3(-3.2,3.15,2.85),Vector3(3.2,3.15,2.85),0.5,8,hue,CREAM)
	for side in [-1,1]: art.tri(Vector3(side*3.2,3.15,2.85),Vector3(side*3.2,3.15,-1.75),Vector3(side*3.2,4.45,-1.75),hue)
	for i in 7: art.bulb(Vector3(-2.7+i*0.9,2.98,2.92),0.10)
	# Lettered board and a giant snack.
	art.use(Tiles.GRAIN)
	art.box(Vector3(0,4.75,1.0),Vector3(5.3,0.98,0.22),INK)
	for x in [-1,1]: art.pipe(Vector3(x*2.2,4.0,0.9),Vector3(x*2.2,4.6,0.9),0.08,INK,4)
	art.use(Tiles.PAINTED)
	art.sign(Vector3(0,4.75,1.13),5.0,kind)
	for i in 8: art.bulb(Vector3(-2.45+i*0.7,5.28,1.05),0.10)
	art.pipe(Vector3(0,4.3,-0.5),Vector3(0,5.3,-0.5),0.12,INK,5)
	topper(art,kind,Vector3(0,5.3,-0.5))
	# Stock beside the stand.
	barrel(art,Vector3(3.35,0,0.7))
	crate(art,Vector3(-3.4,0,-0.6),1.0,WOOD,0.2)
	crate(art,Vector3(-3.35,1.0,-0.65),0.7,CREAM,-0.3)

# Loose piles for the meadows, no bigger than their collider.
static func pile(art, kind:int):
	match kind:
		0:
			bale(art,Vector3(-0.9,0,0),0.05)
			bale(art,Vector3(0.9,0,0.05),-0.06)
			bale(art,Vector3(0,0.9,0),0.12)
			pumpkin(art,Vector3(1.4,0.0,0.85),0.9)
			pumpkin(art,Vector3(0.5,1.8,0),0.7)
		1:
			crate(art,Vector3(-0.8,0,0),1.3,WOOD,0.1)
			crate(art,Vector3(0.65,0,0.1),1.1,TEAL,-0.2)
			crate(art,Vector3(-0.55,1.3,0),0.9,MUSTARD,0.5)
			barrel(art,Vector3(1.6,0,-0.4))
			bottle(art,Vector3(0.6,1.1,0.1),Color("ffc72e"),1.4)
		2: # Snack cart.
			art.use(Tiles.GRAIN)
			art.box(U*1.05,Vector3(2.6,0.95,1.3),BRICK)
			art.box(U*1.56,Vector3(2.9,0.12,1.5),WOOD)
			art.use(Tiles.PAINTED)
			art.sign(Vector3(0,1.05,0.67),2.3,HOT_DOGS)
			for side in [-1,1]:
				var hub := Vector3(-0.55,0.62,side*0.78)
				art.hoop(hub,0.55,0.06,INK,10,4)
				art.oval(hub,Vector3.ONE*0.14,GOLD,6,4)
				for i in 5: art.pipe(hub,hub+Vector3(sin(TAU*i/5),cos(TAU*i/5),0)*0.55,0.035,CREAM,3,-1.0,false)
				art.pipe(Vector3(1.2,0,side*0.5),Vector3(1.2,0.7,side*0.5),0.07,INK,4)
				art.pipe(Vector3(1.3,1.35,side*0.45),Vector3(2.0,1.5,side*0.45),0.05,INK,4)
			art.pipe(U*1.6,U*3.4,0.06,INK,4)
			art.use(Tiles.CANVAS)
			for i in 8:
				var a := Vector3(sin(TAU*i/8),0,cos(TAU*i/8))*1.75
				var b := Vector3(sin(TAU*(i+1)/8),0,cos(TAU*(i+1)/8))*1.75
				art.tri(a+U*2.9,b+U*2.9,U*3.75,CREAM if i%2 else BRICK)
				art.quad(a+U*2.65,b+U*2.65,b+U*2.9,a+U*2.9,BRICK if i%2 else CREAM)
			art.use(Tiles.PAINTED)
			hot_dog(art,Vector3(0.6,1.85,0.1),0.42)
			bottle(art,Vector3(-0.7,1.62,0.35),Color("ffc72e"))
			bottle(art,Vector3(-0.4,1.62,0.4),BRICK)
		3: # Signpost among pumpkins.
			art.use(Tiles.GRAIN)
			art.pipe(-U*0.3,U*3.6,0.14,TIMBER,5)
			art.use(Tiles.PAINTED)
			for i in 3:
				var turn := Basis(U,[0.35,-0.5,0.1][i])
				art.box(turn*Vector3([0.35,-0.3,0.2][i],3.2-i*0.62,0.16),Vector3(2.35,0.42,0.1),TIMBER,turn)
				art.sign(turn*Vector3([0.35,-0.3,0.2][i],3.2-i*0.62,0.22),2.2,[TICKETS,PRIZES,DONUTS][i],turn)
			pumpkin(art,Vector3(0.75,0,0.4),1.1)
			pumpkin(art,Vector3(-0.7,0,0.5),0.8)
			barrel(art,Vector3(-0.8,0,-0.5),TEAL,0.95)

# Leaves take the batch's own color. Bark does not.
static func tree(art, kind:int):
	var bark := Color("7d4c34")
	art.use(Tiles.BARK)
	if kind==0: # Pine: ragged skirts that droop at the points.
		art.pipe(-U*0.3,U*0.5,0.62,bark,7,0.34,false,true)
		art.pipe(U*0.5,U*2.6,0.34,bark,7,0.24,false,true)
		art.use(Tiles.LEAF,true)
		for i in 5:
			var y := 1.7+i*1.18
			var wide := 2.5-i*0.45
			var points := 9
			var peak := U*(y+2.1-i*0.1)
			var tone := Color.WHITE.darkened(0.16-0.04*i)
			for j in points:
				var a := TAU*(j+0.3*i)/points
				var b := TAU*(j+1+0.3*i)/points
				var mid := (a+b)/2
				var pa := Vector3(sin(a),0,cos(a))*wide*0.80+U*(y+0.22)
				var pb := Vector3(sin(b),0,cos(b))*wide*0.80+U*(y+0.22)
				var tip := Vector3(sin(mid),0,cos(mid))*wide*(1.05+0.08*(j%2))+U*(y-0.22)
				art.tri(pa,tip,peak,tone)
				art.tri(tip,pb,peak,tone)
				art.tri(pb,tip,U*(y+0.5),tone.darkened(0.30))
				art.tri(tip,pa,U*(y+0.5),tone.darkened(0.30))
	elif kind==1: # Broad tree with forked limbs.
		art.pipe(-U*0.3,U*0.5,0.66,bark,7,0.38,false,true)
		art.pipe(U*0.5,U*2.4,0.38,bark,7,0.30,false,true)
		var crown := [Vector3(0,5.1,0),Vector3(1.5,4.2,0.5),Vector3(-1.3,4.0,0.8),Vector3(-0.2,4.1,-1.5),Vector3(0.4,6.2,0.2)]
		for i in range(1,4): art.pipe(U*2.2,crown[i]-U*0.4,0.22,bark,5,0.10,false,true)
		art.use(Tiles.LEAF,true)
		var sizes := [Vector3(1.9,1.6,1.9),Vector3(1.35,1.15,1.3),Vector3(1.4,1.1,1.35),Vector3(1.4,1.15,1.3),Vector3(1.2,0.95,1.2)]
		for i in 5: art.oval(crown[i],sizes[i],Color.WHITE.darkened([0.04,0.12,0.10,0.14,0.0][i]),9,6,Basis.IDENTITY,true,0.16)
	else: # Slim birch.
		art.pipe(-U*0.3,U*4.8,0.24,Color("d9cdbd"),6,0.13,false,true)
		art.pipe(U*2.8,Vector3(0.8,4.0,0.2),0.10,Color("d9cdbd"),4,0.05,false)
		art.use(Tiles.LEAF,true)
		for i in 4: art.oval(Vector3([0.1,0.7,-0.5,0.1][i],[5.9,4.6,4.4,7.0][i],[0,0.2,-0.3,0.1][i]),[Vector3(1.15,1.3,1.1),Vector3(0.95,0.8,0.9),Vector3(1.0,0.8,1.0),Vector3(0.75,0.9,0.75)][i],Color.WHITE.darkened([0.0,0.1,0.12,0.0][i]),8,6,Basis.IDENTITY,true,0.16)
	art.use(Tiles.PAINTED)

static func bush(art, kind:int):
	if kind==2:
		art.use(Tiles.ROCK)
		art.oval(U*0.25,Vector3(0.95,0.65,0.75),Color("a89a9c"),7,5,Basis(U,0.4),false,0.25)
		art.oval(Vector3(0.9,0.1,0.35),Vector3(0.5,0.38,0.45),Color("948894"),6,4,Basis.IDENTITY,false,0.25)
	else:
		art.use(Tiles.LEAF,true)
		art.oval(U*0.55,Vector3(1.1,0.85,1.0),Color.WHITE.darkened(0.06),8,5,Basis.IDENTITY,true,0.16)
		art.oval(Vector3(0.95,0.35,0.3),Vector3(0.75,0.6,0.7),Color.WHITE.darkened(0.14),7,5,Basis.IDENTITY,true,0.16)
		if kind==1:
			art.use(Tiles.PAINTED)
			for i in 9:
				var a := TAU*i/9
				art.oval(U*0.55+Vector3(sin(a)*0.95,0.35+0.3*sin(i*2.4),cos(a)*0.88),Vector3.ONE*0.14,[PINK,CREAM,MUSTARD][i%3],4,2)
	art.use(Tiles.PAINTED)

# A strength tester with its plate at the origin and its tower at post, a slab
# 1.8 metres wide and 14 tall. The scale faces the plate, at local -z.
static func striker(art, post:Vector3, hue:Color, reach:float):
	art.use(Tiles.GRAIN)
	art.lathe(Vector3.ZERO,[Vector2(reach+0.5,-0.4),Vector2(reach+0.5,0.08),Vector2(reach+0.3,0.18),Vector2(reach,0.18)],INK,16)
	art.use(Tiles.PAINTED)
	art.lathe(Vector3.ZERO,[Vector2(reach,0.1),Vector2(reach,0.3),Vector2(reach-0.35,0.34)],hue,16)
	art.disc(U*0.34,reach-0.3,Tiles.GAUGE,TARGET,16)
	for i in 10: art.bulb(Vector3(sin(TAU*i/10),0,cos(TAU*i/10))*(reach+0.24)+U*0.24,0.13)
	art.use(Tiles.STONE)
	art.box(post+U*0.35,Vector3(3.0,1.0,1.7),Color("a98a96"))
	art.use(Tiles.GRAIN)
	art.box(post+U*6.7,Vector3(1.6,13.0,0.5),hue)
	for x in [-1,1]:
		art.box(post+Vector3(x*0.88,6.9,-0.1),Vector3(0.22,13.4,0.75),CREAM)
		art.pipe(post+Vector3(x*0.9,0.8,0),post+Vector3(x*1.5,0.6,1.0),0.14,TIMBER,5)
		for k in 9: art.bulb(post+Vector3(x*0.88,1.6+k*1.35,-0.52),0.14)
	var face := post+Vector3(0,0,-0.27)
	art.picture(face+Vector3(0.72,1.0,0),face+Vector3(-0.72,1.0,0),face+Vector3(-0.72,12.6,0),face+Vector3(0.72,12.6,0),Tiles.GAUGE,GAUGE)
	art.use(Tiles.METAL)
	art.pipe(face+Vector3(0,1.0,-0.1),face+Vector3(0,12.7,-0.1),0.05,INK,4)
	art.pipe(face+Vector3(0,4.4,-0.16),face+Vector3(0,4.75,-0.16),0.2,BRICK,6)
	# Marquee and gong.
	art.use(Tiles.GRAIN)
	art.box(post+U*13.6,Vector3(4.6,1.05,0.9),INK)
	art.use(Tiles.PAINTED)
	for side in [-1,1]: art.sign(post+Vector3(0,13.6,side*0.47),4.4,PRIZES,Basis(U,PI if side<0 else 0.0))
	for k in 7:
		for side in [-1,1]: art.bulb(post+Vector3(-2.1+k*0.7,14.2,side*0.35),0.13)
	art.lathe(post+U*14.2,[Vector2(1.25,0),Vector2(1.2,0.35),Vector2(0.95,0.95),Vector2(0.45,1.4),Vector2(0,1.5)],GOLD,12)
	art.oval(post+U*15.8,Vector3.ONE*0.24,BRICK,6,4)
	# The mallet, left leaning on the tower.
	art.use(Tiles.GRAIN)
	art.pipe(post+Vector3(1.9,0,-0.9),post+Vector3(1.05,2.6,-0.35),0.08,WOOD,5)
	art.pipe(post+Vector3(1.45,0.25,-1.15),post+Vector3(2.25,0.35,-0.75),0.36,BRICK,8)
	art.use(Tiles.PAINTED)

# Stations. Footprints match what the player learned from the plain versions.
const PRIZE_CHEST := Color("167a8a")
const GOLD_CHEST := Color("b64819")
const CHEST_TRIM := Color("ffc243")

static func chest(art, body:Color, trim:Color):
	chest_base(art,body,trim)
	chest_lid(art,body,trim)

# The lid stays where it sits when closed. ui/chest_show.gd swings it open.
static func chest_lid(art, body:Color, trim:Color):
	# Rounded, in staves.
	art.use(Tiles.GRAIN)
	for i in 6:
		var a := PI*i/6
		var b := PI*(i+1)/6
		var p := Vector3(0,1.04+sin(a)*0.5,cos(a)*0.67)
		var q := Vector3(0,1.04+sin(b)*0.5,cos(b)*0.67)
		art.quad(p-Vector3(0.95,0,0),p+Vector3(0.95,0,0),q+Vector3(0.95,0,0),q-Vector3(0.95,0,0),body.lightened(0.06*(i%2)))
		for x in [-0.95,0.95]: art.tri(Vector3(x,1.04,0),Vector3(x,p.y,p.z),Vector3(x,q.y,q.z),body.darkened(0.1))
		art.use(Tiles.METAL)
		for x in [-0.72,0.0,0.72]:
			var out := Vector3(0,0.035,0)
			art.quad(p*1.045-Vector3(0.11-x,0,0)-out,p*1.045+Vector3(0.11+x,0,0)-out,q*1.045+Vector3(0.11+x,0,0)-out,q*1.045-Vector3(0.11-x,0,0)-out,trim)
		art.use(Tiles.GRAIN)
	art.use(Tiles.METAL)
	art.box(Vector3(0,1.08,0),Vector3(1.96,0.08,1.42),INK)
	_chest_clasp(art,trim,1)
	art.use(Tiles.PAINTED)

static func _chest_clasp(art, trim:Color, z:int):
	art.box(Vector3(0,0.92,z*0.70),Vector3(0.44,0.50,0.12),trim)
	art.oval(Vector3(0,0.98,z*0.77),Vector3(0.08,0.08,0.04),INK,6,3)
	art.box(Vector3(0,0.86,z*0.775),Vector3(0.06,0.18,0.03),INK)

static func chest_base(art, body:Color, trim:Color):
	art.use(Tiles.GRAIN)
	art.box(U*0.55,Vector3(1.86,0.9,1.3),body)
	art.use(Tiles.GLOW) # Light leaks from under the lid.
	art.box(U*1.02,Vector3(1.8,0.07,1.32),Color("ffe48a"))
	art.use(Tiles.METAL)
	for x in [-1,1]:
		art.box(Vector3(x*0.72,0.52,0),Vector3(0.22,0.98,1.40),trim)
		for z in [-1,1]:
			art.box(Vector3(x*0.88,0.12,z*0.6),Vector3(0.28,0.28,0.28),trim.darkened(0.2))
			art.oval(Vector3(x*0.72,0.75,z*0.71),Vector3.ONE*0.06,CREAM,5,3)
		art.hoop(Vector3(x*0.99,0.62,0),0.17,0.045,INK,8,4,Basis(U,PI/2))
	_chest_clasp(art,trim,-1)
	art.use(Tiles.PAINTED)

static func shrine(art, hue := TEAL):
	art.use(Tiles.STONE)
	art.lathe(Vector3.ZERO,[Vector2(2.35,-0.2),Vector2(2.35,0.22),Vector2(2.2,0.34),Vector2(1.95,0.34)],Color("a98a96"),16)
	art.disc(U*0.36,2.0,Tiles.GAUGE,TARGET,16)
	art.use(Tiles.PAINTED)
	for i in 8: art.bulb(Vector3(sin(TAU*i/8),0,cos(TAU*i/8))*2.14+U*0.42,0.13,Color("7ff0e6"))
	art.use(Tiles.GRAIN)
	art.box(U*0.75,Vector3(1.35,0.8,1.35),hue)
	art.box(U*3.1,Vector3(0.86,4.4,0.86),CREAM)
	for x in [-1,1]:
		for z in [-1,1]: art.box(Vector3(x*0.44,3.1,z*0.44),Vector3(0.16,4.5,0.16),hue)
	for i in 4:
		var rot := Basis(U,PI/2*i)
		var o := rot.z*0.45
		art.picture(o-rot.x*0.34+U*1.2,o+rot.x*0.34+U*1.2,o+rot.x*0.34+U*5.1,o-rot.x*0.34+U*5.1,Tiles.GAUGE,GAUGE)
	art.box(U*5.35,Vector3(1.35,0.3,1.35),INK)
	art.use(Tiles.METAL)
	art.lathe(U*5.5,[Vector2(0.8,0),Vector2(0.74,0.32),Vector2(0.45,0.72),Vector2(0,0.86)],GOLD,10)
	art.use(Tiles.PAINTED)
	art.oval(U*6.5,Vector3.ONE*0.20,BRICK,6,4)

static func bell(art, timber:Color, brass:Color, size := 1.0, last_call := false):
	art.use(Tiles.STONE)
	art.lathe(Vector3.ZERO,[Vector2(2.5,-0.2)*size,Vector2(2.5,0.2)*size,Vector2(2.35,0.35)*size,Vector2(0,0.35)*size],Color("a98a96"),14)
	art.use(Tiles.GRAIN)
	for x in [-1,1]:
		art.box(Vector3(x*1.45,2.5,0)*size,Vector3(0.42,4.6,0.42)*size,timber)
		art.box(Vector3(x*1.45,0.55,0)*size,Vector3(0.75,0.45,1.3)*size,INK)
		for z in [-1,1]: art.pipe(Vector3(x*1.45,0.6,z*1.05)*size,Vector3(x*1.45,2.2,z*0.1)*size,0.13*size,timber,4)
		art.pipe(Vector3(x*1.45,3.6,0)*size,Vector3(x*0.75,4.6,0)*size,0.13*size,timber,4)
	art.box(Vector3(0,4.75,0)*size,Vector3(3.7,0.45,0.6)*size,timber)
	art.use(Tiles.SHINGLE)
	for z in [-1,1]:
		var a := Vector3(-2.3*z,4.85,z*1.15)*size
		var b := Vector3(2.3*z,4.85,z*1.15)*size
		art.quad(a,b,Vector3(2.1*z,5.85,0)*size,Vector3(-2.1*z,5.85,0)*size,Color("6d4a8e") if not last_call else BRICK)
	art.use(Tiles.GRAIN)
	for x in [-1,1]: art.tri(Vector3(x*2.0,4.9,1.05)*size,Vector3(x*2.0,4.9,-1.05)*size,Vector3(x*2.0,5.75,0)*size,timber)
	art.use(Tiles.METAL)
	art.pipe(Vector3(0,4.2,0)*size,Vector3(0,4.6,0)*size,0.14*size,INK,6)
	art.lathe(U*2.7*size,[Vector2(1.12,0)*size,Vector2(1.16,0.14)*size,Vector2(0.98,0.32)*size,Vector2(0.78,0.8)*size,Vector2(0.62,1.25)*size,Vector2(0.32,1.52)*size,Vector2(0,1.58)*size],brass,14)
	art.lathe(U*2.7*size,[Vector2(0.86,0.66)*size,Vector2(0.88,0.74)*size,Vector2(0.80,0.82)*size],INK,14)
	art.use(Tiles.PAINTED)
	art.pipe(Vector3(0,2.5,0)*size,Vector3(0,3.6,0)*size,0.06*size,INK,4)
	art.oval(Vector3(0,2.52,0)*size,Vector3.ONE*0.27*size,INK,8,5)
	art.pipe(Vector3(0,2.3,0)*size,Vector3(0,1.3,0)*size,0.05*size,CREAM,4)
	art.oval(Vector3(0,1.25,0)*size,Vector3(0.1,0.18,0.1)*size,BRICK,5,4)
	for z in [-1,1]:
		for i in 6: art.bulb(Vector3(-1.75+i*0.7,4.72,z*1.2)*size,0.11*size,Color("ff9a6a") if not last_call else Color("ffd76a"))
	if last_call:
		for z in [-1,1]:
			var rot := Basis(U,0.0 if z>0 else PI)
			var o := Vector3(0,6.35,z*0.12)*size
			art.box(Vector3(0,6.35,z*0.03)*size,Vector3(3.5,0.75,0.16)*size,INK)
			art.picture(o+rot*Vector3(-1.65,-0.3,0)*size,o+rot*Vector3(1.65,-0.3,0)*size,o+rot*Vector3(1.65,0.3,0)*size,o+rot*Vector3(-1.65,0.3,0)*size,Tiles.POSTER_COOK,LAST_CALL)

# A ghost pepper as tall as a wizard, on a hot plate.
static func pepper(art):
	art.use(Tiles.STONE)
	art.lathe(Vector3.ZERO,[Vector2(1.7,-0.2),Vector2(1.7,0.25),Vector2(1.45,0.45),Vector2(0,0.45)],Color("5d3550"),12)
	art.use(Tiles.GLOW)
	art.lathe(U*0.45,[Vector2(1.2,0),Vector2(1.1,0.08),Vector2(0,0.08)],Color("ff8a3a"),12)
	art.use(Tiles.PAINTED)
	art.lathe(U*0.6,[Vector2(0.05,0),Vector2(0.38,0.5),Vector2(0.72,1.2),Vector2(0.95,1.9),Vector2(0.84,2.4),Vector2(0.4,2.65),Vector2(0,2.6)],BRICK,10)
	for i in 5:
		var out := Vector3(sin(TAU*i/5),0,cos(TAU*i/5))
		art.pipe(U*3.2+out*0.15,U*3.05+out*0.8,0.13,SAGE,5,0.03)
	art.pipe(U*3.1,U*3.8+Vector3(0.35,0,0),0.13,SAGE,6)
	for x in [-1,1]:
		art.oval(Vector3(x*0.32,2.35,0.82),Vector3(0.17,0.24,0.08),CREAM,7,4)
		art.oval(Vector3(x*0.30,2.31,0.90),Vector3(0.08,0.12,0.05),INK,6,3)

# The kitchen's order rail, with one ticket too many.
static func order(art):
	art.use(Tiles.GRAIN)
	art.box(U*0.15,Vector3(3.0,0.3,1.5),INK)
	for x in [-1,1]: art.box(Vector3(x*1.25,1.7,0),Vector3(0.28,3.1,0.28),PLUM)
	art.use(Tiles.METAL)
	art.box(U*3.2,Vector3(3.1,0.28,0.42),IRON)
	art.use(Tiles.PAINTED)
	for i in 3:
		var at := Vector3(-0.8+i*0.8,2.35-0.12*(i%2),0.02*i)
		art.box(at,Vector3(0.62,1.45,0.05),CREAM,Basis(Vector3.BACK,0.07*(i-1)))
		for k in 3: art.box(at+Vector3(0,0.35-k*0.3,0),Vector3(0.4,0.07,0.07),BRICK if k==0 else INK)
	art.oval(Vector3(0,3.75,0),Vector3(0.42,0.3,0.42),GOLD,10,5)
	art.oval(Vector3(0,4.08,0),Vector3.ONE*0.09,INK,5,3)

# The way to the next stage, a lit tunnel of love.
static func gate(art):
	art.use(Tiles.STONE)
	art.lathe(Vector3.ZERO,[Vector2(4.2,-0.2),Vector2(4.2,0.2),Vector2(3.9,0.32),Vector2(0,0.32)],Color("a98a96"),16)
	art.use(Tiles.GLOW)
	var rings := [Color("4a2a6b"),Color("8a2f6e"),Color("d9483f"),Color("ff9a3a"),Color("ffe08a")]
	for i in rings.size():
		var deep := Vector3.BACK*(0.05+i*0.03)
		art.pipe(U*3.9-deep,U*3.9+deep,3.05-i*0.62,rings[i],20)
	art.use(Tiles.PAINTED)
	art.hoop(U*3.9,3.4,0.42,BRICK,20,6)
	for i in 16:
		var a := TAU*i/16
		for z in [-1,1]: art.bulb(Vector3(sin(a)*3.4,3.9+cos(a)*3.4,z*0.46),0.2)

static func press(art, copper:Color):
	art.use(Tiles.METAL)
	art.box(U*0.98,Vector3(2.2,1.55,1.5),Color("7d3f3a"))
	for x in [-1,1]:
		for z in [-1,1]: art.pipe(Vector3(x*0.95,-0.1,z*0.6),Vector3(x*0.95,0.3,z*0.6),0.13,INK,6)
	art.box(Vector3(0,0.95,0.77),Vector3(1.3,0.95,0.08),INK)
	art.box(Vector3(0,0.95,0.82),Vector3(1.1,0.75,0.06),copper)
	art.use(Tiles.GLOW)
	for i in 3: art.box(Vector3(-0.3+i*0.3,0.9,0.86),Vector3(0.12,0.42,0.03),Color("ff8a3a"))
	art.use(Tiles.METAL)
	art.pipe(Vector3(-0.4,1.38,0.9),Vector3(0.4,1.38,0.9),0.05,CREAM,5)
	for x in [-0.9,-0.72,0.72,0.9]: art.pipe(Vector3(x,1.45,0.74),Vector3(x,1.45,0.86),0.08,GOLD,7)
	art.box(U*1.86,Vector3(2.5,0.2,1.8),copper)
	art.box(U*2.0,Vector3(2.0,0.12,1.35),INK)
	for i in 9: art.box(Vector3(-0.88+i*0.22,2.08,0),Vector3(0.07,0.07,1.3),IRON)
	art.use(Tiles.PAINTED)
	for i in 3: hot_dog(art,Vector3(-0.62+i*0.62,2.22,0.12),0.42,Basis(U,PI/2+0.1*(i-1)))
	# The lid stands open on its hinge.
	var tip := Basis(Vector3.RIGHT,-1.05)
	var hinge := Vector3(0,2.05,-0.7)
	art.use(Tiles.METAL)
	art.box(hinge+tip*Vector3(0,0.12,0.72),Vector3(2.1,0.24,1.4),copper,tip)
	for i in 8: art.box(hinge+tip*Vector3(-0.8+i*0.23,-0.03,0.72),Vector3(0.07,0.07,1.25),INK,tip)
	for x in [-1,1]:
		art.box(hinge+Vector3(x*1.12,0.1,0),Vector3(0.16,0.75,0.3),INK)
		art.pipe(hinge+tip*Vector3(x*0.6,0.1,1.4),hinge+tip*Vector3(x*0.6,0.1,1.75),0.06,INK,5)
	art.pipe(hinge+tip*Vector3(-0.75,0.1,1.75),hinge+tip*Vector3(0.75,0.1,1.75),0.10,BRICK,7)
	art.pipe(Vector3(0.9,1.9,-0.75),Vector3(0.9,3.3,-0.75),0.13,INK,7)
	art.pipe(Vector3(0.9,3.3,-0.75),Vector3(0.9,3.5,-0.75),0.24,copper,7,0.05)
	art.use(Tiles.PAINTED)
