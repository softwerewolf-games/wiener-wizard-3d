// The atlas contains two padded rows per element, stored as display colors.
uniform sampler2D ramps : repeat_disable, filter_linear;
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
uniform sampler2D atlas : repeat_disable, filter_linear;
uniform float clock;

// vfxgen.game lays out two rows of static tiles followed by 128 px frames.
vec2 mask_uv(float cell, vec2 uv) {
	bool small = cell >= 16.0;
	float columns = small ? 16.0 : 8.0;
	float side = small ? 128.0 : 256.0;
	float index = small ? cell - 16.0 : cell;
	vec2 origin = vec2(mod(index,columns),floor(index/columns)) * side;
	if (small) origin.y += 512.0;
	return (origin + vec2(0.5) + (side-1.0)*uv) / vec2(textureSize(atlas,0));
}

vec3 paint(float element, float value, float highlight) {
	float row = (element * 2.0 + highlight + 0.5) * 4.0;
	vec3 c = texture(ramps, vec2(clamp(value, 0.0, 1.0), row / float(textureSize(ramps, 0).y))).rgb;
	return OUTPUT_IS_SRGB ? c : pow(c, vec3(2.2));
}

float swirl(vec2 uv) {
	return 0.65 * texture(cloud, uv + clock * vec2(0.17, 0.36)).r
		+ 0.35 * texture(cloud, uv * 1.8 + clock * vec2(-0.34, 0.21)).r;
}
