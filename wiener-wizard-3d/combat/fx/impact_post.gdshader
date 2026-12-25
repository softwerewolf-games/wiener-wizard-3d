shader_type canvas_item;
render_mode unshaded;
#include "pixel.gdshaderinc"
uniform sampler2D screen : hint_screen_texture, filter_nearest_mipmap, repeat_disable;
uniform vec2 origin;
uniform float strength;
uniform float cell = 1.0; // window pixels per pixel of the 3D view

vec2 grid(vec2 uv, vec2 size) {
	return (floor(uv/size)+0.5)*size;
}

// Reject neutral scenery and keep the bright orange placeholders below the
// bloom knee.
vec3 scatter(vec2 uv, float lod) {
	vec3 c = textureLod(screen,uv,lod).rgb;
	float peak = max(c.r,max(c.g,c.b));
	float low = min(c.r,min(c.g,c.b));
	float mid = c.r+c.g+c.b-peak-low;
	float energy = 0.55*peak+0.45*mid+0.22*(peak-low);
	return (c-low*0.6)*smoothstep(0.43,1.03,energy);
}

void fragment() {
	vec2 size = SCREEN_PIXEL_SIZE*cell;
	vec2 uv = grid(SCREEN_UV,size);
	float threshold = bayer(uv/size);
	vec2 ray = (uv-origin)*vec2(SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x,1.0);
	float band = length(ray)-(0.045+0.37*(1.0-strength*strength));
	// The shock wave shoves whole pixels.
	uv = grid(uv-(uv-origin)*strength*0.011*exp(-band*band*420.0)/max(length(ray),0.01),size);
	vec3 c = textureLod(screen,uv,0.0).rgb;
	// A tight halo in flat steps instead of a wide soft bloom.
	vec2 reach = size*1.5;
	vec3 glow = vec3(0.0);
	for (int i=0; i<4; i++) {
		vec2 spoke = vec2(i<2 ? -1.0 : 1.0,i%2==0 ? -1.0 : 1.0)*reach;
		glow += scatter(uv+spoke,1.0)*0.12+scatter(uv+spoke*2.5,2.0)*0.1;
	}
	// Neutral ground stays below the first step, so it never speckles.
	glow = max(vec3(0.0),floor((glow*0.76-0.15)*12.0+threshold))/12.0;
	c += glow*(1.0-c);
	vec2 d = (uv-0.5)*vec2(1.23,1.0);
	float vignette = smoothstep(0.055,0.62,dot(d,d));
	c = (c-0.36)*1.10+0.36;
	c *= 1.0-0.23*vignette;
	c += vec3(0.012,0.004,0.04)*(1.0-c.r)*(1.0-c.g);
	c += floor(strength*strength*exp(-dot(ray,ray)*18.0)*3.0+threshold)*0.025;
	COLOR = vec4(c,1.0);
}
