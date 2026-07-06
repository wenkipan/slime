shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform sampler2D noise_texture : filter_linear_mipmap, repeat_enable;

group_uniforms Edge_Detection;
uniform float alpha_threshold : hint_range(0.0, 0.5) = 0.06;
uniform float outline_radius_px : hint_range(0.0, 12.0) = 4.0;
uniform float glow_radius_px : hint_range(2.0, 80.0) = 34.0;
uniform float feather_power : hint_range(0.2, 4.0) = 1.55;

group_uniforms Flow;
uniform float noise_scale : hint_range(0.2, 8.0) = 2.35;
uniform vec2 noise_speed = vec2(0.10, -0.18);
uniform float flow_speed : hint_range(0.0, 4.0) = 0.58;
uniform float noise_contrast : hint_range(0.2, 4.0) = 1.0;
uniform float flow_warp : hint_range(0.0, 0.18) = 0.045;
uniform float wave_frequency : hint_range(0.5, 10.0) = 2.8;
uniform float wave_noise_mix : hint_range(0.0, 1.0) = 0.22;
uniform float wave_softness : hint_range(0.0, 0.45) = 0.18;

group_uniforms Color;
uniform vec4 glow_color : source_color = vec4(0.10, 1.0, 0.35, 1.0);
uniform vec4 hot_color : source_color = vec4(0.78, 1.0, 0.28, 1.0);
uniform float glow_opacity : hint_range(0.0, 2.0) = 1.08;
uniform float outline_opacity : hint_range(0.0, 2.0) = 1.0;
uniform float outline_flow_strength : hint_range(0.0, 1.0) = 0.65;
uniform float inner_edge_strength : hint_range(0.0, 1.0) = 0.34;

const int GLOW_STEPS = 28;
const float TAU_VALUE = 6.28318530718;
const float DIAGONAL = 0.70710678;

vec2 flow_coordinates(vec2 uv) {
	float broad = texture(noise_texture, uv * noise_scale * 0.42 + vec2(TIME * noise_speed.y, TIME * noise_speed.x)).r;
	vec2 drift = noise_speed * TIME;
	return uv * noise_scale + drift + (broad - 0.5) * flow_warp;
}

float moving_noise(vec2 uv) {
	vec2 flow_uv = flow_coordinates(uv);
	float smoke = texture(noise_texture, flow_uv * 0.72).r;
	float drift = texture(noise_texture, flow_uv * 1.18 + vec2(-TIME * flow_speed * 0.08, TIME * flow_speed * 0.05)).r;
	vec2 p = uv - vec2(0.5);
	float phase = (p.y * wave_frequency + p.x * wave_frequency * 0.38 + (smoke - 0.5) * 0.55 - TIME * flow_speed * 0.42) * TAU_VALUE;
	float wave = sin(phase) * 0.5 + 0.5;
	float smooth_wave = smoothstep(0.34 - wave_softness, 0.74 + wave_softness, wave);
	float soft_noise = pow(clamp(smoothstep(0.10, 1.0, drift), 0.0, 1.0), noise_contrast);
	float shaped = mix(smooth_wave, soft_noise, wave_noise_mix);
	return clamp(shaped, 0.0, 1.0);
}

