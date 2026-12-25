shader_type spatial;
render_mode unshaded, cull_disabled;
#include "paint.gdshaderinc"
#include "blots.gdshaderinc"

varying vec2 world;
varying flat vec2 centre;
varying flat vec4 style; // element, flags, radius
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
	centre = MODEL_MATRIX[3].xz;
	style = INSTANCE_CUSTOM;
}
// A charred bed with coals glowing through. Heat rolls across the whole pool.
vec3 embers(vec2 at, float t, float threshold) {
	float coal = textureLod(cloud, at*0.13, 1.0).r - 0.5;
	float heat = textureLod(cloud, at*0.05 + t*vec2(0.021,-0.017), 1.0).r - 0.5;
	// Cracks between the coals stay lit after their faces have gone dark.
	float crack = abs(textureLod(cloud, at*0.09 + 0.37, 1.0).r - 0.5);
	if (crack < 0.012 + 0.06*max(heat+0.1,0.0)) return paint(0.0, 0.6, 0.0, 0.5);
	float glow = 0.27 + 0.9*heat + 0.8*coal;
	if (glow < 0.2) return paint(9.0, 0.2, 0.0, 0.5);
	return paint(0.0, min(glow,0.4), 0.0, threshold);
}
void fragment() {
	int flags = int(style.y + 0.5);
	bool burning = (flags & 1) > 0;
	bool gas = (flags & 2) > 0;
	bool live = (flags & 4) > 0;
	bool outline = (flags & 8) > 0;
	float element = floor(style.x + 0.5);
	float t = held(clock);
	float threshold = bayer(FRAGCOORD.xy);
	// Every pattern lives in world space, so linked puddles read as one body
	// and their overlapping fills agree with each other. Texels line up with
	// the paving underneath.
	vec2 dx = dFdx(world);
	vec2 dy = dFdy(world);
	vec2 at = texel_snap(world*GROUND_TEXELS,fwidth(world*GROUND_TEXELS))/GROUND_TEXELS;
	float coast = textureGrad(cloud,at*0.21,dx*0.21,dy*0.21).r + 0.4*textureGrad(cloud,at*0.63,dx*0.63,dy*0.63).r;
	float shore = style.z - distance(at,centre) - 0.34*coast;
	// Fumes are ragged and drift, so the acid below shows through.
	if (gas && textureGrad(cloud,at*0.17 + vec2(0.021,0.034)*t,dx*0.17,dy*0.17).r < 0.5) discard;
	if (shore < (outline ? 0.0 : 0.125)) discard;
	if (outline) {
		ALBEDO = mix(vec3(0.14,0.16,0.24), paint(element,0.4,0.0,0.5), 0.3);
	} else {
		// Big slow shapes in a few tones. Fine filaments only shimmer at this size.
		float n = textureLod(cloud,at*0.075 + t*vec2(0.013,0.027),2.0).r*0.65
			+ textureLod(cloud,at*0.13 + t*vec2(-0.025,0.016),2.0).r*0.35;
		float glint = step(0.56,n)*step(n,0.585);
		float shade = 0.40 + 0.2*step(0.5,n) + 0.2*glint;
		if (burning) shade += 0.2*step(0.54,n);
		if (gas) shade -= 0.09;
		// A lighter lip just inside the outline.
		shade += 0.2*step(shore,0.25);
		if (element==2.0) {
			// Caustic net: the contour of slow noise.
			float net = textureLod(cloud,at*0.085 - t*vec2(0.009,0.015),1.0).r;
			shade += 0.2*step(abs(net-0.5),0.017);
		}
		vec3 ink = paint(element, shade, 0.0, threshold);
		if (element==0.0) ink = embers(at, t, threshold);
		if (element==2.0) ink = bloodied(ink, at, threshold);
		if (element==11.0) ink = gore(at); // Matches the coat in gore.gdshader.
		if (element==4.0) {
			// Ice holds still. Straight-edged cells and white fracture lines.
			vec2 a = abs(fract(at*0.31 + 0.22*textureLod(cloud, at*0.05, 0.0).r) - 0.5);
			float seam = min(abs(a.x-a.y), 0.5-max(a.x,a.y));
			ink = paint(element, 0.6 + 0.2*step(a.y,a.x) + 0.3*step(seam,0.022), 0.0, 0.5);
		}
		if (element==10.0) {
			// Dark skin over a bright centre tells molten cheese from grease.
			float skin = textureGrad(cloud,at*0.19 + vec2(0.006,-0.004)*t,dx*0.19,dy*0.19).r;
			if (skin>0.545) ink = paint(9.0,0.2,0.0,0.5);
		}
		if (live) {
			// Two crossing contours of moving noise make branching current.
			vec2 jitter = vec2(floor(clock*FX_RATE)*0.37, 0.0);
			float a = abs(textureLod(cloud, at*0.04 + jitter, 0.0).r - 0.5);
			float b = abs(textureLod(cloud, at*0.06 - jitter.yx, 0.0).r - 0.5);
			ink = min(a,b)<0.026 ? paint(3.0,0.8,0.0,0.5) : ink*0.8;
		}
		ALBEDO = ink;
	}
}
