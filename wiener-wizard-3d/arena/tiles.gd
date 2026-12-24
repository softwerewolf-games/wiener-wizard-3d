extends RefCounted

# Hand-rolled 64 px tiles, eight pixels to the metre, a few shades each.
const SIZE := 64
# STRIPE is painted by the shader over GRIME.
enum {GRASS, DIRT, PLANK, PAVE, GRIME, STRIPE, BOARD}

static func build() -> Texture2DArray:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1893
	var images:Array[Image] = []
	for layer in BOARD+1:
		var image := Image.create_empty(SIZE,SIZE,false,Image.FORMAT_RGBA8)
		for y in SIZE:
			for x in SIZE:
				image.set_pixel(x,y,_texel(layer,x,y,rng))
		_scatter(image,layer,rng)
		image.generate_mipmaps()
		images.append(image)
	var array := Texture2DArray.new()
	array.create_from_images(images)
	return array

# Grass and grime are neutral. The mesh supplies their hue.
static func _texel(layer:int, x:int, y:int, rng:RandomNumberGenerator) -> Color:
	var roll := rng.randf()
	var checker := (x+y)%2
	match layer:
		GRASS:
			# Broad soft patches, dithered where two shades meet.
			var patch := sin(TAU*(x+y)/SIZE)+sin(TAU*(x-2*y)/SIZE)+(checker-0.5)*0.7
			return _gray(0.87 if patch>0.55 else (0.82 if patch<-0.75 else 0.84))
		DIRT:
			return Color("7a6554") if roll<0.16 else (Color("9a836b") if roll>0.88 else Color("8b7560"))
		PLANK:
			# Boards lie across the route, four to every two metres.
			var board := y/4
			if y%4==3: return Color("4b3d39")
			if (x+board*23)%32==0: return Color("594841")
			var wood:Color = [Color("8c715a"),Color("7e6654"),Color("977b60"),Color("85705f")][(board*7)%4]
			return wood.darkened(0.13) if (x*3+board*11)%13<2 and roll<0.75 else wood
		PAVE:
			var row := y/8
			if y%8==0 or (x+(row%2)*8)%16==0: return Color("625b60")
			var brick := ((x+(row%2)*8)/16%4+row*3)%5
			var stone:Color = [Color("8d817b"),Color("998a7f"),Color("857b7b"),Color("a08c7c"),Color("8a7776")][brick]
			return stone.darkened(0.08) if roll<0.13 else stone
		BOARD:
			# Tall painted hoarding, a panel every four metres.
			if x%32==0 or y%32==0: return _gray(0.55)
			if x%8==0: return _gray(0.72)
			if x%8 in [2,6] and y%32 in [3,28]: return _gray(0.6)
			var panel := 1.0 if (x/32+y/32)%2 else 0.88
			return _gray(panel*(0.9 if roll<0.12 else 1.0))
	return _gray(0.86 if roll<0.14 else (1.0 if roll>0.3 else 0.94))

static func _gray(v:float) -> Color:
	return Color(v,v,v)

static func _scatter(image:Image, layer:int, rng:RandomNumberGenerator):
	if layer==GRASS:
		for i in 95:
			var x := rng.randi_range(0,SIZE-1)
			var y := rng.randi_range(0,SIZE-1)
			for blade in [[0,0,0.62],[1,-1,1.04],[-1,-1,0.98],[0,1,0.7]]:
				image.set_pixel(posmod(x+blade[0],SIZE),posmod(y+blade[1],SIZE),_gray(minf(1,blade[2])))
	elif layer==DIRT:
		# Trodden popcorn, ticket stubs and gravel.
		for i in 26:
			var x := rng.randi_range(0,SIZE-1)
			var y := rng.randi_range(0,SIZE-1)
			var color:Color = [Color("655347"),Color("ab957b"),Color("655347"),Color("a16f61")][i%4]
			image.set_pixel(x,y,color)
			image.set_pixel((x+1)%SIZE,y,color)
