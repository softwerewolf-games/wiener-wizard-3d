// The atlas contains two padded rows per element, stored as display colors.
uniform sampler2D ramps : repeat_disable, filter_linear;
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
uniform float clock;

vec3 paint(float element, float value, float highlight) {
	float row = (element * 2.0 + highlight + 0.5) * 4.0;
	vec3 c = texture(ramps, vec2(clamp(value, 0.0, 1.0), row / float(textureSize(ramps, 0).y))).rgb;
	return OUTPUT_IS_SRGB ? c : pow(c, vec3(2.2));
}

float swirl(vec2 uv) {
	return 0.65 * texture(cloud, uv + clock * vec2(0.17, 0.36)).r
		+ 0.35 * texture(cloud, uv * 1.8 + clock * vec2(-0.34, 0.21)).r;
}
