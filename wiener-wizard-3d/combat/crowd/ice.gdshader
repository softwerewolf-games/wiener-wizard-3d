shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled;
#include "../fx/pixel.gdshaderinc"

uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
varying vec3 body;
varying flat vec2 look; // opacity, seed

void vertex() {
	body = VERTEX;
	look = INSTANCE_CUSTOM.xy;
}

void fragment() {
	vec3 facet = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	float rim = floor((1.0 - abs(dot(facet, VIEW))) * 3.0 + 0.5) / 3.0;
	vec2 at = (floor(vec2(body.x + body.z * 0.7, body.y) * SPRITE_TEXELS) + 0.5) / SPRITE_TEXELS;
	float grain = textureLod(cloud, at * 0.17 + look.y, 0.0).r;
	float crack = step(abs(grain - 0.5), 0.012);
	// A flat glint per facet reads as cut ice without any lighting.
	float glint = step(0.72, fract(dot(facet, vec3(1.7, 2.3, 0.9)) + 0.2));
	vec3 tint = mix(vec3(0.25, 0.62, 1.0), vec3(0.72, 0.95, 1.0), glint * 0.7 + rim * 0.3);
	ALBEDO = mix(tint, vec3(1.0), crack * 0.8);
	ALPHA = clamp(0.26 + 0.42 * rim + 0.18 * glint + 0.45 * crack, 0.0, 0.92) * fade_steps(look.x, bayer(FRAGCOORD.xy));
}
