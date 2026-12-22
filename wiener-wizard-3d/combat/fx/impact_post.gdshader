shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform vec2 origin;
uniform float strength;

// Three scatter radii like Spell Stage. Reject neutral scenery and keep
// the bright orange placeholders below the bloom knee.
vec3 scatter(vec2 uv, float lod) {
	vec3 c = textureLod(screen,uv,lod).rgb;
	float peak = max(c.r,max(c.g,c.b));
	float low = min(c.r,min(c.g,c.b));
	float mid = c.r+c.g+c.b-peak-low;
	float energy = 0.55*peak+0.45*mid+0.22*(peak-low);
	return (c-low*0.6)*smoothstep(0.43,1.03,energy);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 ray = (uv-origin)*vec2(SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x,1.0);
	float band = length(ray)-(0.045+0.37*(1.0-strength*strength));
	uv -= (uv-origin)*strength*0.008*exp(-band*band*420.0)/max(length(ray),0.01);
	vec3 c = textureLod(screen,uv,0.0).rgb;
	vec3 glow = scatter(uv,2.4)*0.32+scatter(uv,4.1)*0.55+scatter(uv,5.5)*0.62;
	c += glow*0.76*(1.0-c);
	vec2 d = (uv-0.5)*vec2(1.23,1.0);
	float vignette = smoothstep(0.055,0.62,dot(d,d));
	c = (c-0.36)*1.10+0.36;
	c *= 1.0-0.23*vignette;
	c += vec3(0.012,0.004,0.04)*(1.0-c.r)*(1.0-c.g);
	c += strength*strength*exp(-dot(ray,ray)*18.0)*0.075;
	COLOR = vec4(c,1.0);
}
