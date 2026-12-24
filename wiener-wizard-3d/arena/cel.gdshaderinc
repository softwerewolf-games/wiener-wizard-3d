// Two flat tones: lit, or ambient only. Shadow edges keep a narrow ramp so
// they do not crawl.
void light() {
	float lit = step(0.1,dot(NORMAL,LIGHT))*smoothstep(0.2,0.8,ATTENUATION);
	DIFFUSE_LIGHT += lit*0.85*LIGHT_COLOR/PI;
}
