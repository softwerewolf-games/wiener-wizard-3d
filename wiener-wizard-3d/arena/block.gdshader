shader_type spatial;
render_mode specular_disabled;
stencil_mode write, compare_always, 1; // Marks the pixel for ink.gdshader.
#include "cel.gdshaderinc"
#include "steady.gdshaderinc"

uniform sampler2DArray tiles : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

vec3 tile(vec2 uv, float layer) {
	vec2 texel = uv*64.0;
	return textureGrad(tiles,vec3(texel_snap(texel,fwidth(texel))/64.0,layer),dFdx(uv),dFdy(uv)).rgb;
}

// The Compatibility renderer lights in sRGB, so colors are used as authored.
// Layers follow the enum in tiles.gd.
void fragment() {
	int layer = int(UV2.x+0.5);
	vec3 paint;
	if (layer==4) {
		// Candy striping, two metres to a band.
		float band = UV.x*2.0;
		float w = fwidth(band);
		float light = mix(cover(abs(fract(band+0.25)-0.5)-0.25,w),0.5,smoothstep(0.4,1.0,w));
		paint = mix(COLOR.rgb*0.95,vec3(0.95,0.84,0.60),light);
	} else {
		paint = tile(UV,float(layer));
		if (layer==5) paint *= COLOR.rgb;
		else if (layer==3) paint = mix(paint,COLOR.rgb*0.72,0.22); // Neutral enough for red and white tells.
	}
	ALBEDO = paint;
}
