// Two flat tones: lit, or ambient only. Shadow edges are cut hard as well.
void light() {
	float lit = step(0.1,dot(NORMAL,LIGHT))*step(0.5,ATTENUATION);
	DIFFUSE_LIGHT += lit*0.85*LIGHT_COLOR/PI;
}
