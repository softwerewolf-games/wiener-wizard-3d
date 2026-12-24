// Filtering that keeps pixel art crisp up close and still in motion. Hard
// steps in a shader crawl as the camera moves, and MSAA cannot see them.

// Coordinates that sit on texel centers and slide across the seams over one
// screen pixel. w is the pixel footprint in texels.
vec2 texel_snap(vec2 texel, vec2 w) {
	vec2 seam = floor(texel+0.5);
	return seam+clamp((texel-seam)/clamp(w,0.0001,1.0),-0.5,0.5);
}

// Coverage of the side where d is negative, for a pixel w wide.
float cover(float d, float w) {
	return clamp(0.5-d/max(w,0.0001),0.0,1.0);
}

// floor(v) with each riser spread over a pixel.
float soft_floor(float v, float w) {
	float riser = floor(v+0.5);
	return riser-0.5+clamp((v-riser)/clamp(w,0.0001,1.0),-0.5,0.5);
}
