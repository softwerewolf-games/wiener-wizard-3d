shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "paint.gdshaderinc"

// The wake of a swung blade. slash.gd supplies a unit strip that is bent here:
// U runs from the oldest edge to the blade, V from its heel out to its tip.
uniform float heel; // where the blade starts, as a share of its reach
varying flat vec4 style; // element, tail angle, blade angle, opacity
varying flat vec2 grain;

void vertex() {
	style = INSTANCE_CUSTOM;
	float angle = mix(style.y,style.z,UV.x);
	// As wide as the blade where it leaves the steel, then drawn out to a point.
	float inner = mix(0.95,heel,pow(UV.x,0.55));
	float reach = mix(inner,1.0,UV.y);
	VERTEX = vec3(-sin(angle),1.0,-cos(angle))*reach;
	float metres = length(MODEL_MATRIX[0].xyz);
	grain = vec2(texels(metres*(style.z-style.y)),texels(metres*(1.0-heel)));
}

void fragment() {
	float threshold = bayer(FRAGCOORD.xy);
	vec2 uv = chunk(UV,grain);
	// Speed lines follow the arc and break up as they age.
	float streak = textureLod(cloud,vec2(uv.x*0.12-style.z*0.15,uv.y*1.3),0.0).r;
	float ink = 0.2+uv.x*0.6+uv.y*0.35+(streak-0.5)*0.8;
	float rim = smoothstep(0.8,0.95,uv.y);
	bool hot = ink+rim*0.35 > 1.0;
	ALBEDO = hot ? paint(style.x,0.92,1.0,0.5) : paint(style.x,0.25+ink*0.6,0.0,threshold);
	float body = step(0.22,ink+rim*0.25);
	ALPHA = body*fade_steps(min(1.0,0.55+uv.x*0.9+rim*0.4)*style.w,threshold);
}
