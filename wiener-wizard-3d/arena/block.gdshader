shader_type spatial;
render_mode specular_disabled;
stencil_mode write, compare_always, 1; // Marks the pixel for ink.gdshader.
#include "cel.gdshaderinc"
#include "tiles.gdshaderinc"

// Layers follow the enum in tiles.gd.
const int PLANK = 2;
const int PAVE = 3;
const int STRIPE = 4;
const int BOARD = 5;
const int WALL = 32;
const float BAND = 1.2;
const float FRIEZE = 2.2;

// Candy striping, two metres to a band.
vec3 candy(vec2 uv, vec3 hue) {
	float band = uv.x*2.0;
	float w = fwidth(band);
	float light = mix(cover(abs(fract(band+0.25)-0.5)-0.25,w),0.5,smoothstep(0.4,1.0,w));
	return mix(hue*0.95,vec3(0.95,0.84,0.60),light)*tile(uv,4.0).rgb;
}

// The Compatibility renderer lights in sRGB, so colors are used as authored.
void fragment() {
	int layer = int(UV2.x+0.5);
	vec3 hue = COLOR.rgb;
	vec3 paint;
	vec3 glow = vec3(0.0);
	if (layer==WALL) {
		// UV2.y is the height of the wall here. Bands hang from the top edge:
		// striping, a row of lamps, a painted frieze, boards and a stone foot.
		float y = UV.y*8.0;
		float top = UV2.y;
		float down = top-y;
		float w = max(fwidth(y),0.0001);
		vec2 at = UV;
		float pick = 5.0;
		if (down<FRIEZE && top>4.5) {
			at = vec2(UV.x*2.0,(down-BAND)*0.25);
			pick = 30.0;
			hue *= 0.80;
		} else if (y<1.0 && top>3.5) {
			pick = 14.0;
			hue = vec3(0.66,0.54,0.58);
		}
		paint = tinted(tile(at,pick),hue);
		// Weather creeps up from the ground in dithered steps.
		vec2 cell = floor(UV*TEXELS);
		float damp = (1.0-smoothstep(0.0,3.6,y+sin(UV.x*31.0)*0.5+sin(UV.x*13.0)*0.6))*step(3.5,top);
		paint *= 1.0-0.32*mix(soft_floor(damp*3.0+hash(cell)*0.8,0.01)/3.0,damp,smoothstep(0.3,1.0,w*16.0));
		paint = mix(paint,candy(UV,COLOR.rgb),cover(down-BAND,w));
		paint = mix(paint,vec3(0.17,0.10,0.18),cover(abs(down-BAND-0.02)-0.07,w));
		if (top>4.5) {
			float lamp = length(vec2((fract(UV.x*8.0)-0.5),down-BAND))-0.17;
			float on = cover(lamp,max(w,fwidth(UV.x*8.0)))*(1.0-smoothstep(0.25,0.6,w));
			paint *= 1.0-on;
			glow = vec3(1.0,0.83,0.42)*on*(0.82+0.18*sin(TIME*3.2-floor(UV.x*8.0)*1.6));
		}
	} else if (layer==STRIPE) {
		paint = candy(UV,hue);
	} else {
		paint = tinted(tile(UV,float(layer)),hue);
		if (layer==PAVE) paint = mix(paint,hue*0.72,0.22); // Neutral enough for red and white tells.
	}
	ALBEDO = paint;
	EMISSION = glow;
}
