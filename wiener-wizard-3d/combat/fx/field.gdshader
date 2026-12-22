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
	// World-space patterns stay continuous across adjacent puddles.
	float tile = gas || burning ? 14.0 : (element==2.0 ? 12.0 : 13.0);
	vec2 flow = world * 0.16 + vec2(0.018,-0.049)*clock + n*0.095;
	float detail = texture(atlas,mask_uv(tile,fract(flow))).r;
	float oil = n * 0.73 + detail * 0.27 + ripple * 0.045;
	// The thin outline is the exact gameplay limit. Inside it the liquid
	// breaks up into tongues and islands instead of filling a solid disc.
	float pool = texture(atlas,mask_uv(0.0,offset.xz*0.48+0.5)).r;
	float rim = 1.0-smoothstep(0.006,0.012+fwidth(r),1.0-r);
	float edge = pool + 0.21*(oil-0.5);
	if (rim<0.01 && edge<0.10 && r>0.38) discard;
	float band = smoothstep(0.49, 0.51, oil);
	float glint = smoothstep(0.59, 0.62, oil) - smoothstep(0.64, 0.66, oil);
	float heat = burning ? 0.28 * smoothstep(0.51, 0.66, n) : 0.0;
	float shade = 0.18 + band * 0.10 + 0.24 * n + heat + glint * 0.19;
	shade += 0.34*smoothstep(0.40,0.94,pool);
	if (gas) shade -= 0.09;
	if (element==2.0) shade += 0.36 * smoothstep(0.46,0.81,detail);
	vec3 ink = paint(element, shade, 0.0);
	if (rim>0.0) ink = mix(vec3(0.14,0.16,0.24),paint(element,0.60,0.0),rim*0.45);
	ALBEDO = ink;
}
