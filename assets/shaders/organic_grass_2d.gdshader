shader_type canvas_item;

uniform sampler2D grass_tex : repeat_enable, filter_linear_mipmap;
uniform float tile_scale : hint_range(0.0005, 0.01) = 0.0022;
uniform float edge_feather_px : hint_range(0.0, 120.0) = 44.0;
uniform vec2 rect_size = vec2(7040.0, 1100.0);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	v += 0.55 * vnoise(p);
	v += 0.30 * vnoise(p * 2.13 + vec2(11.7, 5.3));
	v += 0.15 * vnoise(p * 4.41 + vec2(27.1, 19.4));
	return v;
}

vec2 rot2(vec2 p, float ang) {
	float c = cos(ang);
	float s = sin(ang);
	return vec2(p.x * c - p.y * s, p.x * s + p.y * c);
}

void fragment() {
	vec2 px = UV * rect_size;
	vec2 uv1 = px * tile_scale;
	vec2 uv2 = rot2(px + vec2(210.0, 340.0), 0.64) * (tile_scale * 1.18);
	vec2 uv3 = rot2(px + vec2(-130.0, 175.0), -0.49) * (tile_scale * 0.88);

	float n_blend = smoothstep(0.28, 0.72, fbm(px * 0.0028));
	float n_detail = smoothstep(0.32, 0.68, fbm(px * 0.0065 + vec2(7.2, 3.1)));

	vec4 c1 = texture(grass_tex, uv1);
	vec4 c2 = texture(grass_tex, uv2);
	vec4 c3 = texture(grass_tex, uv3);
	vec4 col = mix(mix(c1, c2, n_blend), c3, n_detail * 0.38);

	// Soft painterly sunlight / olive moss tonal variation
	float shade_wave = fbm(px * 0.0017 + vec2(4.0, 9.0));
	col.rgb *= mix(vec3(0.91, 0.94, 0.87), vec3(1.08, 1.05, 0.94), shade_wave);

	// Soft noise-perturbed edge fade along top border where meadow meets stone curb or road
	if (edge_feather_px > 0.5) {
		float edge_noise = (fbm(px * 0.022) - 0.5) * edge_feather_px * 0.75;
		float top_alpha = smoothstep(0.0, edge_feather_px, px.y + edge_noise);
		float bot_alpha = smoothstep(0.0, edge_feather_px, (rect_size.y - px.y) + edge_noise);
		col.a *= min(top_alpha, bot_alpha);
	}
	COLOR = col;
}
