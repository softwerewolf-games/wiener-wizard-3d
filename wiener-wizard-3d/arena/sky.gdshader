shader_type sky;

// Painted backdrop: flat desert-sky bands and outlined clouds on a coarse grid.
uniform vec3 haze : source_color = vec3(0.89,0.71,0.49);
uniform vec3 tint = vec3(1.0);
uniform vec2 sun = vec2(-76.0,86.0); // in cells, two to a degree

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

float hash(vec2 p) {
	return fract(sin(dot(p,vec2(12.7,78.2)))*437.5);
}

// Skyline heights in cells. The waves fit the horizon a whole number of times.
float ridge(float x, float seed) {
	float a = x/720.0*TAU;
	float h = 4.0+3.0*sin(a*5.0+seed)+2.0*sin(a*11.0+seed*2.3);
	// Flat-topped mesas between the hills.
	float mesa = smoothstep(0.55,0.62,sin(a*7.0+seed*1.7))*(6.0+2.0*sin(a*3.0+seed));
	return floor(h+mesa+hash(vec2(x,seed))*0.8);
}

vec3 paint(vec2 cell) {
	cell.x = mod(cell.x+360.0,720.0)-360.0; // A sample past the wrap reads the far side's cell.
	if (cell.y<0.0) return haze; // Between the park's edge and the hills, from high up.
	// The hills sink into that haze in checked steps, so no line marks the horizon.
	float mist = clamp(floor((cell.y+2.0*mod(cell.x+cell.y,2.0))*0.5)/6.0,0.0,1.0);
	float back = ridge(cell.x,1.0)+5.0;
	float front = ridge(cell.x,4.2);
	if (cell.y<front) return mix(haze,mix(haze,vec3(0.74,0.47,0.42),0.50)*(cell.y>front-2.0 ? 1.10 : 1.0),mist);
	if (cell.y<back) {
		// Layers of rock, two cells deep.
		float strata = step(0.5,fract(cell.y*0.25+hash(vec2(floor(cell.x*0.2),3.0))*0.2));
		return mix(haze,vec3(0.72,0.50,0.52),(0.28+0.08*strata)*mist);
	}
	float lift = clamp(cell.y/170.0,0.0,1.0);
	float band = floor(lift*7.0)/7.0;
	if (cloud(cell)) return cloud(cell-vec2(1.0,5.0)) ? vec3(0.99,0.91,0.72) : vec3(0.95,0.72,0.52);
	if (cloud(cell+vec2(1.0,0.0)) || cloud(cell-vec2(1.0,0.0))
			|| cloud(cell+vec2(0.0,1.0)) || cloud(cell-vec2(0.0,1.0))) return vec3(0.16,0.27,0.38);
	// The sun, on the bearing the park is lit from, with a stepped glow.
	vec2 ray = cell-sun;
	ray.x *= cos(sun.y/720.0*TAU);
	float far = length(ray);
	if (far<9.0) return far<7.5 ? vec3(1.0,0.95,0.74) : vec3(1.0,0.82,0.46);
	float glow = 0.30*step(far,15.0)+0.16*step(far,24.0)+0.10*step(far+2.0*mod(cell.x+cell.y,2.0),36.0);
	// Pass through aqua so gold and teal never meet as gray.
	vec3 aqua = vec3(0.42,0.80,0.76);
	// Neighbouring bands meet in a row of checks.
	float next = floor((cell.y+2.0*mod(cell.x+cell.y,2.0))/170.0*7.0)/7.0;
	band = clamp(next,0.0,1.0);
	vec3 air = band<0.29 ? mix(haze,aqua,band*3.5) : mix(aqua,vec3(0.04,0.46,0.66),(band-0.29)/0.71);
	return mix(air,vec3(1.0,0.90,0.62),glow);
}

void sky() {
	vec2 at = vec2(atan(EYEDIR.x,EYEDIR.z),asin(clamp(EYEDIR.y,-1.0,1.0)))/TAU*720.0;
	// Four samples a pixel, so cell edges do not crawl.
	vec2 dx = dFdx(at);
	vec2 dy = dFdy(at);
	// The bearing jumps by a turn behind the park. Without this a seam shows there.
	dx.x -= 720.0*round(dx.x/720.0);
	dy.x -= 720.0*round(dy.x/720.0);
	vec3 sum = vec3(0.0);
	for (int i=0; i<4; i++) {
		vec2 spot = vec2(float(i)*0.25-0.375,float((i*2+i/2)%4)*0.25-0.375);
		sum += paint(floor(at+dx*spot.x+dy*spot.y));
	}
	COLOR = sum*0.25*tint;
}
