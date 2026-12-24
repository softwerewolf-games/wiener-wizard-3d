shader_type sky;

// Painted backdrop: flat desert-sky bands and outlined clouds on a coarse grid.
uniform vec3 haze : source_color = vec3(0.89,0.71,0.49);

// wrap: lattice cells around the horizon, so the seam behind matches.
float puff(vec2 p, float wrap) {
	vec2 i = floor(p);
	vec2 f = p-i;
	f = f*f*(3.0-2.0*f);
	vec4 column = mod(vec4(i.x,i.x+1.0,i.x,i.x+1.0),wrap);
	vec4 h = fract(sin(column*12.7+vec4(i.y,i.y,i.y+1.0,i.y+1.0)*78.2)*437.5);
	return mix(mix(h.x,h.y,f.x),mix(h.z,h.w,f.x),f.y);
}

bool cloud(vec2 cell) {
	float lift = clamp(cell.y/170.0,0.0,1.0);
	float cover = smoothstep(0.05,0.2,lift)*(1.0-smoothstep(0.5,1.0,lift)*0.35);
	vec2 q = cell/vec2(30.0,11.0);
	return (puff(q,24.0)*0.8+puff(q*2.0+vec2(0.0,7.0),48.0)*0.2)*cover>0.62;
}

void sky() {
	float turn = atan(EYEDIR.x,EYEDIR.z)/TAU;
	vec2 cell = floor(vec2(turn*720.0,asin(clamp(EYEDIR.y,-1.0,1.0))/TAU*720.0));
	float lift = clamp(cell.y/170.0,0.0,1.0);
	float band = floor(lift*7.0)/7.0;
	// Pass through aqua so gold and teal never meet as gray.
	vec3 aqua = vec3(0.42,0.80,0.76);
	vec3 paint = band<0.29 ? mix(haze,aqua,band*3.5) : mix(aqua,vec3(0.04,0.46,0.66),(band-0.29)/0.71);
	// Few big clouds: cream, one shade tone underneath, a one-texel drawn rim.
	if (cloud(cell)) paint = cloud(cell-vec2(1.0,5.0)) ? vec3(0.99,0.91,0.72) : vec3(0.95,0.72,0.52);
	else if (cloud(cell+vec2(1.0,0.0)) || cloud(cell-vec2(1.0,0.0))
			|| cloud(cell+vec2(0.0,1.0)) || cloud(cell-vec2(0.0,1.0))) paint = vec3(0.16,0.27,0.38);
	COLOR = paint;
}
