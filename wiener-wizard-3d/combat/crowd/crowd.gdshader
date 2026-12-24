shader_type spatial;
render_mode unshaded;
stencil_mode write, compare_always, 1; // Marks the pixel for arena/ink.gdshader.

uniform sampler2D paint : source_color, filter_nearest, repeat_disable;
varying vec2 status;

void vertex() {
	status = INSTANCE_CUSTOM.xy;
}

void fragment() {
	float shade = OUTPUT_IS_SRGB ? pow(UV2.x, 1.0 / 2.2) : UV2.x;
	vec3 base = texture(paint, UV).rgb * shade;
	base = mix(base, vec3(0.22,0.58,1.0), status.y * 0.65);
	ALBEDO = mix(base, vec3(1.0), status.x * 0.65);
}