void fragment() {
	vec4 card = texture(TEXTURE, UV);
	float solid = smoothstep(alpha_threshold, alpha_threshold + 0.08, card.a);
	float transparent = 1.0 - solid;

	float glow_sum = 0.0;
	float glow_weight_sum = 0.0;
	float outline_mask = 0.0;
	for (int i = 1; i <= GLOW_STEPS; i++) {
		float t = (float(i) - 0.5) / float(GLOW_STEPS);
		float radius = mix(1.0, glow_radius_px, t);
		vec2 step_px = TEXTURE_PIXEL_SIZE * radius;
		float ring_alpha = 0.0;
		ring_alpha = max(ring_alpha, texture(TEXTURE, UV + vec2(step_px.x, 0.0)).a);
		ring_alpha = max(ring_alpha, texture(TEXTURE, UV + vec2(-step_px.x, 0.0)).a);
		ring_alpha = max(ring_alpha, texture(TEXTURE, UV + vec2(0.0, step_px.y)).a);
		ring_alpha = max(ring_alpha, texture(TEXTURE, UV + vec2(0.0, -step_px.y)).a);
		ring_alpha = max(ring_alpha, texture(TEXTURE, UV + vec2(step_px.x * DIAGONAL, step_px.y * DIAGONAL)).a);
		ring_alpha = max(ring_alpha, texture(TEXTURE, UV + vec2(-step_px.x * DIAGONAL, step_px.y * DIAGONAL)).a);
		ring_alpha = max(ring_alpha, texture(TEXTURE, UV + vec2(step_px.x * DIAGONAL, -step_px.y * DIAGONAL)).a);
		ring_alpha = max(ring_alpha, texture(TEXTURE, UV + vec2(-step_px.x * DIAGONAL, -step_px.y * DIAGONAL)).a);
		float hit = smoothstep(alpha_threshold, alpha_threshold + 0.16, ring_alpha);
		float feather = pow(max(1.0 - t, 0.0), feather_power);
		float glow_weight = mix(1.15, 0.35, t);
		float outline = exp(-pow((radius - outline_radius_px) / max(outline_radius_px * 0.68, 1.0), 2.0));
		glow_sum += hit * feather * glow_weight;
		glow_weight_sum += glow_weight;
		outline_mask = max(outline_mask, hit * outline);
	}
	float glow_mask = clamp(glow_sum / max(glow_weight_sum * 0.42, 0.001), 0.0, 1.0);

	vec2 inner_step = TEXTURE_PIXEL_SIZE * 2.25;
	float inner_min = 1.0;
	inner_min = min(inner_min, texture(TEXTURE, UV + vec2(inner_step.x, 0.0)).a);
	inner_min = min(inner_min, texture(TEXTURE, UV + vec2(-inner_step.x, 0.0)).a);
	inner_min = min(inner_min, texture(TEXTURE, UV + vec2(0.0, inner_step.y)).a);
	inner_min = min(inner_min, texture(TEXTURE, UV + vec2(0.0, -inner_step.y)).a);
	inner_min = min(inner_min, texture(TEXTURE, UV + vec2(inner_step.x * DIAGONAL, inner_step.y * DIAGONAL)).a);
	inner_min = min(inner_min, texture(TEXTURE, UV + vec2(-inner_step.x * DIAGONAL, inner_step.y * DIAGONAL)).a);
	inner_min = min(inner_min, texture(TEXTURE, UV + vec2(inner_step.x * DIAGONAL, -inner_step.y * DIAGONAL)).a);
	inner_min = min(inner_min, texture(TEXTURE, UV + vec2(-inner_step.x * DIAGONAL, -inner_step.y * DIAGONAL)).a);
	float near_transparent = 1.0 - smoothstep(alpha_threshold, alpha_threshold + 0.12, inner_min);
	float inner_edge = solid * near_transparent;
	float flow = moving_noise(UV);
	float outside_glow = transparent * glow_mask;
	float outside_outline = transparent * outline_mask;
	float outline_flow = mix(1.0, clamp(flow, 0.38, 1.42), outline_flow_strength);

	vec3 card_rgb = card.rgb;
	card_rgb += glow_color.rgb * inner_edge * inner_edge_strength * (0.58 + flow * 0.42);
	card_rgb = mix(card_rgb, hot_color.rgb, inner_edge * 0.16 * flow);

	float edge_energy = outside_outline * outline_opacity * outline_flow + outside_glow * glow_opacity * (0.24 + flow * 1.02);
	float glow_alpha = clamp(edge_energy, 0.0, 0.92);
	vec3 glow_rgb = mix(glow_color.rgb, hot_color.rgb, clamp(outside_outline * 0.58 + flow * 0.32, 0.0, 1.0));
	glow_rgb += hot_color.rgb * outside_outline * 0.20;

	vec4 result = vec4(card_rgb, card.a);
	if (transparent > 0.0) {
		result.rgb = glow_rgb;
		result.a = max(result.a, glow_alpha * transparent);
	}
	COLOR = result;
}
