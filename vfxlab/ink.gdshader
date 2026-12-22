shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Masks are linear data. The ramp carries display colors, as in combat/fx/paint.
uniform sampler2D mask_tex : repeat_disable, filter_linear;
uniform sampler2D ramps : repeat_disable, filter_linear;
uniform sampler2D erosion : repeat_enable, filter_linear;
uniform vec4 cell; // atlas origin, cell scale, palette row
uniform vec4 ink; // opacity, brightness, erosion threshold, phase
uniform bool soft;
uniform bool raw;
uniform bool falloff;
uniform bool halo;

void fragment() {
    vec2 pixel = 0.5 / vec2(textureSize(mask_tex, 0));
    vec2 uv = cell.xy + mix(pixel, vec2(cell.z) - pixel, UV);
    float value = texture(mask_tex, uv).r;
    float edge = 1.0;
    if (ink.z > 0.0) {
        float n = texture(erosion, UV * 0.85 + vec2(ink.w * 0.18, ink.w * 0.43)).r;
        edge = smoothstep(ink.z - 0.055, ink.z + 0.055, n);
        value += (1.0 - edge) * 0.17 * step(0.15, value);
    }
    float v = clamp(value * ink.y, 0.0, 1.0);
    vec3 pigment = texture(ramps, vec2(v, cell.w)).rgb;
    if (raw) pigment = vec3(value);
    ALBEDO = OUTPUT_IS_SRGB ? pigment : pow(pigment, vec3(2.2));
    float coverage = soft ? value : smoothstep(0.035, 0.19, value);
    if (falloff) coverage *= 1.0 - smoothstep(0.24, 0.49, length(UV-0.5));
    if (halo) coverage = pow(value, 2.8);
    ALPHA = clamp(ink.x * edge * coverage, 0.0, 1.0);
}
