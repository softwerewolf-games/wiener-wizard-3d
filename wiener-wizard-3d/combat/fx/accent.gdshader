shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
#include "paint.gdshaderinc"

// Shape indices follow kit.gd. UV masks stay crisp at every resolution.
varying flat vec4 style;
varying flat vec2 grain;
void vertex() {
	style = INSTANCE_CUSTOM; // element, shape, normalized age, seed
	grain = vec2(texels(length(MODEL_MATRIX[0].xyz)),texels(length(MODEL_MATRIX[1].xyz)));
}
void fragment() {
	float threshold = bayer(FRAGCOORD.xy);
	vec2 uv = chunk(UV,grain);
	vec2 p = uv * 2.0 - 1.0;
	float r = length(p);
	float t = style.z;
	int shape = int(style.y + 0.5);
	float mask = 1.0 - r;
	float value = mask;
	float hot = 0.0;
	if (shape == 0) { // pepper flame
		float n = swirl(uv * vec2(0.38, 0.56) + style.w);
		p.x += (n - 0.5) * (1.0 - p.y) * 0.76;
		p.x *= 1.6 - 0.75 * p.y;
		mask = 0.88 - length(p) + (n - 0.52) * 0.84 - 0.45 * t;
		value = 0.15 + mask + p.y * 0.27;
		hot = smoothstep(0.52, 0.6, mask);
	} else if (shape == 1 || shape == 2) { // droplets and hollow gas bubbles
		if (shape == 1) mask = 0.92 - length(vec2(p.x * (1.25-p.y*0.57), p.y));
		value = 0.24 + 0.52 * mask + 0.27 * p.y;
		hot = 1.0 - smoothstep(0.13, 0.2, length(p + vec2(0.25,0.31)));
		if (shape == 2) mask = min(mask, max(r - 0.68, hot - 0.5));
	} else if (shape == 3 || shape == 5) { // star and impact flash
		vec2 a = abs(p);
		mask = 1.0 - a.x - a.y - 7.0 * a.x * a.y;
		if (shape == 5) mask = max(mask, 0.44 - r);
		value = 0.44 + mask;
		hot = smoothstep(0.17, 0.28, mask);
	} else if (shape == 4) { // split facets
		mask = 1.0 - abs(p.x) - abs(p.y);
		value = 0.27 + 0.34 * step(0.0, p.x) + 0.24 * step(0.0, p.y);
		hot = 1.0 - smoothstep(0.04, 0.11, mask);
	} else if (shape == 7) { // diffuse glow
		mask = pow(max(0.0, 1.0-r), 2.5);
		value = 0.13 + mask*0.83;
	} else if (shape == 8) { // velocity-aligned spark
		mask = 1.0-abs(p.y)-abs(p.x)*(1.0+0.6*p.y);
		value = 0.32+0.55*mask;
		hot = smoothstep(0.2,0.7,mask);
	} else { // broken shock ring
		float n = swirl(p * 0.75 + style.w);
		mask = min(1.0-r, r - 0.84 - 0.12*t) + (n - 0.65)*0.07;
		mask = min(mask, n + 0.4 - t);
		value = 0.37 + 0.46 * n;
		hot = step(0.96, r);
	}
	ALBEDO = hot > 0.5 ? paint(style.x,0.85,1.0,0.5) : paint(style.x,value,0.0,threshold);
	ALPHA = fade_steps((shape == 7 ? mask : step(0.0,mask)) * (1.0 - t*t), threshold);
}
