extends RefCounted

# Entries follow Rules.FIRE .. Rules.GAS. Each style supplies two gradient
# rows and the accent silhouette for the corresponding status effect.
enum { FLAME, DROP, BUBBLE, STAR, SHARD, FLASH, RING, GLOW, SPARK }
const R = preload("../rules.gd")
const Book = preload("../spellbook.gd")
const ATLAS = preload("spells.png")
enum { KINETIC = 6, STICKY, GRISTLE, ASH, CHEESE, BLOOD }
const STYLES = {
	R.FIRE: {"base":["900d39","f52b11","ff9711","fff5a5","fffdeb"], "highlight":["ff6514","fff32c","fffac0","ffffff"],
		"shape":FLAME},
	R.GREASE: {"base":["63233a","b84613","f4960f","ffd74a","fff8c4"], "highlight":["ffae16","ffdc50","fff9ab","ffffff"],
		"shape":DROP},
	R.WATER: {"base":["142c92","0866dc","00cef9","87fbff","f4ffff"], "highlight":["00adc7","40f7ff","afffff","ffffff"],
		"shape":DROP},
	# Mustard: brown at the rim, yellow all through, hardly any white.
	R.SHOCK: {"base":["573208","a86a08","e9b10c","ffdc2e","fff3a0"], "highlight":["f2bd14","ffdf35","ffee7d","fffbd8"],
		"shape":STAR},
	R.SNOW: {"base":["3b267f","5164d3","77dfff","caffff","ffffff"], "highlight":["38e3ff","a5ffff","ebfcff","ffffff"],
		"shape":SHARD},
	R.GAS: {"base":["1c3330","426a30","84a03a","b9c266","e6e6bb"], "highlight":["6f9440","b3c063","d6d996","f1f0d0"],
		"shape":BUBBLE},
	KINETIC: {"base":["56263b","c95a25","ffc44f","fff0aa"], "highlight":["fda550","ffdf86","fff8e5","ffffff"]},
	STICKY: {"base":["762064","e33684","ff86af","ffd7c6"], "highlight":["ed4a8a","ffabdc","fff2ec","ffffff"]},
	GRISTLE: {"base":["351337","af0a46","fa2948","ff9774"], "highlight":["ea1239","ff7571","ffe2bb","ffffff"]},
	ASH: {"base":["241d35","3a2c48","624559","a86662","f7ac63"], "highlight":["733342","ba5953","f4a769","ffde88"]},
	CHEESE: {"base":["932810","ed6803","ffba00","ffed5a"], "highlight":["ff8c12","ffca2b","fff7aa","ffffff"]},
	BLOOD: {"base":["26030f","72071d","a60e27","cf2c38"], "highlight":["8a0a16","b81c22","e0504a","ffb09a"]},
}

static func ramp(spell:int) -> int:
	if spell==Book.NACHO_PUMP: return CHEESE
	if spell in [Book.FRYER,Book.BACKSPLASH]: return R.GREASE # Hot fat, whatever the school.
	match Book.SPELLS[spell].schools[0]:
		"Kinetic": return KINETIC
		"Sticky": return STICKY
		"Gristle": return GRISTLE
	return Book.SPELLS[spell].style

var ramps:Texture2D
var noise:Texture2D

func _init():
	var image := Image.create(256,STYLES.size()*8,false,Image.FORMAT_RGB8)
	for i in STYLES.size():
		for row in 2:
			var gradient := Gradient.new()
			var colors := PackedColorArray()
			var stops = STYLES[i].base if row==0 else STYLES[i].highlight
			for hex in stops: colors.append(Color(hex))
			gradient.offsets = PackedFloat32Array([0,0.30,0.57,0.82,1] if stops.size()==5 else [0,0.35,0.72,1])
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
	mat.set_shader_parameter("atlas",ATLAS)
	return mat
