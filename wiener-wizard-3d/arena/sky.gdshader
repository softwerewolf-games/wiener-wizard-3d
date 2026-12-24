shader_type sky;

// Painted backdrop: stepped desert-sky bands and slab clouds on a coarse grid.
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

void sky() {
	float turn = atan(EYEDIR.x,EYEDIR.z)/TAU;
	vec2 cell = floor(vec2(turn*720.0,asin(clamp(EYEDIR.y,-1.0,1.0))/TAU*720.0));
	float checker = mod(cell.x+cell.y,2.0)-0.5;
	float lift = clamp(cell.y/170.0,0.0,1.0);
	float band = clamp(floor(lift*9.0+checker*0.3+0.5)/9.0,0.0,1.0);
	// Pass through aqua so gold and teal never meet as gray.
	vec3 aqua = vec3(0.42,0.80,0.76);
	vec3 paint = band<0.25 ? mix(haze,aqua,band*4.0) : mix(aqua,vec3(0.04,0.46,0.66),(band-0.25)/0.75);
	vec2 q = cell/vec2(20.0,6.0);
	float cloud = puff(q,36.0)*0.62+puff(q*2.0+vec2(0.0,7.0),72.0)*0.38+checker*0.05;
	cloud *= smoothstep(0.03,0.16,lift)*(1.0-smoothstep(0.45,0.95,lift)*0.4);
	if (cloud>0.60) paint = mix(paint,vec3(0.98,0.88,0.68),0.85);
	else if (cloud>0.52) paint = mix(paint,vec3(0.93,0.62,0.43),0.6);
	COLOR = paint;
}
