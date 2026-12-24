shader_type spatial;
render_mode unshaded, cull_disabled;
#include "paint.gdshaderinc"

varying vec2 offset;
varying vec2 world;
varying flat vec4 style; // element, flags, radius
void vertex() {
	offset = VERTEX.xz;
	world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
	style = INSTANCE_CUSTOM;
}
void fragment() {
	int flags = int(style.y + 0.5);
	bool burning = (flags & 1) > 0;
	bool gas = (flags & 2) > 0;
	bool live = (flags & 4) > 0;
	bool outline = (flags & 8) > 0;
	float element = floor(style.x + 0.5);
	// Every pattern lives in world space, so linked puddles read as one body
	// and their overlapping fills agree with each other.
	float n = swirl(world * 0.13);
	float coast = texture(cloud, world * 0.21).r + 0.4 * texture(cloud, world * 0.63).r;
	float shore = (1.0 - length(offset)) * style.z - 0.34 * coast;
	// Fumes are ragged and drift, so the acid below shows through.
	if (gas && texture(cloud, world*0.17 + vec2(0.021,0.034)*clock).r < 0.5) discard;
	if (outline) {
		if (shore < 0.0) discard;
		ALBEDO = mix(vec3(0.14,0.16,0.24), paint(element,0.35,0.0), 0.3);
	} else {
		if (shore < 0.075) discard;
		float tile = gas || burning ? 14.0 : (element==2.0 ? 12.0 : 13.0);
		vec2 flow = world * 0.16 + vec2(0.018,-0.049)*clock + n*0.095;
		float detail = texture(atlas,mask_uv(tile,fract(flow))).r;
		float oil = n * 0.73 + detail * 0.27;
		float band = smoothstep(0.49, 0.51, oil);
		float glint = smoothstep(0.59, 0.62, oil) - smoothstep(0.64, 0.66, oil);
		float shade = 0.36 + band * 0.12 + 0.24 * n + glint * 0.19;
		if (burning) shade += 0.28 * smoothstep(0.51, 0.66, n);
		if (gas) shade -= 0.09;
		if (element==2.0) shade += 0.30 * smoothstep(0.46,0.81,detail);
		vec3 ink = paint(element, shade, 0.0);
		if (element==4.0) {
			// Ice holds still. Straight-edged cells and white fracture lines.
			vec2 a = abs(fract(world*0.31 + 0.22*texture(cloud, world*0.05).r) - 0.5);
			float seam = min(abs(a.x-a.y), 0.5-max(a.x,a.y));
			float crack = 1.0 - smoothstep(0.012, 0.03, seam);
			ink = paint(element, 0.52 + 0.18*step(a.y,a.x) + 0.3*crack, 0.0);
		}
		if (element==10.0) {
			// Dark skin over a bright centre tells molten cheese from grease.
			float skin = texture(cloud, world*0.19 + vec2(0.006,-0.004)*clock).r;
			ink = mix(ink, paint(9.0,0.25,0.0), 0.85*smoothstep(0.52,0.57,skin));
		}
		if (live) {
			// Two crossing contours of moving noise make branching current.
			vec2 jitter = vec2(floor(clock*18.0)*0.37, 0.0);
			float a = abs(texture(cloud, world*0.055 + jitter).r - 0.5);
			float b = abs(texture(cloud, world*0.083 - jitter.yx).r - 0.5);
			float wire = 1.0 - smoothstep(0.008, 0.03, min(a,b));
			ink = mix(ink * 0.85, paint(3.0, 0.60 + 0.30*wire, 0.0), max(wire, 0.12));
		}
		ALBEDO = ink;
	}
}
