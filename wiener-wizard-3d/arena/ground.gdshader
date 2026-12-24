shader_type spatial;
render_mode specular_disabled;
stencil_mode write, compare_always, 1; // Marks the pixel for ink.gdshader.
#include "cel.gdshaderinc"
#include "steady.gdshaderinc"

// The flat fairground floor, painted per texel from a few shapes.
uniform sampler2DArray tiles : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 meadow = vec3(0.55,0.62,0.22);
uniform vec4 stands[6]; // x, z, spread
uniform vec3 grass[6];
uniform vec4 paths[8]; // from xz, to xz
uniform vec2 ring; // radius, half width
uniform float plaza;
uniform vec3 ink = vec3(0.20,0.11,0.20);
varying vec2 ground;

void vertex() {
	ground = VERTEX.xz;
}

float path_distance(vec2 p, vec4 path) {
	vec2 along = path.zw-path.xy;
	return length(p-path.xy-along*clamp(dot(p-path.xy,along)/dot(along,along),0.0,1.0));
}

vec3 tile(vec2 uv, float layer) {
	vec2 texel = uv*64.0;
	return textureGrad(tiles,vec3(texel_snap(texel,fwidth(texel))/64.0,layer),dFdx(uv),dFdy(uv)).rgb;
}

// Flat shapes with a drawn line where two surfaces meet.
void fragment() {
	vec2 p = texel_snap(ground*8.0,fwidth(ground*8.0))/8.0;
	float w = max(length(dFdx(ground)),length(dFdy(ground)));
	vec2 uv = ground/8.0;
	float r = length(p);
	float track = abs(r-ring.x)-ring.y;
	for (int i=0; i<8; i++) track = min(track,path_distance(p,paths[i])-6.0);
	// Hand-cut edges instead of ruler-straight ones.
	track += 0.45*sin(p.x*0.7+sin(p.y*0.4))+0.35*sin(p.y*0.9);
	vec3 tint = meadow;
	float wobble = 5.0*sin(p.x*0.11+2.0*sin(p.y*0.07))+4.0*sin(p.y*0.13);
	for (int i=0; i<6; i++) {
		// Three steps from the meadow to each stand's own grass.
		float near = 1.0-smoothstep(stands[i].z*0.55,stands[i].z,distance(p,stands[i].xy)+wobble);
		tint = mix(tint,grass[i],soft_floor(near*3.0+0.5,w*0.2)/3.0);
	}
	float patches = sin(p.x*0.083+sin(p.y*0.047)*2.0)+sin(p.y*0.071+sin(p.x*0.031)*2.4);
	vec3 paint = tint*tile(uv,0.0)*mix(1.16,1.03,cover(patches-0.75,w*0.15));
	paint = mix(paint,ink*1.9,cover(track,w));
	paint = mix(paint,tile(uv,1.0),cover(track+0.35,w));
	paint = mix(paint,ink,cover(r-plaza,w));
	paint = mix(paint,tile(uv,3.0),cover(r-plaza+0.5,w));
	ALBEDO = paint;
}
