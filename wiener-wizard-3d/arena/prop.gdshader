shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;

// Vertex-painted props share one pixel grain and the coarse vertex grid of
// an old console.
uniform sampler2DArray tiles : source_color, filter_nearest_mipmap, repeat_enable;
uniform vec2 snap = vec2(480.0,270.0);
varying vec3 model;
varying vec3 facing;

void vertex() {
	model = VERTEX;
	facing = NORMAL;
	vec4 clip = PROJECTION_MATRIX*(MODELVIEW_MATRIX*vec4(VERTEX,1.0));
	if (clip.w>0.5) clip.xy = round(clip.xy/clip.w*snap)/snap*clip.w;
	POSITION = clip;
}

void fragment() {
	vec3 n = abs(facing);
	vec2 uv = n.y>max(n.x,n.z) ? model.xz : (n.x>n.z ? model.zy : model.xy);
	ALBEDO = COLOR.rgb*texture(tiles,vec3(uv/8.0,4.0)).rgb;
}
