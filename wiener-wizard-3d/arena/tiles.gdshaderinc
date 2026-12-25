// Sampling for the park's tiles. See arena/tiles.gd for the layers.
#include "steady.gdshaderinc"
const float TEXELS = 128.0;
uniform sampler2DArray tiles : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

// Alpha is how much of the surface's own colour the texel takes.
vec4 tile(vec2 uv, float layer) {
	vec2 texel = uv*TEXELS;
	return textureGrad(tiles,vec3(texel_snap(texel,fwidth(texel))/TEXELS,layer),dFdx(uv),dFdy(uv));
}

vec3 tinted(vec4 texel, vec3 hue) {
	return texel.rgb*mix(vec3(1.0),hue,texel.a);
}

float hash(vec2 p) {
	return fract(sin(dot(p,vec2(12.7,78.2)))*437.5);
}
