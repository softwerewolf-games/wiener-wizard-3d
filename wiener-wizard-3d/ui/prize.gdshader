shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

// Flat painted color with one soft step of shade and a glint. The light stays put
// while the model turns, so both slide across it. Matches the look of the icons.
const vec3 KEY = vec3(-0.446, 0.713, 0.580);
const vec3 HALF_WAY = vec3(-0.251, 0.401, 0.889);

void fragment() {
	vec3 n = normalize(NORMAL);
	float key = dot(n,KEY);
	float lit = smoothstep(-0.12,0.32,key);
	float glow = 0.16*smoothstep(0.72,0.98,key)+0.45*smoothstep(0.955,0.985,dot(n,HALF_WAY));
	vec3 c = COLOR.rgb*mix(vec3(0.66,0.56,0.68),vec3(1.0),lit);
	ALBEDO = mix(c,vec3(1.0),glow);
}
