shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "paint.gdshaderinc"

varying flat vec4 ink;
varying flat vec3 grain; // texels across, texels down, erosion

void vertex() {
	ink = INSTANCE_CUSTOM; // palette + half erosion, tile, opacity, intensity
	grain = vec3(texels(length(MODEL_MATRIX[0].xyz)), texels(length(MODEL_MATRIX[1].xyz)), fract(ink.x)*2.0);
	ink.x = floor(ink.x);
}

void fragment() {
	float threshold = bayer(FRAGCOORD.xy);
	vec2 uv = chunk(UV,grain.xy);
	float mask;
	if (ink.y>=48.0 && ink.y<64.0) {
		// Bolts are mustard. Spreading the mask a texel fattens the hairlines.
		vec2 count = grain.xy;
		vec2 fat = vec2(1.0/count.x,0.0);
		float core = mask_texel(ink.y,UV,count);
		float edge = max(mask_texel(ink.y,UV+fat,count),mask_texel(ink.y,UV-fat,count));
		mask = core>0.22 ? min(0.55+core*0.4,0.8) : (edge>0.3 ? 0.24 : 0.0);
	} else mask = mask_texel(ink.y,UV,grain.xy);
	float whole = 1.0;
	if (grain.z>0.0) {
		vec2 drift = fract(uv*0.85 + held(clock)*vec2(0.18,0.43));
		float noise = textureLod(atlas,mask_uv(14.0,drift),2.0).r;
		whole = step(grain.z,noise);
		// A burnt rim runs ahead of the erosion.
		mask += (1.0-step(grain.z+0.055,noise))*0.17*step(0.15,mask);
	}
	bool soft = ink.y>=8.5 && ink.y<14.5;
	float coverage = soft ? mask : step(0.11,mask);
	if (ink.y==9.0) coverage = pow(mask,2.8);
	if (ink.y>=11.0 && ink.y<15.0) coverage *= 1.0-smoothstep(0.24,0.49,length(uv-0.5));
	ALBEDO = paint(ink.x,mask*ink.w,0.0,threshold);
	ALPHA = fade_steps(coverage*ink.z,threshold)*whole;
}
