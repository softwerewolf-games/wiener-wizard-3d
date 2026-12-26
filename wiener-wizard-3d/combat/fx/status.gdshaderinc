// What clings to a body. Enemies and wizards share these layers, so a status
// looks the same on both. Bits match SpellFx.mask().
#include "pixel.gdshaderinc"
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
uniform float clock;

bool has(float mask, float bit) {
	return mod(floor(mask / bit), 2.0) > 0.5;
}

// Broad shapes read at a distance where fine grain only shimmers.
float grain(vec2 at) {
	return textureLod(cloud, at * 0.38, 0.0).r;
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
	// Paint in blocks, one flat rim tone per facet, at the pace of the spells.
	p = (floor(p * SPRITE_TEXELS + 0.37) + 0.5) / SPRITE_TEXELS;
	rim = floor(rim * 3.0 + 0.5) / 3.0;
	float now = held(clock);
	float side = p.x + p.z * 0.8 + seed;
	if (has(mask, 4.0)) { // Greased: dark amber with sliding highlights.
		float swim = grain(vec2(side * 0.35, p.y * 0.3 + now * 0.05));
		float band = 0.5 + 0.5 * sin(rim * 7.0 + p.y * 4.0 + swim * 9.0 - now * 1.4);
		c = over(c, vec3(0.34, 0.15, 0.02), 0.62);
		c = over(c, mix(vec3(1.0, 0.62, 0.08), vec3(0.85, 0.35, 0.75), swim), step(0.81, band) * 0.75);
		c = over(c, vec3(1.0, 0.95, 0.7), step(0.97, band) * 0.9);
	}
	if (has(mask, 2.0)) { // Soaked: deep blue with streaks running down.
		float run = grain(vec2(side * 0.9, p.y * 0.22 + now * 0.7));
		c = over(c, vec3(0.03, 0.27, 0.62), 0.5);
		c = over(c, vec3(0.55, 0.95, 1.0), step(0.63, run) * 0.8);
		c = over(c, vec3(0.2, 0.85, 1.0), rim * rim * 0.7);
	}
	if (has(mask, 8.0)) { // Corroded: sickly green with rising blisters.
		float boil = grain(vec2(side * 0.7, p.y * 0.7 - now * 0.3));
		c = over(c, vec3(0.25, 0.36, 0.12), 0.5);
		c = over(c, vec3(0.62, 0.72, 0.27), step(0.605, boil) * 0.9);
	}
	if (has(mask, 32.0)) { // Sticky: pink gum climbing from the feet.
		float edge = 0.95 + 0.17 * sin(side * 5.0) + 0.1 * sin(side * 11.0 + now * 2.0);
		c = over(c, vec3(1.0, 0.27, 0.56), step(p.y, edge) * 0.9);
		c = over(c, vec3(1.0, 0.75, 0.85), step(abs(p.y - edge + 0.1), 0.05) * 0.9);
	}
	if (has(mask, 64.0)) { // Frost on the feet of whoever stands on ice.
		float rime = grain(p.xz * 0.6 + p.y);
		c = over(c, vec3(0.8, 0.97, 1.0), smoothstep(0.3, 0.75, rime + 0.5 - p.y) * 0.8);
	}
	if (has(mask, 1.0)) { // Burning: charred, with flame licking upward.
		float lick = grain(vec2(side * 0.55, p.y * 0.4 - now * 1.5)) + 0.32 - p.y * 0.2;
		c = over(c, vec3(0.32, 0.04, 0.02), 0.5);
		c = over(c, vec3(1.0, 0.22, 0.02), step(0.55, lick) * 0.95);
		c = over(c, vec3(1.0, 0.75, 0.1), step(0.685, lick));
		c = over(c, vec3(1.0, 0.45, 0.05), rim * rim * 0.8);
	}
	if (has(mask, 16.0)) { // Shocked: smeared with mustard, live currents jumping through it.
		float beat = floor(now * FX_RATE + 0.5);
		float vein = abs(grain(vec2(side * 0.6 + beat * 0.37, p.y * 0.6 + beat * 0.61)) - 0.5);
		c = over(c, vec3(0.80, 0.50, 0.03), 0.38 + 0.2 * mod(beat, 2.0));
		c = over(c, vec3(1.0, 0.84, 0.14), step(vein, 0.058));
		c = over(c, vec3(1.0, 0.97, 0.66), step(vein, 0.016));
	}
	return c;
}
