shader_type spatial;
render_mode unshaded;
stencil_mode write, compare_always, 1; // Marks the pixel for arena/ink.gdshader.
#include "res://arena/steady.gdshaderinc"

uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec2 status;

void vertex() {
	status = INSTANCE_CUSTOM.xy;
}

void fragment() {
	float shade = OUTPUT_IS_SRGB ? pow(UV2.x, 1.0 / 2.2) : UV2.x;
	vec2 size = vec2(textureSize(paint, 0));
	vec2 snapped = texel_snap(UV * size, fwidth(UV * size)) / size;
	vec3 base = textureGrad(paint, snapped, dFdx(UV), dFdy(UV)).rgb * shade;
	base = mix(base, vec3(0.22,0.58,1.0), status.y * 0.65);
	ALBEDO = mix(base, vec3(1.0), status.x * 0.65);
}
