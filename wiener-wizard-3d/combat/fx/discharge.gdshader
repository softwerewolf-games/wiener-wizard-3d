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
		float rise = min(length(MODEL_MATRIX[0].xz)*0.105,1.1);
		point += VIEW_MATRIX[1].xyz*rise*gate;
	}
	vec3 tangent = normalize(mat3(MODELVIEW_MATRIX)*NORMAL);
	vec3 axis = normalize(MODELVIEW_MATRIX[1].xyz);
	if (abs(dot(tangent,axis))>0.98) axis = normalize(MODELVIEW_MATRIX[2].xyz);
	vec3 across = normalize(cross(tangent,axis));
	vec3 up = cross(across,tangent);
	float width = (0.054+0.021*style.z)*(0.8+0.20*sin(seed+u*23.0));
	width *= (0.50+0.6*charge)*UV.x;
	width *= clamp(-point.z*0.075,0.32,1.42);
	if (UV.y>0.5) {
		vec3 side = cross(tangent,point);
		if (dot(side,side)<0.00001) side = across;
		point += normalize(side)*UV2.x*width*5.6;
	} else {
		point += (across*UV2.x+up*UV2.y)*width;
	}
	VERTEX = point;
}
void fragment() {
	float energy = charge*(0.84+0.16*style.z);
	if (UV.y>0.5) {
		float r = abs(UV2.x);
		// A cool falloff separates the hot gold edge from the sunlit court.
		float gold = 1.0-smoothstep(0.28,0.52,r);
		ALBEDO = mix(paint(style.x,0.0,0.0),paint(style.x,0.84-0.87*r,0.0),gold);
		ALPHA = (1.0-smoothstep(0.08,1.0,r))*energy*mix(0.53,1.0,gold);
	} else {
		float hot = smoothstep(0.15,0.8,charge);
		ALBEDO = mix(paint(style.x,0.67,0.0),paint(style.x,0.97,1.0),hot);
		ALPHA = smoothstep(0.0,0.53,energy)*smoothstep(0.0,0.18,UV.x);
	}
}
