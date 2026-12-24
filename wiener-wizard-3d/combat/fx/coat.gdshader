shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
#include "status.gdshaderinc"

// Drawn over a wizard's own materials.
uniform float mask;
uniform vec3 foot;
varying vec3 body;

void vertex() {
	body = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - foot;
}

void fragment() {
	vec3 facet = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	vec4 film = coat(mask, body, 1.0 - abs(dot(facet, VIEW)), 0.0);
	ALBEDO = film.rgb;
	// Lighter than on enemies. You still need to recognize your friends.
	ALPHA = film.a * 0.75;
}
