shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform sampler2DArray tiles : source_color, filter_nearest_mipmap, repeat_enable;

// The Compatibility renderer lights in sRGB, so colors are used as authored.
// Layers follow the enum in tiles.gd.
void fragment() {
	int layer = int(UV2.x+0.5);
	vec3 paint;
	if (layer==5) {
		// Candy striping, two metres to a band.
		bool light = mod(floor(UV.x*4.0),2.0)<1.0;
		paint = (light ? vec3(0.71,0.65,0.54) : COLOR.rgb*0.95)*texture(tiles,vec3(UV,4.0)).rgb;
	} else {
		paint = texture(tiles,vec3(UV,float(layer))).rgb;
		if (layer==6) paint *= mix(COLOR.rgb,vec3(0.60,0.56,0.54),0.28)*1.08;
		else if (layer==3) paint = mix(paint,paint*COLOR.rgb*1.9,0.6);
	}
	ALBEDO = paint;
}
