shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, world_vertex_coords;
#include "paint.gdshaderinc"

// One tongue of a burning pool. Hard edges need no blending, so tongues write
// depth and hide each other correctly in any order. The basis carries data.
const float REACH = 1.7; // Metres in from the rim where flames stand at full height.
const float RISE = 0.22;
const float GUTTER = 0.33;
const float FLAME = 80.0;
const float FRAMES = 25.0;

varying flat vec2 look; // tile, heat
varying flat vec2 grain;

// A slow swell shared by the whole pool, 0..1.
float swell(vec2 at) {
	return 0.5 + 0.25*(sin(at.x*0.85 + at.y*0.35 + clock*2.3) + sin(at.y*1.05 - at.x*0.5 - clock*1.7));
}

void vertex() {
	float luck = MODEL_MATRIX[0].x;
	float depth = MODEL_MATRIX[0].y;
	float born = MODEL_MATRIX[0].z;
	float dies = MODEL_MATRIX[1].x;
	vec3 foot = MODEL_MATRIX[3].xyz;
	float level = clamp((clock-born)/RISE,0.0,1.0) * clamp((dies-clock)/GUTTER,0.0,1.0);
	float inner = smoothstep(0.0,REACH,depth);
	// Between swells the flames sink and leave the coals showing.
	float blaze = smoothstep(0.12,0.75,swell(foot.xz) + 0.35*(luck-0.5));
	float h = (0.34 + (0.2 + (0.35+0.4*luck)*inner)*blaze)*level;
	// Wider than tall, so neighbours merge into one front.
	float w = (1.55 + (0.55+0.4*inner)*blaze)*level;
	vec2 corner = UV - 0.5;
	VERTEX = foot + vec3(0.0,h*0.42,0.0) + INV_VIEW_MATRIX[0].xyz*corner.x*w - INV_VIEW_MATRIX[1].xyz*corner.y*h;
	look = vec2(FLAME + floor(fract(clock*(0.95+0.3*luck) + luck*5.0)*FRAMES), 0.58 + 0.13*blaze*inner);
	grain = vec2(texels(w),texels(h));
}

void fragment() {
	float mask = mask_texel(look.x,UV,grain);
	if (mask < 0.11) discard;
	ALBEDO = paint(0.0,mask*look.y,0.0,bayer(FRAGCOORD.xy));
}
