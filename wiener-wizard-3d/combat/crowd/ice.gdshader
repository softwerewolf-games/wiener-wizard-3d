shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled;

uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
varying vec3 body;
varying vec2 look; // opacity, seed

void vertex() {
	body = VERTEX;
	look = INSTANCE_CUSTOM.xy;
}

void fragment() {
	vec3 facet = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	float rim = 1.0 - abs(dot(facet, VIEW));
	float grain = texture(cloud, vec2(body.x + body.z * 0.7, body.y) * 0.17 + look.y).r;
	float crack = 1.0 - smoothstep(0.006, 0.016, abs(grain - 0.5));
	// A flat glint per facet reads as cut ice without any lighting.
	float glint = smoothstep(0.5, 0.95, fract(dot(facet, vec3(1.7, 2.3, 0.9)) + 0.2));
	vec3 tint = mix(vec3(0.25, 0.62, 1.0), vec3(0.72, 0.95, 1.0), glint * 0.7 + rim * 0.3);
	ALBEDO = mix(tint, vec3(1.0), crack * 0.8);
	ALPHA = clamp(0.26 + 0.42 * rim + 0.18 * glint + 0.45 * crack, 0.0, 0.92) * look.x;
}
