// Three flat tones: full sun, glancing sun and ambient only. Edges keep a
// narrow ramp so they do not crawl.
void light() {
	float facing = dot(NORMAL,LIGHT);
	float w = clamp(fwidth(facing),0.01,0.2);
	float lit = 0.68*smoothstep(0.08-w,0.08+w,facing)+0.32*smoothstep(0.40-w,0.40+w,facing);
	DIFFUSE_LIGHT += lit*smoothstep(0.2,0.8,ATTENUATION)*0.85*LIGHT_COLOR/PI;
}

// Undersides sit in shade even where the sun is blocked.
float skylight(float up) {
	return 0.80+0.20*up;
}
