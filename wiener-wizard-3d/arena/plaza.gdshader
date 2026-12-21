shader_type spatial;
render_mode specular_disabled;

// Painted sunburst court, with screen-space filtering on the thin lines.
float stripe(float d, float half_width, float aa) {
	return 1.0-smoothstep(half_width-aa,half_width+aa,abs(d));
}

void fragment() {
	vec2 p = (INV_VIEW_MATRIX * vec4(VERTEX,1.0)).xz;
	float r = length(p);
	float aa = max(0.001, length(fwidth(p))*0.46);
	float theta = atan(p.x+0.0001,p.y);
	float rays = cos(theta*16.0);
	vec3 cream = vec3(1.0,0.935,0.68);
	vec3 rosa = vec3(0.92,0.39,0.29);
	vec3 base = mix(vec3(0.89,0.685,0.502), vec3(0.94,0.745,0.56), step(0.0,rays));
	base = mix(base, vec3(0.86,0.49,0.36), stripe(r-29.0,7.0,aa)*0.6);
	base = mix(base, cream, stripe(abs(r-29.0)-7.0,0.12,aa));
	base = mix(base, cream, stripe(r-29.0,0.09,aa)*smoothstep(-0.24,0.0,cos(theta*48.0)));
	base = mix(base, rosa, stripe(r-11.0,1.05,aa));
	base = mix(base, cream, stripe(abs(r-11.0)-0.85,0.065,aa));
	base = mix(base, cream, stripe(r-11.0,0.51,aa)*step(0.0,cos(theta*34.0)));
	base = mix(base, vec3(0.97,0.48,0.27), stripe(r,5.8,aa));
	base = mix(base, cream, stripe(r-5.6,0.12,aa));
	base = mix(base, cream, stripe(r-8.7,0.085,aa));
	base = mix(base, vec3(0.28,0.69,0.68), stripe(r-61.0,4.0,aa));
	base = mix(base, cream, stripe(r-57.45,0.15,aa));
	float tile = max(abs(fract(p.x/3.0)-0.5),abs(fract(p.y/3.0)-0.5));
	base *= 1.0 - 0.115 * stripe(1.5-3.0*tile,0.015,aa) * (1.0-smoothstep(0.03,0.145,aa));
	base *= vec3(0.82,0.86,0.94);
	ALBEDO = OUTPUT_IS_SRGB ? base : pow(base,vec3(2.2));
}
