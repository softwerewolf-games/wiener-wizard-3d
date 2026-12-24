shader_type spatial;
render_mode specular_disabled;
stencil_mode write, compare_always, 1; // Marks the pixel for ink.gdshader.
#include "cel.gdshaderinc"

uniform sampler2DArray tiles : source_color, filter_nearest_mipmap, repeat_enable;

// The Compatibility renderer lights in sRGB, so colors are used as authored.
// Layers follow the enum in tiles.gd.
void fragment() {
	int layer = int(UV2.x+0.5);
	vec3 paint;
	if (layer==4) {
		// Candy striping, two metres to a band.
		bool light = mod(floor(UV.x*4.0),2.0)<1.0;
		paint = light ? vec3(0.95,0.84,0.60) : COLOR.rgb*0.95;
	} else {
		paint = texture(tiles,vec3(UV,float(layer))).rgb;
		if (layer==5) paint *= COLOR.rgb;
		else if (layer==3) paint = mix(paint,COLOR.rgb*0.72,0.22); // Neutral enough for red and white tells.
	}
	ALBEDO = paint;
}
