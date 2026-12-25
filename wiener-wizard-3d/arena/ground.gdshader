shader_type spatial;
render_mode specular_disabled;
stencil_mode write, compare_always, 1; // Marks the pixel for ink.gdshader.
#include "cel.gdshaderinc"
#include "tiles.gdshaderinc"

// The flat fairground floor, painted per texel from a few shapes.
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

// Flat shapes with a drawn edge where two surfaces meet.
void fragment() {
	vec2 p = texel_snap(ground*16.0,fwidth(ground*16.0))/16.0;
	float w = max(length(dFdx(ground)),length(dFdy(ground)));
	float close = 1.0-smoothstep(0.03,0.16,w); // Texel noise only where texels show.
	vec2 uv = ground/8.0;
	float r = length(p);
	float speck = (hash(floor(ground*16.0))-0.5)*close;
	float track = abs(r-ring.x)-ring.y;
	float rut = abs(abs(r-ring.x)-3.4)-0.45;
	for (int i=0; i<8; i++) {
		float d = path_distance(p,paths[i]);
		track = min(track,d-6.0);
		rut = min(rut,abs(d-1.5)-0.32);
	}
	// Hand-cut edges instead of ruler-straight ones.
	track += 0.45*sin(p.x*0.7+sin(p.y*0.4))+0.35*sin(p.y*0.9);
	vec3 tint = meadow;
	float wobble = 5.0*sin(p.x*0.11+2.0*sin(p.y*0.07))+4.0*sin(p.y*0.13);
	for (int i=0; i<6; i++) {
		// Steps from the meadow to each stand's own grass, ragged up close.
		float near = 1.0-smoothstep(stands[i].z*0.55,stands[i].z,distance(p,stands[i].xy)+wobble+speck*5.0);
		tint = mix(tint,grass[i],soft_floor(near*5.0+0.5,w*0.3)/5.0);
	}
	float patches = sin(p.x*0.083+sin(p.y*0.047)*2.0)+sin(p.y*0.071+sin(p.x*0.031)*2.4);
	float mown = cover(patches-0.75+speck*0.5,w*0.15);
	float wild = cover(0.5-sin(p.x*0.19+sin(p.y*0.11)*2.0)*sin(p.y*0.17+1.0)-speck*0.4,w*0.3);
	vec3 paint = tinted(mix(tile(uv,0.0),tile(uv*0.93,6.0),wild),tint*mix(1.22,1.08,mown));
	// Turf thins out over worn earth, then dirt, then gravel in the ruts.
	float edge = track+speck*0.55;
	paint = mix(paint,paint*0.72,cover(edge-0.5,w));
	paint = mix(paint,vec3(0.40,0.24,0.18),cover(edge,w));
	vec3 earth = tile(uv,1.0).rgb;
	float worn = cover(rut+0.25*sin(p.x*0.5+p.y*0.3)+speck*0.5,w);
	float gravel = cover(track+1.1+0.6*sin(p.x*0.31+p.y*0.23)+speck*0.9,w);
	earth = mix(tile(uv*1.07,7.0).rgb,earth,gravel);
	paint = mix(paint,earth*vec3(0.93,0.95,0.97)*mix(1.0,0.87,worn),cover(edge+0.3,w));
	// The plaza: kerb, a cobbled border, slabs and the medallion.
	if (r<plaza+1.0) {
		vec2 round_uv = vec2(atan(ground.x,ground.y)*12.0/PI,r/8.0);
		// The angle jumps by a turn behind the plaza, so take its slope from both sides.
		vec4 course = textureGrad(tiles,vec3(round_uv,29.0),dFdx(uv),dFdy(uv));
		// Mirrored quarters: stay off the tile's edge, or its far side shows as a line down the middle.
		vec2 inset = clamp(fwidth(uv)*0.5,vec2(0.5/128.0),vec2(0.25));
		vec4 centre = textureGrad(tiles,vec3(max(abs(uv),inset),25.0),dFdx(uv),dFdy(uv));
		vec3 floor_paint = mix(tile(uv,3.0).rgb,course.rgb,cover(plaza-4.5-r,w));
		floor_paint = mix(floor_paint,ink*1.3,cover(abs(r-plaza+4.5)-0.10,w));
		if (r<8.0) floor_paint = mix(floor_paint,centre.rgb,1.0-centre.a);
		float kerb = cover(plaza-1.0-r,w);
		float joint = abs(fract(atan(ground.x,ground.y)*plaza/PI)-0.5)-0.47;
		floor_paint = mix(floor_paint,mix(vec3(0.66,0.55,0.52),ink*1.5,cover(-joint,w)),kerb);
		floor_paint = mix(floor_paint,ink*1.3,cover(abs(r-plaza+1.0)-0.07,w));
		paint = mix(paint,ink,cover(r-plaza,w));
		paint = mix(paint,floor_paint,cover(r-plaza+0.25,w));
	}
	ALBEDO = paint;
}
