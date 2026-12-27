shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

// Glowing fog in the chest that ui/chest_show.gd opens, marched through a box.
// One copy looks down through the opening and hides what is behind it. The other
// is the plume above the lip, clear where the fog is thin.
uniform vec3 low; // corners of the box, in the chest's own space
uniform vec3 high;
uniform bool inside = false;
uniform vec3 hue : source_color = vec3(1.0);
uniform float clock = 0.0;
uniform float thick = 1.0;
const int STEPS = 14;
varying vec3 spot;
varying vec3 eye;

void vertex() {
	spot = VERTEX;
	eye = (inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.0)).xyz;
}

float dice(vec3 p) {
	p = fract(p*vec3(0.1031,0.1030,0.0973));
	p += dot(p,p.yxz+33.33);
	return fract((p.x+p.y)*p.z);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(mix(dice(i),dice(i+vec3(1,0,0)),f.x),mix(dice(i+vec3(0,1,0)),dice(i+vec3(1,1,0)),f.x),f.y),
		mix(mix(dice(i+vec3(0,0,1)),dice(i+vec3(1,0,1)),f.x),mix(dice(i+vec3(0,1,1)),dice(i+vec3(1,1,1)),f.x),f.y),f.z);
}

// Billows roll upwards, with smaller curls drifting across them.
float billow(vec3 p) {
	vec3 q = p*2.7+vec3(0.25*sin(clock*0.7),-clock*0.75,clock*0.22);
	return smoothstep(0.34,0.78,noise(q)*0.68+noise(q*2.3+vec3(clock*0.4,-clock*0.5,0.0))*0.32);
}

void fragment() {
	vec3 way = normalize(spot-eye);
	vec3 exits = max((low-spot)/way,(high-spot)/way);
	float far = max(0.0,min(exits.x,min(exits.y,exits.z)));
	float pace = far/float(STEPS);
	float clear = 1.0;
	vec3 glow = vec3(0.0);
	for (int i = 0; i<STEPS; i++) {
		vec3 p = spot+way*pace*(float(i)+0.5);
		vec3 at = (p-low)/(high-low);
		float fog = billow(p);
		if (inside) fog = 0.25+fog*1.6;
		else {
			// Thins out towards the sides and the top.
			vec2 rim = smoothstep(vec2(0.0),vec2(0.24),at.xz)*smoothstep(vec2(0.0),vec2(0.24),1.0-at.xz);
			fog *= rim.x*rim.y*pow(1.0-at.y,1.4)*2.2;
		}
		float seen = 1.0-exp(-fog*thick*pace*3.2);
		// Brightest deep down, where the light is.
		vec3 lit = inside ? mix(hue*0.55,mix(hue,vec3(1.0),0.65),smoothstep(0.25,1.5,fog)) : mix(hue,vec3(1.0),0.45*(1.0-at.y));
		glow += lit*seen*clear;
		clear *= 1.0-seen;
	}
	if (inside) {
		ALBEDO = glow+hue*hue*0.28*clear;
		ALPHA = 1.0;
	} else {
		ALBEDO = glow/max(1.0-clear,0.001);
		ALPHA = 1.0-clear;
	}
}
