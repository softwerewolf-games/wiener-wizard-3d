extends RefCounted

# The park's 128 px tiles, drawn by tools/build_tiles.py. Ground and blocks lay
# one tile over eight metres, props over four. Gray tiles take the mesh's colour.
enum {GRASS, DIRT, PLANK, PAVE, STRIPE, BOARD, CLOVER, GRAVEL,
	PAINTED, GRAIN, CANVAS, LEAF, BARK, METAL, STONE, GLOW,
	SHINGLE, STRAW, CRATE, SIGNS, POSTER_DOG, POSTER_HAT, POSTER_TOP, POSTER_COOK,
	GAUGE, MEDALLION, TUFTS, CORRUGATED, ROCK, COBBLE, BUNTING, PLAIN,
	WALL} # WALL has no tile of its own. block.gdshader builds it from others.
const SHEET := preload("res://arena/tiles.png")
