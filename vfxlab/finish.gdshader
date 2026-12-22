shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float bloom;
uniform float grade;
uniform float pulse;
uniform float daylight;
uniform vec2 origin;
uniform float age;
uniform float distortion;

// Compatibility renderer. Screen-space approximation for the LDR backbuffer.
// Reject neutral backgrounds and roll off the contribution near white.
vec3 scatter(vec2 uv, float lod) {
    vec3 c = textureLod(screen, uv, lod).rgb;
    float peak = max(c.r, max(c.g, c.b));
    float low = min(c.r, min(c.g, c.b));
    float threshold = mix(0.32, 0.76, daylight);
    return max(vec3(0.0), c - low * 0.6) * smoothstep(threshold, 0.98, peak + (peak-low)*0.38);
}
void fragment() {
    vec2 uv = SCREEN_UV;
    // A short outward refraction band centered on the projected contact.
    vec2 aspect = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
    vec2 ray = (uv - origin) * aspect;
    float radius = length(ray);
    float t = clamp(age / 0.32, 0.0, 1.0);
    float band = radius - (0.05 + 0.48 * t * (2.0-t));
    float offset = distortion * step(0.0,age) * (1.0-t) * exp(-band*band*380.0);
    uv -= 0.012 * offset * ray / max(radius,0.001) / aspect;
    vec3 c = textureLod(screen, uv, 0.0).rgb;
    vec3 glow = scatter(uv, 2.4) * 0.32 + scatter(uv, 4.1) * 0.55 + scatter(uv, 5.5) * 0.62;
    c += glow * bloom * (1.0 - c);
    vec2 d = (uv - 0.5) * vec2(1.23,1.0);
    float vignette = smoothstep(0.055,0.62,dot(d,d));
    vec3 graded = (c - 0.36) * 1.10 + 0.36;
    graded *= 1.0 - 0.23 * vignette;
    graded += vec3(0.012,0.004,0.04) * (1.0-graded.r) * (1.0-graded.g);
    graded += pulse * exp(-dot(d,d)*14.0) * 0.12;
    COLOR = vec4(mix(c,graded,grade),1.0);
}
