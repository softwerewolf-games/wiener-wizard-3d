shader_type spatial;
render_mode specular_disabled, cull_disabled;
stencil_mode write, compare_always, 1; // Marks the pixel for ink.gdshader.
#include "cel.gdshaderinc"
#include "tiles.gdshaderinc"

const int LEAF = 11;
const int GLOW = 15;
varying vec3 tint;
varying float up;
varying float blink;

// Built by paint.gd. UV2 is the tile layer and whether a batch's own colour,
// its custom data, applies to the part.
void vertex() {
	tint = mix(vec3(1.0),INSTANCE_CUSTOM.rgb,UV2.y);
	vec3 spot = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	up = normalize(MODEL_NORMAL_MATRIX*NORMAL).y;
	int layer = int(UV2.x+0.5);
	if (layer==LEAF) VERTEX.xz += 0.05*sin(TIME*1.6+spot.x*0.4+spot.z*0.3+vec2(0.0,1.3))*max(VERTEX.y-1.5,0.0)*0.5;
	// Lamps chase each other along a string.
	blink = 1.05+0.20*sin(TIME*3.2-(spot.x+spot.z)*1.1+spot.y*0.7);
}

void fragment() {
	int layer = int(UV2.x+0.5);
	vec3 hue = COLOR.rgb*tint;
	if (layer==GLOW) {
		ALBEDO = vec3(0.0);
		EMISSION = hue*blink;
	} else {
		ALBEDO = tinted(tile(UV,float(layer)),hue);
		AO = skylight(FRONT_FACING ? up : -up);
	}
}
