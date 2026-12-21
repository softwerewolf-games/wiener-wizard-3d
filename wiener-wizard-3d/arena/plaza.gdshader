shader_type spatial;
render_mode specular_disabled;

uniform float first_loop;
uniform float loop_step;
uniform float spoke;
uniform float boundary;

// Painted sunburst court, with screen-space filtering on the thin lines.
float stripe(float d, float half_width, float aa) {
	return 1.0-smoothstep(half_width-aa,half_width+aa,abs(d));
}

void fragment() {
	vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX,1.0)).xyz;
	vec2 p = world.xz;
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

	float tile = max(abs(fract(p.x/3.0)-0.5),abs(fract(p.y/3.0)-0.5));
	base *= 1.0 - 0.115 * stripe(1.5-3.0*tile,0.015,aa) * (1.0-smoothstep(0.03,0.145,aa));
	// Broad looping trails and six spokes lead from the court to the hills.
	float ring = abs(mod(r-first_loop+loop_step*0.5,loop_step)-loop_step*0.5);
	float bend = sin((r-first_loop)*6.283185/loop_step);
	float angle = theta-spoke-0.055*bend;
	float lane = abs(sin(angle*3.0))*r/3.0;
	float road = min(lane,ring);
	float patch = sin(p.x*0.41+cos(p.y*0.13))*sin(p.y*0.39+sin(p.x*0.25));
	float turf = smoothstep(0.0,15.0,world.y) + 0.06*floor(3.0*patch);
	vec3 grass = mix(vec3(0.15,0.68,0.52),vec3(0.75,0.88,0.32),turf);
	// Scattered buttercups on the slopes. Fade before they alias at distance.
	vec2 cell = p/1.8;
	vec2 seed = fract(sin(mat2(vec2(12.1,27.3),vec2(31.7,16.5))*floor(cell))*813.2);
	vec2 flower = fract(cell)-0.2-seed*0.6;
	float petals = length(flower)+0.02*cos(5.0*atan(flower.x+0.0001,flower.y));
	float bloom = stripe(petals,0.09,aa)*step(0.15,patch)*(1.0-smoothstep(0.02,0.09,aa));
	grass = mix(grass,mix(cream,vec3(1.0,0.65,0.08),stripe(length(flower),0.04,aa)),bloom);
	vec3 track = mix(vec3(0.94,0.67,0.37),vec3(0.98,0.79,0.52),stripe(road,3.6,aa));
	track = mix(track,cream,stripe(road-3.8,0.14,aa));
	track = mix(track,cream,stripe(road,0.13,aa)*step(0.0,sin(lane<ring ? r*1.2 : theta*120.0)));
	vec3 hills = mix(grass,track,stripe(road,4.45,aa));
	base = mix(base,hills,smoothstep(first_loop-5.0,first_loop-4.0,r));
	base = mix(base,vec3(0.22,0.69,0.52),smoothstep(boundary-6.0,boundary,r));
	// A sandy beach beyond the coaster keeps the horizon continuous.
	float coast = r-boundary-70.0+5.0*sin(theta*8.0)+2.0*cos(theta*23.0);
	base = mix(base,cream,smoothstep(-15.0,-11.0,coast));
	base = mix(base,vec3(0.1,0.65,0.86),smoothstep(-2.0,12.0,coast));
	base = mix(base,cream,stripe(coast-5.0,0.8,aa));
	base *= vec3(0.82,0.86,0.94);
	ALBEDO = OUTPUT_IS_SRGB ? base : pow(base,vec3(2.2));
}
