shader_type spatial;
render_mode specular_disabled, cull_disabled;
stencil_mode write, compare_always, 1; // Marks the pixel for ink.gdshader.
#include "cel.gdshaderinc"

// Props are flat vertex paint, like the wizards.
void fragment() {
	ALBEDO = COLOR.rgb;
}
