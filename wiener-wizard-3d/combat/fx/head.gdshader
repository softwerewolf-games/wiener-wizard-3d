shader_type spatial;
render_mode unshaded;
#include "paint.gdshaderinc"

varying vec2 style;
void vertex() {
	style = INSTANCE_CUSTOM.xy;
}
void fragment() {
	float face = max(0.0, dot(normalize(NORMAL), VIEW));
	float n = swirl(UV * vec2(2.0, 0.8) + style.y);
	float band = smoothstep(0.46, 0.54, n);
	vec3 body = paint(style.x, 0.18 + band * 0.43 + face * 0.22, 0.0);
	float hot = max(1.0 - smoothstep(0.23, 0.39, face), smoothstep(0.85, 0.99, face + (n-0.5)*0.4));
	ALBEDO = mix(body, paint(style.x, 0.78, 1.0), hot);
}
