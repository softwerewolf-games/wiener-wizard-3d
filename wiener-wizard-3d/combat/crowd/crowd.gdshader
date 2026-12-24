shader_type spatial;
render_mode unshaded;
#include "../fx/status.gdshaderinc"

uniform sampler2D paint : source_color, filter_nearest, repeat_disable;
varying vec4 status; // hit flash, ice, status bits, seed
varying vec3 body;

void vertex() {
	status = INSTANCE_CUSTOM;
	body = VERTEX;
}

void fragment() {
	float shade = OUTPUT_IS_SRGB ? pow(UV2.x, 1.0 / 2.2) : UV2.x;
	vec3 base = texture(paint, UV).rgb * shade;
	if (status.z > 0.5) {
		vec3 facet = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
		vec4 film = coat(floor(status.z + 0.5), body, 1.0 - abs(dot(facet, VIEW)), status.w);
		// Keep some of the baked shading so the shape stays readable.
		base = mix(base, film.rgb * mix(0.55, 1.0, shade), film.a);
	}
	base = mix(base, vec3(0.22,0.58,1.0), status.y * 0.65);
	if (status.y > 0.0) {
		float rime = grain(vec2(body.x + body.z, body.y) * 0.8 + status.w);
		base = mix(base, vec3(0.86, 0.98, 1.0), smoothstep(0.55, 0.62, rime + body.y * 0.08) * 0.75);
	}
	ALBEDO = mix(base, vec3(1.0), status.x * 0.65);
}
