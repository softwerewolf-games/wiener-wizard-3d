shader_type spatial;
render_mode specular_disabled;

// Vertex alpha identifies the moving parts of an otherwise opaque mesh.
// Instance data carries stride, wind-up, hit/freeze tint and palette index.
void vertex() {
	float stride = INSTANCE_CUSTOM.x;
	float wind = INSTANCE_CUSTOM.y;
	float side = sign(VERTEX.x);
	float bob = abs(stride) * 0.08;
	int part = int(round(COLOR.a * 5.0));
	if (part == 1) {
		float foot = clamp((0.58 - VERTEX.y) * 2.7, 0.0, 1.0);
		VERTEX.z += stride * side * 0.30 * foot;
		VERTEX.y += mix(bob, max(stride * side, 0.0) * 0.18, foot);
	} else {
		VERTEX.y += bob;
		if (part == 2) {
			float hand = clamp(-VERTEX.z * 2.0, 0.0, 1.0);
			VERTEX.y += (wind * 0.52 + stride * side * 0.16) * hand;
			VERTEX.z += wind * 0.22 * hand;
		}
	}
	int variant = int(round(INSTANCE_CUSTOM.w));
	if (part == 3) {
		if (variant == 1) COLOR.rgb = vec3(0.97, 0.34, 0.43);
		if (variant == 2) COLOR.rgb = vec3(0.27, 0.56, 0.98);
		if (variant == 3) COLOR.rgb = vec3(0.94, 0.57, 0.16);
	}
	if (part == 4 || part == 2) {
		if (variant == 1) COLOR.rgb *= vec3(0.78, 0.63, 0.60);
		if (variant == 2) COLOR.rgb *= vec3(1.0, 1.09, 1.13);
		if (variant == 3) COLOR.rgb *= vec3(0.59, 0.45, 0.41);
	}
	if (INSTANCE_CUSTOM.z > 1.5) COLOR.rgb = vec3(1.0, 0.96, 0.86);
	else if (INSTANCE_CUSTOM.z > 0.5) COLOR.rgb = mix(COLOR.rgb, vec3(0.45, 0.9, 1.0), 0.72);
}

void fragment() {
	ALBEDO = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	ROUGHNESS = 0.8;
}
