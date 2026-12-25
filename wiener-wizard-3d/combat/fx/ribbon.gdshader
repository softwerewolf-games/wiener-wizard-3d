shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
#include "paint.gdshaderinc"

// A straight shot uses one camera-facing strip. U increases towards the tail.
varying flat vec4 style; // element, spent lifetime, texels along, texels across
void vertex() {
	style = vec4(INSTANCE_CUSTOM.xy, texels(length(MODEL_MATRIX[0].xyz)), texels(length(MODEL_MATRIX[1].xyz)));
}
void fragment() {
	float threshold = bayer(FRAGCOORD.xy);
	vec2 uv = chunk(UV,style.zw);
	float age = uv.x;
	float n = swirl(vec2(uv.x * 0.65, uv.y * 0.18) - vec2(held(clock) * 1.9, 0.0));
	float edge = abs(uv.y * 2.0 - 1.0) / max(0.01, 1.0 - age * 0.95);
	float streak = mask_texel(5.0,UV,style.zw);
	float ink = 1.0 - edge + (n - 0.5) * age * 1.3 + age*(streak-0.35);
	ALBEDO = ink > 0.67 ? paint(style.x, 0.92, 1.0, 0.5) : paint(style.x, ink * 0.8, 0.0, threshold);
	ALPHA = step(0.06, ink) * fade_steps((1.0 - age * age) * (1.0 - style.y * style.y), threshold);
}
