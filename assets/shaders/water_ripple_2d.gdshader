shader_type canvas_item;

uniform vec4 water_deep : source_color = vec4(0.18, 0.42, 0.44, 0.42);
uniform vec4 water_shallow : source_color = vec4(0.32, 0.58, 0.56, 0.25);
uniform vec4 ripple_color : source_color = vec4(0.92, 0.96, 0.90, 0.45);
uniform float time_speed : hint_range(0.1, 3.0) = 0.75;
uniform float dusk_mix : hint_range(0.0, 1.0) = 0.0;

void fragment() {
    float t = TIME * time_speed;
    float edge_fade = smoothstep(0.0, 0.14, UV.y) * smoothstep(1.0, 0.86, UV.y);

    float wave1 = sin(UV.x * 46.0 + t * 1.4 + sin(UV.y * 18.0 - t) * 1.5);
    float wave2 = cos(UV.x * 78.0 - t * 1.1 + UV.y * 28.0);
    float shimmer = smoothstep(0.76, 0.98, 0.5 * wave1 + 0.5 * wave2);

    vec4 base = mix(water_deep, water_shallow, 0.5 + 0.5 * sin(UV.y * 6.0 + t * 0.5));
    // Evening lantern tint reflection
    vec4 dusk_water = vec4(0.12, 0.22, 0.34, base.a);
    base = mix(base, dusk_water, dusk_mix * 0.65);

    vec4 col = mix(base, ripple_color, shimmer * 0.55);
    col.a *= edge_fade;
    COLOR = col;
}
