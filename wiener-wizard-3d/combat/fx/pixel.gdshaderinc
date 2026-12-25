// Shared rules that keep effects in the same chunky picture as the arena:
// texels of one world size, flat tones with ordered dither, stepped fades.
#include "res://arena/steady.gdshaderinc"

const float GROUND_TEXELS = 8.0; // per metre, as painted in arena/tiles.gd
const float SPRITE_TEXELS = 18.0; // finer, because sprites carry the silhouettes
const float FX_RATE = 12.0; // drawn frames a second for anything that swims

// Threshold in 0..1 from a 4x4 Bayer matrix. The world renders below window
// resolution, so FRAGCOORD already counts chunky pixels.
float bayer(vec2 at) {
	ivec2 p = ivec2(at) & ivec2(3);
	int q = p.x ^ p.y;
	int rank = ((q & 1) << 3) | ((p.y & 1) << 2) | (q & 2) | ((p.y & 2) >> 1);
	return (float(rank) + 0.5) / 16.0;
}

// Quantize to steps. Only the middle of each riser dithers, so tones stay flat.
float tones(float v, float steps, float threshold) {
	return clamp(floor(v * steps + 0.5 + (threshold - 0.5) * 0.4) / steps, 0.0, 1.0);
}

// Fades use the full pattern over a few blend levels.
float fade_steps(float alpha, float threshold) {
	return clamp(floor(alpha * 3.0 + threshold) / 3.0, 0.0, 1.0);
}

// Power-of-two texel count for a sprite edge this many metres long.
float texels(float metres) {
	return exp2(clamp(floor(log2(max(metres, 0.01) * SPRITE_TEXELS) + 0.5), 4.0, 7.0));
}

vec2 chunk(vec2 uv, vec2 count) {
	return (floor(clamp(uv, 0.0, 0.9999) * count) + 0.5) / count;
}

float held(float time) {
	return floor(time * FX_RATE) / FX_RATE;
}
