#include "pixel.gdshaderinc"

// The atlas contains two padded rows per element, stored as display colors.
uniform sampler2D ramps : repeat_disable, filter_nearest;
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
uniform sampler2D atlas : repeat_disable, filter_nearest_mipmap;
uniform float clock;
const float TONES = 5.0;

// vfxgen.game lays out two rows of static tiles followed by 128 px frames.
// Tiles start on multiples of their size, so mip levels never mix neighbours.
float mask_side(float cell) {
	return cell >= 16.0 ? 128.0 : 256.0;
}

vec2 mask_uv(float cell, vec2 uv) {
	bool small = cell >= 16.0;
	float columns = small ? 16.0 : 8.0;
	float side = mask_side(cell);
	float index = small ? cell - 16.0 : cell;
	vec2 origin = vec2(mod(index,columns),floor(index/columns)) * side;
	if (small) origin.y += 512.0;
	return (origin + side*clamp(uv,0.0,0.9999)) / vec2(textureSize(atlas,0));
}

// One averaged texel of a tile drawn count texels wide.
float mask_texel(float cell, vec2 uv, vec2 count) {
	float lod = max(0.0, log2(mask_side(cell) / max(count.x,count.y)));
	float m = textureLod(atlas, mask_uv(cell,chunk(uv,count)), lod).r;
	// Averaging thins out narrow shapes. Give small sprites their light back.
	return min(1.0, m * (1.0 + 0.17*max(0.0,lod-1.0)));
}

vec3 paint(float element, float value, float highlight, float threshold) {
	float row = (element * 2.0 + highlight + 0.5) * 4.0;
	vec3 c = textureLod(ramps, vec2(tones(value,TONES,threshold), row / float(textureSize(ramps, 0).y)), 0.0).rgb;
	return OUTPUT_IS_SRGB ? c : pow(c, vec3(2.2));
}

// Still, dark blood. Painted from world position alone, so every pool that
// overlaps another agrees with it and no seam shows.
vec3 gore(vec2 world) {
	float clot = textureLod(cloud, world * 0.045, 1.0).r;
	return paint(11.0, clot > 0.56 ? 0.2 : 0.4, 0.0, 0.5);
}

float swirl(vec2 uv) {
	float t = held(clock);
	return 0.65 * textureLod(cloud, uv + t * vec2(0.17, 0.36), 0.0).r
		+ 0.35 * textureLod(cloud, uv * 1.8 + t * vec2(-0.34, 0.21), 0.0).r;
}
