shader_type spatial;
render_mode unshaded, cull_disabled;
#include "paint.gdshaderinc"

uniform float element;
uniform bool burning;
uniform bool gas;
varying vec3 offset;
varying vec2 world;

void vertex() {
	offset = VERTEX;
	world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
}
void fragment() {
	// Combat measures 3D distance even on the banked track.
	float r = length(offset);
	if (r > 1.0) discard;
	float n = swirl(world * 0.13);
	float ripple = sin(r * 21.0 - clock * 3.0 + n * 6.0);
	float oil = n + ripple * 0.045;
	if (gas && r < 0.94 && oil < 0.66) discard;
	float band = smoothstep(0.49, 0.51, oil);
	float glint = smoothstep(0.59, 0.62, oil) - smoothstep(0.64, 0.66, oil);
	float heat = burning ? 0.28 * smoothstep(0.51, 0.66, n) : 0.0;
	float shade = 0.12 + band * 0.18 + 0.22 * n + heat + glint * 0.29;
	vec3 ink = paint(element, shade, 0.0);
	if (r > 0.91 + (n-0.5)*0.09) ink = paint(element, 0.39 + ripple*0.13, 1.0);
	if (r > 0.974) ink = paint(element, 0.05, 0.0);
	ALBEDO = ink;
}
