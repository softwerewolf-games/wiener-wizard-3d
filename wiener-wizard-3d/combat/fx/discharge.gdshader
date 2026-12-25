shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, skip_vertex_transform;
#include "paint.gdshaderinc"

uniform bool contact = false;
varying vec4 style;
varying float charge;

void vertex() {
	// Per instance: ramp, local age, link power, stable phase.
	style = INSTANCE_CUSTOM;
	float age = style.y;
	float u = VERTEX.x;
	float seed = style.w;
	float gate = contact ? 1.0 : 4.0*u*(1.0-u);
	// Keep both anchors exact and all vertices of a junction together.
	// A brief return stroke runs back along the ionized path.
	float beat = (age-0.46+0.15*clamp(u,0.0,1.0))*12.0;
	float pulse = exp(-beat*beat);
	charge = (1.0-smoothstep(0.44,0.99,age))*(0.90+0.10*cos(15.0*age)+0.32*pulse);
	float phase = seed + floor(age*6.0);
	vec2 curl = vec2(sin(seed+11.0*u),cos(seed*2.0-9.0*u))*0.042;
	vec2 noise = vec2(sin(75.0*u+phase*3.1),cos(49.0*u-phase*1.8));
	vec3 local = VERTEX;
	local.yz += gate*(curl+noise*(0.006+0.009*pulse));
	vec3 point = (MODELVIEW_MATRIX*vec4(local,1.0)).xyz;
	if (!contact) {
		// Let the channel rise off the direct sight line. World up keeps
		// this bend fixed when looking down or circling a cast.
		float rise = min(length(MODEL_MATRIX[0].xz)*0.31,1.95);
		point += VIEW_MATRIX[1].xyz*rise*gate;
	}
	vec3 tangent = normalize(mat3(MODELVIEW_MATRIX)*NORMAL);
	vec3 axis = normalize(MODELVIEW_MATRIX[1].xyz);
	if (abs(dot(tangent,axis))>0.98) axis = normalize(MODELVIEW_MATRIX[2].xyz);
	vec3 across = normalize(cross(tangent,axis));
	vec3 up = cross(across,tangent);
	// Squirted, not drawn: thick, with lumps along it.
	float width = (0.092+0.034*style.z)*(0.82+0.30*sin(seed+u*31.0)*sin(seed*1.7+u*13.0));
	width *= (0.50+0.6*charge)*UV.x;
	width *= clamp(-point.z*0.075,0.32,1.42);
	if (UV.y>0.5) {
		vec3 side = cross(tangent,point);
		if (dot(side,side)<0.00001) side = across;
		point += normalize(side)*UV2.x*width*2.1;
	} else {
		point += (across*UV2.x+up*UV2.y)*width;
	}
	VERTEX = point;
}
void fragment() {
	float threshold = bayer(FRAGCOORD.xy);
	float energy = charge*(0.84+0.16*style.z);
	if (UV.y>0.5) {
		// A dark rim around the squirt, like the ink on everything else.
		ALBEDO = paint(style.x,abs(UV2.x)>0.8 ? 0.0 : 0.4,0.0,0.5);
		ALPHA = fade_steps(energy,threshold);
	} else {
		// Lit from above, with a wet gleam along the top while it is live.
		float top = UV2.y;
		float tone = top>-0.6 ? 0.8 : 0.6;
		ALBEDO = charge>0.45 && top>0.6 ? paint(style.x,0.6,1.0,0.5) : paint(style.x,tone,0.0,0.5);
		ALPHA = fade_steps(smoothstep(0.0,0.53,energy)*smoothstep(0.0,0.18,UV.x),threshold);
	}
}
