extends RefCounted

# Entries follow Rules.FIRE .. Rules.GAS. Each style supplies two gradient
# rows, the accent silhouette, and the vertical drift of impact fragments.
enum { FLAME, DROP, BUBBLE, STAR, SHARD, FLASH, RING, GLOW, SPARK }
const R = preload("../rules.gd")
const STYLES = {
	R.FIRE: {"base":["a50936","ff4016","ffb214","fff497"], "highlight":["ff6514","fff32c","fffac0","ffffff"],
		"shape":FLAME, "drift":1.1},
	R.GREASE: {"base":["81302a","e7760e","ffbe16","ffe276"], "highlight":["ffae16","ffdc50","fff9ab","ffffff"],
		"shape":DROP, "drift":-0.5},
	R.WATER: {"base":["173bc4","008fea","00d6fc","a8fbff"], "highlight":["00adc7","40f7ff","afffff","ffffff"],
		"shape":DROP, "drift":-0.8},
	R.SHOCK: {"base":["481398","ffab00","ffe514","ffff97"], "highlight":["ffdc00","fff939","ffffbd","ffffff"],
		"shape":STAR, "drift":0.0},
	R.SNOW: {"base":["4851c6","559de4","91f6ff","e6ffff"], "highlight":["38e3ff","a5ffff","ebfcff","ffffff"],
		"shape":SHARD, "drift":-0.2},
	R.GAS: {"base":["285828","52ae17","b4f920","edff80"], "highlight":["86df32","e4ff65","f8ff9a","ffffff"],
		"shape":BUBBLE, "drift":0.7},
}

var ramps:Texture2D
var noise:Texture2D

func _init():
	var image := Image.create(256,STYLES.size()*8,false,Image.FORMAT_RGB8)
	for i in STYLES.size():
		for row in 2:
			var gradient := Gradient.new()
			gradient.offsets = PackedFloat32Array([0,0.35,0.72,1])
			var colors := PackedColorArray()
			var stops = STYLES[i].base if row==0 else STYLES[i].highlight
			for hex in stops: colors.append(Color(hex))
			gradient.colors = colors
			for x in 256:
				var c := gradient.sample(x/255.0)
				for y in 4: image.set_pixel(x,8*i+row*4+y,c)
	ramps = ImageTexture.create_from_image(image)
	var cloud := FastNoiseLite.new()
	cloud.seed = 521
	cloud.frequency = 0.065
	cloud.fractal_octaves = 3
	var texture := cloud.get_seamless_image(128,128)
	texture.generate_mipmaps()
	noise = ImageTexture.create_from_image(texture)

func material(shader:Shader) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("ramps",ramps)
	mat.set_shader_parameter("cloud",noise)
	return mat
