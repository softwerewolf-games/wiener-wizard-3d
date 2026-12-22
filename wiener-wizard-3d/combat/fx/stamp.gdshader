shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "paint.gdshaderinc"

varying vec4 ink;
varying vec2 sheet_uv;
varying float dissolve;

void vertex() {
	ink = INSTANCE_CUSTOM; // palette + half erosion, tile, opacity, intensity
	dissolve = fract(ink.x)*2.0;
	ink.x = floor(ink.x);
	sheet_uv = mask_uv(ink.y,UV);
}

void fragment() {
	float mask = texture(atlas,sheet_uv).r;
	float edge = 1.0;
	if (dissolve>0.0) {
		vec2 drift = fract(UV*0.85 + clock*vec2(0.18,0.43));
		float noise = texture(atlas,mask_uv(14.0,drift)).r;
		edge = smoothstep(dissolve-0.055,dissolve+0.055,noise);
		mask += (1.0-edge)*0.17*step(0.15,mask);
	}
	ALBEDO = paint(ink.x,mask*ink.w,0.0);
	bool soft = ink.y>=8.5 && ink.y<14.5;
	float coverage = soft ? mask : smoothstep(0.035,0.19,mask);
	if (ink.y==9.0) coverage = pow(mask,2.8);
	if (ink.y>=11.0 && ink.y<15.0) coverage *= 1.0-smoothstep(0.24,0.49,length(UV-0.5));
	ALPHA = clamp(coverage*ink.z*edge,0.0,1.0);
}
