shader_type spatial;
render_mode unshaded, fog_disabled;
uniform float daylight;
uniform vec3 hue;
uniform float energy;
uniform float radius;
varying vec2 pos;
void vertex() {
    pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
}
void fragment() {
    float r = length(pos);
    vec2 g = abs(fract(pos + 0.5) - 0.5) / max(fwidth(pos), vec2(0.001));
    float line = 1.0 - smoothstep(0.0, 1.1, min(g.x,g.y));
    float circle = 1.0 - smoothstep(0.008, 0.026 + fwidth(r), abs(r-radius));
    vec3 floor_color = mix(vec3(0.155,0.18,0.25),vec3(0.72,0.66,0.55),daylight);
    floor_color += (line * 0.035 + 0.09 * circle) * (1.0 - daylight * 2.0);
    floor_color += 0.032 * cos(r * 0.53);
    floor_color *= 1.0 - 0.23 * smoothstep(2.0, 11.0, r);
    vec3 sky = mix(vec3(0.18,0.23,0.33),vec3(0.78,0.84,0.91),daylight);
    floor_color = mix(floor_color, sky, smoothstep(8.0, 37.0, r));
    floor_color += hue * energy * exp(-r*r*0.32);
    ALBEDO = OUTPUT_IS_SRGB ? floor_color : pow(floor_color,vec3(2.2));
}
