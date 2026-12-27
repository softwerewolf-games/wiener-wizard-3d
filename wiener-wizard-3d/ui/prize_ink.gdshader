shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;

// The model again, a little larger and inside out, for an outline of one width.
// It sits back a touch, so shallow creases stay clean.
uniform float width = 0.036;
uniform float back = 0.045;

void vertex() {
	vec4 at = MODELVIEW_MATRIX*vec4(VERTEX+NORMAL*width,1.0);
	at.z -= back;
	POSITION = PROJECTION_MATRIX*at;
}

void fragment() { ALBEDO = vec3(0.051,0.031,0.078); }
