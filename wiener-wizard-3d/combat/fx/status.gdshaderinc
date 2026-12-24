// What clings to a body. Enemies and wizards share these layers, so a status
// looks the same on both. Bits match SpellFx.mask().
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
uniform float clock;

bool has(float mask, float bit) {
	return mod(floor(mask / bit), 2.0) > 0.5;
}

// Broad shapes read at a distance where fine grain only shimmers.
float grain(vec2 at) {
	return texture(cloud, at * 0.38).r;
}

vec4 over(vec4 under, vec3 tint, float cover) {
	cover = clamp(cover, 0.0, 1.0);
	float total = cover + under.a * (1.0 - cover);
	return vec4((tint * cover + under.rgb * under.a * (1.0 - cover)) / max(total, 0.001), total);
}

// p is the point on the body with its feet at zero. rim is 0 where the surface
// faces the camera and 1 at its outline.
vec4 coat(float mask, vec3 p, float rim, float seed) {
	vec4 c = vec4(0.0);
	float side = p.x + p.z * 0.8 + seed;
	if (has(mask, 4.0)) { // Greased: dark amber with sliding highlights.
		float swim = grain(vec2(side * 0.35, p.y * 0.3 + clock * 0.05));
		float band = 0.5 + 0.5 * sin(rim * 7.0 + p.y * 4.0 + swim * 9.0 - clock * 1.4);
		c = over(c, vec3(0.34, 0.15, 0.02), 0.62);
		c = over(c, mix(vec3(1.0, 0.62, 0.08), vec3(0.85, 0.35, 0.75), swim), smoothstep(0.72, 0.9, band) * 0.75);
		c = over(c, vec3(1.0, 0.95, 0.7), smoothstep(0.95, 0.99, band) * 0.9);
	}
	if (has(mask, 2.0)) { // Soaked: deep blue with streaks running down.
		float run = grain(vec2(side * 0.9, p.y * 0.22 + clock * 0.7));
		c = over(c, vec3(0.03, 0.27, 0.62), 0.5);
		c = over(c, vec3(0.55, 0.95, 1.0), smoothstep(0.6, 0.66, run) * 0.8);
		c = over(c, vec3(0.2, 0.85, 1.0), rim * rim * 0.7);
	}
	if (has(mask, 8.0)) { // Corroded: sickly green with rising blisters.
		float boil = grain(vec2(side * 0.7, p.y * 0.7 - clock * 0.3));
		c = over(c, vec3(0.28, 0.46, 0.04), 0.5);
		c = over(c, vec3(0.75, 1.0, 0.12), smoothstep(0.58, 0.63, boil) * 0.9);
	}
	if (has(mask, 32.0)) { // Sticky: pink gum climbing from the feet.
		float edge = 0.95 + 0.17 * sin(side * 5.0) + 0.1 * sin(side * 11.0 + clock * 2.0);
		c = over(c, vec3(1.0, 0.27, 0.56), smoothstep(edge + 0.03, edge - 0.03, p.y) * 0.9);
		c = over(c, vec3(1.0, 0.75, 0.85), smoothstep(0.07, 0.03, abs(p.y - edge + 0.1)) * 0.9);
	}
	if (has(mask, 64.0)) { // Frost on the feet of whoever stands on ice.
		float rime = grain(p.xz * 0.6 + p.y);
		c = over(c, vec3(0.8, 0.97, 1.0), smoothstep(0.3, 0.75, rime + 0.5 - p.y) * 0.8);
	}
	if (has(mask, 1.0)) { // Burning: charred, with flame licking upward.
		float lick = grain(vec2(side * 0.55, p.y * 0.4 - clock * 1.5)) + 0.32 - p.y * 0.2;
		c = over(c, vec3(0.32, 0.04, 0.02), 0.5);
		c = over(c, vec3(1.0, 0.22, 0.02), smoothstep(0.52, 0.58, lick) * 0.95);
		c = over(c, vec3(1.0, 0.75, 0.1), smoothstep(0.66, 0.71, lick));
		c = over(c, vec3(1.0, 0.45, 0.05), rim * rim * 0.8);
	}
	if (has(mask, 16.0)) { // Shocked: a violet flicker with jumping arcs.
		float beat = floor(clock * 14.0);
		float vein = abs(grain(vec2(side * 0.6 + beat * 0.37, p.y * 0.6 + beat * 0.61)) - 0.5);
		c = over(c, vec3(0.45, 0.12, 0.95), 0.25 + 0.2 * mod(beat, 2.0));
		c = over(c, vec3(1.0, 0.85, 0.15), 1.0 - smoothstep(0.03, 0.05, vein));
		c = over(c, vec3(1.0, 1.0, 0.85), 1.0 - smoothstep(0.01, 0.022, vein));
	}
	return c;
}
