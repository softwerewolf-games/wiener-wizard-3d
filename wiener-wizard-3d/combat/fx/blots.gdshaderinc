// Blood clouding standing water, after mobile's ADR 0021. Include this in
// anything that draws water and hand the material to gore.gd. Only the water's
// own pixels take the tint, so a cloud stops at the shoreline.
uniform vec4 blots[32]; // x, z, size, birth
uniform int blot_count = 0; // Live ones, packed at the front.
const float BLOT_LIFE = 8.0;

vec3 bloodied(vec3 ink, vec2 at, float threshold) {
	if (blot_count == 0) return ink;
	float t = held(clock);
	float level = textureLod(cloud, at*0.09 + t*vec2(0.012,0.019), 1.0).r*4.0 - 2.0;
	float tint = 0.0;
	for (int i = 0; i < blot_count; i++) {
		float age = (t - blots[i].w) / BLOT_LIFE;
		if (age >= 1.0) continue;
		age = max(age, 0.0);
		float spread = blots[i].z * (1.0 + 2.4*sqrt(age));
		float core = clamp(1.0 + level*0.24 - distance(at,blots[i].xy)/spread, 0.0, 1.0);
		float cover = min(1.0, min(1.0,age*12.0) * (1.0-age) * 1.7 * sqrt(core));
		tint += cover*(1.0-tint);
	}
	if (tint < 0.02) return ink;
	tint *= 0.45 + 0.55*clamp((level+0.3)*1.7, 0.0, 1.0);
	tint = min(0.95, floor(tint*5.0 + threshold) / 5.0);
	// Its own red. Blue has to leave faster than red arrives, or it turns pink.
	vec3 red = vec3(0.49,0.035,0.085);
	if (!OUTPUT_IS_SRGB) red = pow(red, vec3(2.2));
	return mix(ink, red, vec3(tint, sqrt(tint), sqrt(tint)));
}
