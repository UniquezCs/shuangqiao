shader_type canvas_item;

uniform float sway_strength : hint_range(0.0, 0.03) = 0.009;
uniform float sway_speed : hint_range(0.2, 4.0) = 1.45;
uniform float phase_offset = 0.0;

void fragment() {
    // Pin trunk base (bottom 26% of sprite stays anchored; upper canopy & weeping strands sway gently)
    float canopy_weight = clamp((0.74 - UV.y) / 0.74, 0.0, 1.0);
    float gust = sin(TIME * sway_speed + UV.y * 6.5 + phase_offset) * 0.7
               + cos(TIME * sway_speed * 0.63 + UV.x * 4.0 + phase_offset) * 0.3;
    vec2 uv = UV;
    uv.x += gust * sway_strength * canopy_weight * canopy_weight;
    uv = clamp(uv, vec2(0.001), vec2(0.999));
    COLOR = texture(TEXTURE, uv);
}
