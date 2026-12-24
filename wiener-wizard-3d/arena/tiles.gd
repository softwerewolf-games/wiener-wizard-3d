extends RefCounted

# Drawn 64 px tiles, eight pixels to the metre. Flat shapes in two or three
# tones with ink seams, to sit beside the wizards' cel-shaded paint.
const SIZE := 64
# STRIPE is painted entirely by the shader.
enum {GRASS, DIRT, PLANK, PAVE, STRIPE, BOARD}
const INK := Color("452f4c")

static func build() -> Texture2DArray:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1893
	var images:Array[Image] = []
	for layer in BOARD+1:
		var image := Image.create_empty(SIZE,SIZE,false,Image.FORMAT_RGBA8)
		for y in SIZE:
			for x in SIZE: image.set_pixel(x,y,_texel(layer,x,y))
		if layer==GRASS: _tufts(image,rng)
		elif layer==DIRT: _pebbles(image,rng)
		image.generate_mipmaps()
		images.append(image)
	var array := Texture2DArray.new()
	array.create_from_images(images)
	return array

# Grass and boards are neutral. The mesh supplies their hue.
static func _texel(layer:int, x:int, y:int) -> Color:
	match layer:
		DIRT: return Color("d08c49")
		PLANK:
			# Metre-wide boards across the route, with staggered butt joints.
			var board := y/8
			if y%8==0: return Color("5a2c22")
			if (x+board*27)%64==0: return Color("5a2c22")
			var wood:Color = [Color("c97d3e"),Color("b96f37"),Color("d08544"),Color("bf743a")][(board*3)%4]
			# One cut of highlight along the top of each board.
			return wood.lightened(0.16) if y%8==1 and (x+board*19)%64<38 else wood
		PAVE:
			var row := y/16
			var shift := (x+(row%2)*16)%SIZE
			if y%16==0 or shift%32==0: return INK
			var stone:Color = [Color("8f6a66"),Color("a0765f"),Color("80627a"),Color("a87b5a"),Color("8c6070")][(shift/32+row*3)%5]
			return stone.lightened(0.13) if y%16==1 or shift%32==1 else stone
		BOARD:
			# Painted hoarding, two metres to a board with a rail every eight.
			if y<2: return _gray(0.42)
			if x%16==0: return _gray(0.55)
			return _gray(0.9 if (x/16)%2 else 1.0)
	return _gray(1.0 if layer==STRIPE else 0.94)

static func _gray(v:float) -> Color:
	return Color(v,v,v)

static func _tufts(image:Image, rng:RandomNumberGenerator):
	for i in 7:
		var x := rng.randi_range(0,SIZE-1)
		var y := rng.randi_range(0,SIZE-1)
		for blade in [[-2,-1],[-1,0],[0,-2],[0,-1],[0,0],[1,0],[2,-1]]:
			image.set_pixel(posmod(x+blade[0],SIZE),posmod(y+blade[1],SIZE),_gray(0.72))

static func _pebbles(image:Image, rng:RandomNumberGenerator):
	for i in 6:
		var x := rng.randi_range(0,SIZE-1)
		var y := rng.randi_range(0,SIZE-1)
		var wide := rng.randi_range(2,5)
		for dx in wide:
			for dy in 2:
				image.set_pixel((x+dx)%SIZE,(y+dy)%SIZE,Color("e3a660") if dy==0 else Color("a9683a"))
