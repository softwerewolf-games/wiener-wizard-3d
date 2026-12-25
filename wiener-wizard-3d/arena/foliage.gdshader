shader_type spatial;
// Leaving depth alone keeps ink off the blades, where lines are only noise. It
// also puts them in the transparent pass, under every spell and warning.
render_mode specular_disabled, cull_disabled, depth_draw_never;
#include "cel.gdshaderinc"
#include "tiles.gdshaderinc"

// Cut-out grass and flowers. Custom data is the ground's colour, and the row of
// the sheet to cut from.
varying vec3 tint;

void vertex() {
	tint = INSTANCE_CUSTOM.rgb;
	UV += vec2(floor(fract(float(INSTANCE_ID)*0.618)*4.0),INSTANCE_CUSTOM.a)*0.25;
	vec3 spot = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	// Sink into the ground with distance instead of popping, and duck under the camera.
	float away = distance(spot,CAMERA_POSITION_WORLD);
	VERTEX.y *= smoothstep(1.8,4.0,away)*(1.0-smoothstep(55.0,72.0,away));
	VERTEX.xz += 0.09*VERTEX.y*sin(TIME*2.1+spot.x*0.5+spot.z*0.4+vec2(0.0,1.6));
	NORMAL = normalize((inverse(MODEL_MATRIX)*vec4(0.0,1.0,0.0,0.0)).xyz); // Lit like the ground it grows from.
}

void fragment() {
	vec4 texel = tile(UV,26.0);
	if (texel.a<0.5) discard;
	if (!FRONT_FACING) NORMAL = -NORMAL; // The engine turns it over on the back of a card.
	float own = max(texel.r,max(texel.g,texel.b))-min(texel.r,min(texel.g,texel.b));
	ALBEDO = mix(texel.rgb*tint*1.25,texel.rgb,step(0.10,own));
}
