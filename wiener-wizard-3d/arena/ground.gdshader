shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

// The flat fairground floor, painted per texel from a few shapes.
uniform sampler2DArray tiles : source_color, filter_nearest_mipmap, repeat_enable;
uniform vec3 meadow = vec3(0.55,0.62,0.22);
uniform vec4 stands[6]; // x, z, spread
uniform vec3 grass[6];
uniform vec4 paths[8]; // from xz, to xz
uniform vec2 ring; // radius, half width
uniform float plaza;
varying vec2 ground;

void vertex() {
	ground = VERTEX.xz;
}

float path_distance(vec2 p, vec4 path) {
	vec2 along = path.zw-path.xy;
	return length(p-path.xy-along*clamp(dot(p-path.xy,along)/dot(along,along),0.0,1.0));
}

// An ordered dither roughens each seam on the shared pixel grid.
void fragment() {
	vec2 cell = floor(ground*8.0);
	vec2 p = (cell+0.5)/8.0;
	float dither = (mod(cell.x,2.0)*2.0+mod(cell.x+cell.y,2.0)*3.0)/5.0-0.5;
	float grain = fract(52.98*fract(dot(floor(cell*0.5),vec2(0.0671,0.00584))))-0.5;
	float rough = dither*0.4+grain;
	vec2 uv = ground/8.0;
	float r = length(p);
	float track = abs(r-ring.x)-ring.y;
	for (int i=0; i<8; i++) track = min(track,path_distance(p,paths[i])-6.0);
	vec3 paint;
	if (r<plaza) {
		paint = texture(tiles,vec3(uv,3.0)).rgb;
		if (r>plaza-1.0) paint *= 0.7;
	} else if (track+rough<0.0) {
		paint = texture(tiles,vec3(uv,1.0)).rgb;
	} else {
		vec3 tint = meadow;
		for (int i=0; i<6; i++) {
			float near = 1.0-smoothstep(stands[i].z*0.55,stands[i].z,distance(p,stands[i].xy)+rough*9.0);
			tint = mix(tint,grass[i],near);
		}
		float patches = sin(p.x*0.083+sin(p.y*0.047)*2.0)+sin(p.y*0.071+sin(p.x*0.031)*2.4)+rough*0.4;
		float shade = patches>0.7 ? 1.2 : (patches<-0.7 ? 1.02 : 1.11);
		paint = tint*texture(tiles,vec3(uv,0.0)).rgb*shade;
	}
	ALBEDO = paint;
}
