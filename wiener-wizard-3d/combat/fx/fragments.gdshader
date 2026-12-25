shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;
#include "paint.gdshaderinc"
varying vec2 corner;
varying flat vec4 pigment; // element, intensity, tile, texels

void vertex() {
	// Each quad stores travel in XZ and apex height in Y.
	float u = min(1.0,INSTANCE_CUSTOM.z / UV2.x);
	bool star = UV2.y < 0.0;
	float tile = star ? 7.0 : INSTANCE_CUSTOM.y;
	float size = abs(UV2.y)*(1.0-u*u);
	vec3 offset = VERTEX*u*(2.0-u);
	offset.y = VERTEX.y*4.0*u*(1.0-u)-0.66*u;
	vec3 velocity = VERTEX*(2.0-2.0*u);
	velocity.y = VERTEX.y*(4.0-8.0*u)-0.66;
	vec2 motion = (mat3(MODELVIEW_MATRIX)*velocity).xy;
	vec2 axis = normalize(motion+vec2(0.0001));
	vec2 extent = vec2(0.75,1.33);
	if (tile==6.0) extent = vec2(0.52,2.41);
	if (tile==3.0) extent = vec2(1.0);
	if (star) {
		float a = atan(VERTEX.z,VERTEX.x)+5.0*INSTANCE_CUSTOM.z;
		axis = vec2(sin(a),cos(a));
		extent = vec2(1.37);
	}
	vec2 quad = (UV-0.5)*extent*size*INSTANCE_CUSTOM.w;
	VERTEX = (MODELVIEW_MATRIX*vec4(offset,1.0)).xyz;
	VERTEX.xy += vec2(axis.y,-axis.x)*quad.x-axis*quad.y;
	corner = UV;
	float metres = max(extent.x,extent.y)*abs(UV2.y)*INSTANCE_CUSTOM.w;
	pigment = vec4(INSTANCE_CUSTOM.x,star ? 1.0 : 1.35,tile,texels(metres));
}

void fragment() {
	float m = mask_texel(pigment.z,corner,vec2(pigment.w));
	ALBEDO = paint(pigment.x,m*pigment.y,0.0,0.5);
	ALPHA = step(0.11,m);
}
