shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_test_disabled, depth_draw_never, shadows_disabled;
stencil_mode read, compare_equal, 1;

// Ink lines from scene depth, for the arena and the crowd. Wizards have an
// outline in their model, and a second line there looks doubled.
// Inverse depth is linear across any flat surface, so its second difference
// is zero on planes at every angle and spikes at corners and silhouettes.
// Compatibility stores depth in 0..1 and expects -1..1 clip space.
#define DEPTH_NDC(d) ((d)*2.0-1.0)
uniform sampler2D depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 ink : source_color = vec3(0.13,0.07,0.15);
uniform float crease = 1.5; // change of slope that counts as a corner
uniform vec2 fade = vec2(20.0,95.0);

void vertex() {
	POSITION = vec4(VERTEX.xy*2.0,1.0,1.0);
}

float nearness(vec2 uv, mat4 unproject) {
	vec4 view = unproject*vec4(0.0,0.0,DEPTH_NDC(textureLod(depth,uv,0.0).r),1.0);
	return -view.w/view.z;
}

void fragment() {
	vec2 step_x = vec2(1.0/VIEWPORT_SIZE.x,0.0);
	vec2 step_y = vec2(0.0,1.0/VIEWPORT_SIZE.y);
	float here = nearness(SCREEN_UV,INV_PROJECTION_MATRIX);
	// How far the surface falls away towards each neighbour.
	vec2 before = here-vec2(nearness(SCREEN_UV-step_x,INV_PROJECTION_MATRIX),nearness(SCREEN_UV-step_y,INV_PROJECTION_MATRIX));
	vec2 after = here-vec2(nearness(SCREEN_UV+step_x,INV_PROJECTION_MATRIX),nearness(SCREEN_UV+step_y,INV_PROJECTION_MATRIX));
	// Slope per pixel, so resolution and field of view do not matter.
	// Compatibility renders upside down, which makes the vertical scale negative.
	float pixel = 2.0*abs(INV_PROJECTION_MATRIX[1][1])/VIEWPORT_SIZE.y;
	float unit = max(here,0.0001)*pixel;
	vec2 bend = (before+after)/unit;
	// Seen edge on, the small angles between the facets of a curve look steep.
	// Turn slope into angle where one surface carries on past this pixel.
	vec2 slant = min(abs(before),abs(after))/unit*step(before*after,vec2(0.0));
	bend /= 1.0+slant*slant;
	// Wires and flags a pixel wide keep their colour.
	bend *= 1.0-smoothstep(crease*2.0,crease*6.0,min(before,after)/unit);
	// Ink the near side of an outline. Also ink inside corners, but not the
	// far side of a silhouette, which would double the line.
	float outer = max(bend.x,bend.y);
	float inner = max(-bend.x,-bend.y);
	// Ramps instead of cutoffs, so a borderline corner fades and does not blink.
	float line = max(smoothstep(crease*0.7,crease*2.0,outer),
		smoothstep(crease*0.7,crease*2.0,inner)*(1.0-smoothstep(crease*3.0,crease*6.0,inner)));
	// The outermost pixels have no neighbour to compare with.
	vec2 rim = min(SCREEN_UV,1.0-SCREEN_UV)*VIEWPORT_SIZE;
	line *= step(1.0,min(rim.x,rim.y));
	ALBEDO = ink;
	ALPHA = line*(1.0-smoothstep(fade.x,fade.y,1.0/max(here,0.0001)));
}
