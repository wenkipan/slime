shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform sampler2D noise_texture : filter_linear_mipmap, repeat_enable;

group_uniforms Edge_Detection;
uniform float outline_radius_px : hint_range(0.0, 12.0) = 4.2;
uniform float edge_inset_px : hint_range(0.0, 8.0) = 2.0;
uniform float glow_radius_px : hint_range(2.0, 80.0) = 36.0;
uniform float feather_power : hint_range(0.2, 4.0) = 1.45;
uniform vec2 rect_size_px = vec2(472.0, 608.0);
uniform vec2 card_size_px = vec2(356.0, 492.0);
uniform float padding_px = 58.0;
uniform float corner_radius_px = 24.0;

group_uniforms Flow;
uniform float noise_scale : hint_range(0.2, 8.0) = 1.25;
uniform vec2 noise_speed = vec2(0.10, -0.19);
uniform float flow_speed : hint_range(0.0, 4.0) = 0.62;
uniform float noise_contrast : hint_range(0.2, 4.0) = 0.92;
uniform float flow_warp : hint_range(0.0, 0.18) = 0.018;
uniform float wave_frequency : hint_range(0.5, 10.0) = 0.8;
uniform float wave_noise_mix : hint_range(0.0, 1.0) = 0.28;
uniform float wave_softness : hint_range(0.0, 0.45) = 0.10;
uniform float outer_edge_noise_px : hint_range(0.0, 24.0) = 9.0;
uniform float outer_edge_noise_scale : hint_range(0.2, 8.0) = 0.82;
uniform float outer_edge_noise_speed : hint_range(0.0, 2.0) = 0.34;
uniform float outer_edge_noise_detail_mix : hint_range(0.0, 1.0) = 0.28;
uniform float time_offset = 0.0;

group_uniforms Color;
uniform vec4 glow_color : source_color = vec4(0.13, 1.0, 0.38, 1.0);
uniform vec4 hot_color : source_color = vec4(0.13, 1.0, 0.38, 1.0);
uniform float glow_opacity : hint_range(0.0, 2.0) = 0.82;
uniform float outline_opacity : hint_range(0.0, 2.0) = 0.68;
uniform float outline_flow_strength : hint_range(0.0, 1.0) = 0.22;
uniform float outline_breath_strength : hint_range(0.0, 0.5) = 0.28;
uniform float outline_breath_speed : hint_range(0.0, 2.0) = 0.42;
uniform float inner_edge_strength : hint_range(0.0, 1.0) = 0.42;

const float TAU_VALUE = 6.28318530718;

float rounded_rect_sdf(vec2 point, vec2 half_size, float radius) {
	float clamped_radius = min(radius, min(half_size.x, half_size.y));
	vec2 q = abs(point) - half_size + vec2(clamped_radius);
	return min(max(q.x, q.y), 0.0) + length(max(q, vec2(0.0))) - clamped_radius;
}

vec2 flow_coordinates(vec2 uv, float now) {
	float broad = texture(noise_texture, uv * noise_scale * 0.42 + vec2(now * noise_speed.y, now * noise_speed.x)).r;
	vec2 drift = noise_speed * now;
	return uv * noise_scale + drift + (broad - 0.5) * flow_warp;
}

float moving_noise(vec2 uv, float now) {
	vec2 flow_uv = flow_coordinates(uv, now);
	float smoke = texture(noise_texture, flow_uv * 0.72).r;
	float drift = texture(noise_texture, flow_uv * 1.18 + vec2(-now * flow_speed * 0.08, now * flow_speed * 0.05)).r;
	vec2 p = uv - vec2(0.5);
	float phase = (p.y * wave_frequency + p.x * wave_frequency * 0.38 + (smoke - 0.5) * 0.55 - now * flow_speed * 0.42) * TAU_VALUE;
	float wave = sin(phase) * 0.5 + 0.5;
	float smooth_wave = smoothstep(0.34 - wave_softness, 0.74 + wave_softness, wave);
	float soft_noise = pow(clamp(smoothstep(0.10, 1.0, drift), 0.0, 1.0), noise_contrast);
	float shaped = mix(smooth_wave, soft_noise, wave_noise_mix);
	return clamp(shaped, 0.0, 1.0);
}

float outer_edge_noise(vec2 uv, float now) {
	vec2 mist_uv = uv * outer_edge_noise_scale + noise_speed * now * outer_edge_noise_speed;
	float broad = texture(noise_texture, mist_uv).r;
	float detail = texture(noise_texture, mist_uv * 2.65 + vec2(now * 0.035, -now * 0.045)).r;
	return mix(broad, detail, outer_edge_noise_detail_mix);
}

void fragment() {
	vec2 rect_size = max(rect_size_px, vec2(1.0));
	vec2 card_size = max(card_size_px, vec2(1.0));
	vec2 local_px = UV * rect_size;
	vec2 card_center = vec2(padding_px) + card_size * 0.5;
	vec2 card_point = local_px - card_center;
	vec2 card_uv = (card_point + card_size * 0.5) / card_size;
	float now = TIME + time_offset * 37.0;
	float distance = rounded_rect_sdf(card_point, card_size * 0.5, corner_radius_px) + edge_inset_px;
	float aa = max(fwidth(distance), 0.75);

	float outside_mask = smoothstep(-aa, aa, distance);
	float inside_mask = 1.0 - outside_mask;
	float outside_distance = max(distance, 0.0);
	float inside_distance = max(-distance, 0.0);

	float edge_noise = outer_edge_noise(card_uv, now);
	float noisy_outside_distance = max(distance - (edge_noise - 0.5) * outer_edge_noise_px * 2.0, 0.0);
	float glow_mask = pow(clamp(1.0 - noisy_outside_distance / max(glow_radius_px, 0.001), 0.0, 1.0), feather_power);
	float outline_width = max(outline_radius_px, 0.001);
	float outline_mask = 1.0 - smoothstep(outline_width, outline_width + aa * 2.0, outside_distance);
	float inner_edge = inside_mask * (1.0 - smoothstep(0.0, 2.25 + aa, inside_distance));

	float flow = moving_noise(card_uv, now);
	float outside_glow = outside_mask * glow_mask;
	float outside_outline = outside_mask * outline_mask;
	float outline_flow = mix(1.0, clamp(flow, 0.38, 1.42), outline_flow_strength);
	float breath_wave = sin(now * outline_breath_speed * TAU_VALUE) * 0.5 + 0.5;
	float outline_breath = mix(1.0 - outline_breath_strength, 1.0 + outline_breath_strength, breath_wave);
	float breathing_outline = outside_outline * outline_breath;
	float breath_mask = clamp(outside_outline + inner_edge * 0.85, 0.0, 1.0);

	float edge_energy = breathing_outline * outline_opacity * outline_flow + outside_glow * glow_opacity * (0.24 + flow * 1.02);
	float glow_alpha = clamp(edge_energy * mix(1.0, outline_breath, breath_mask), 0.0, 0.92);
	float inner_alpha = inner_edge * inner_edge_strength * (0.58 + flow * 0.42) * mix(1.0, outline_breath, inner_edge);
	vec3 glow_rgb = mix(glow_color.rgb, hot_color.rgb, clamp(breathing_outline * 0.58 + flow * 0.32, 0.0, 1.0));
	glow_rgb += hot_color.rgb * breathing_outline * 0.20;
	glow_rgb *= mix(1.0, outline_breath, breath_mask * 0.72);

	float alpha = max(glow_alpha * outside_mask, inner_alpha);
	COLOR = vec4(glow_rgb, alpha);
}
