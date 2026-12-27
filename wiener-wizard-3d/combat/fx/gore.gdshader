shader_type spatial;
render_mode specular_disabled, cull_disabled, skip_vertex_transform;
#include "paint.gdshaderinc"
// Lit like the ground, so shadows still show where a jump will land.
#include "res://arena/cel.gdshaderinc"

// Blood left by kills. gore.gd stores birth, expiry and starting size in the
// unused Y column of each transform, which keeps full float precision and
// lets a pool spread and dry without touching its instance again.
varying vec2 world;
varying flat vec2 centre;
varying flat vec2 look; // current radius, outline
// Trails are streaks: half length, radius at each end. Pools have no length.
varying flat vec3 streak;
varying flat vec2 axis;

void vertex() {
	vec3 times = MODEL_MATRIX[1].xyz;
	float spread = 1.0 - pow(1.0 - clamp((clock - times.x) / 0.9, 0.0, 1.0), 3.0);
	float size = mix(times.z, 1.0, spread) * smoothstep(0.0, 4.0, times.y - clock);
	look = vec2(length(MODEL_MATRIX[2].xz) * size, INSTANCE_CUSTOM.x);
	streak = vec3(INSTANCE_CUSTOM.y, INSTANCE_CUSTOM.zw * size);
	axis = vec2(0.0);
	if (streak.x > 0.0) {
		// Dry from the sides, so a trail never breaks into dashes.
		axis = normalize(MODEL_MATRIX[0].xz);
		size = 1.0;
	}
	centre = MODEL_MATRIX[3].xz;
	vec3 at = MODEL_MATRIX[3].xyz + size * (MODEL_MATRIX[0].xyz * VERTEX.x + MODEL_MATRIX[2].xyz * VERTEX.z);
	world = at.xz;
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	NORMAL = normalize(mat3(VIEW_MATRIX) * cross(MODEL_MATRIX[2].xyz, MODEL_MATRIX[0].xyz));
}

void fragment() {
	vec2 dx = dFdx(world);
	vec2 dy = dFdy(world);
	vec2 at = texel_snap(world*GROUND_TEXELS,fwidth(world*GROUND_TEXELS))/GROUND_TEXELS;
	float coast = textureGrad(cloud,at*0.21,dx*0.21,dy*0.21).r + 0.4*textureGrad(cloud,at*0.63,dx*0.63,dy*0.63).r;
	vec2 off = at - centre;
	float radius = look.x;
	if (streak.x > 0.0) {
		float along = clamp(dot(off,axis),-streak.x,streak.x);
		radius = mix(streak.y,streak.z,0.5+0.5*along/streak.x);
		off -= along*axis;
	}
	// Big pools get a wavier shore. Droplets stay whole.
	float shore = radius - length(off) - min(0.6,0.24*radius)*coast;
	bool outline = look.y > 0.5;
	if (shore < (outline ? 0.0 : 0.125)) discard;
	ALBEDO = outline ? mix(vec3(0.14,0.16,0.24),paint(11.0,0.4,0.0,0.5),0.3) : gore(at);
	ALBEDO *= 0.8; // The sun brings it back to the tone of an unlit puddle.
}
