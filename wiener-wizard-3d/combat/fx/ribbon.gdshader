shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
#include "paint.gdshaderinc"

// A straight shot uses one camera-facing strip. U increases towards the tail.
varying vec2 style;
void vertex() {
	style = INSTANCE_CUSTOM.xy; // element, spent lifetime
}
void fragment() {
	float age = UV.x;
	float n = swirl(vec2(UV.x * 0.65, UV.y * 0.18) - vec2(clock * 1.9, 0.0));
	float edge = abs(UV.y * 2.0 - 1.0) / max(0.01, 1.0 - age * 0.95);
	float streak = texture(atlas,mask_uv(5.0,UV)).r;
	float ink = 1.0 - edge + (n - 0.5) * age * 1.3 + age*(streak-0.35);
	ALBEDO = mix(paint(style.x, ink * 0.8, 0.0), paint(style.x, 0.92, 1.0), smoothstep(0.63, 0.72, ink));
	ALPHA = smoothstep(0.0, 0.12, ink) * (1.0 - age * age) * (1.0 - style.y * style.y);
}
