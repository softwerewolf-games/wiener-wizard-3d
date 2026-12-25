shader_type spatial;
render_mode unshaded;
#include "paint.gdshaderinc"

varying flat vec2 style;
void vertex() {
	style = INSTANCE_CUSTOM.xy;
}
void fragment() {
	// One tone per polygon instead of a smooth ball.
	vec3 facet = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	float face = abs(dot(facet, VIEW));
	float n = swirl(chunk(UV,vec2(16.0,8.0)) * vec2(2.0, 0.8) + style.y);
	vec3 body = paint(style.x, 0.18 + step(0.5,n) * 0.43 + face * 0.22, 0.0, bayer(FRAGCOORD.xy));
	float hot = max(step(face,0.31), step(0.92, face + (n-0.5)*0.4));
	ALBEDO = mix(body, paint(style.x, 0.78, 1.0, 0.5), hot);
}
