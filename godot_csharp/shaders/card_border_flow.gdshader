shader_type canvas_item;
render_mode unshaded, blend_add;

uniform vec4 glow_color : source_color = vec4(0.18, 0.88, 0.36, 1.0);
uniform vec4 hot_color : source_color = vec4(0.76, 1.0, 0.34, 1.0);
uniform float flow_speed = 0.18;
uniform float glow_intensity = 1.05;
uniform float opacity = 0.62;
uniform float base_alpha = 0.09;
uniform float pulse_strength = 0.10;
uniform float primary_width = 0.045;
uniform float primary_trail = 0.30;
uniform float secondary_strength = 0.30;
uniform float halo_strength = 0.34;
uniform float line_strength = 0.18;
uniform float time_offset = 0.0;

float wrap_dist(float a, float b) {
	return abs(fract(a - b + 0.5) - 0.5);
}

float comet(float path, float head, float width, float trail_len) {
	float head_dist = wrap_dist(path, head);
	float core = exp(-pow(head_dist / max(width, 0.001), 2.0));
	float behind = fract(head - path);
	float trail = exp(-behind / max(trail_len * 0.36, 0.001));
	trail *= 1.0 - smoothstep(trail_len * 0.74, trail_len, behind);
	trail *= step(behind, trail_len);
	return max(core, trail * 0.62);
}

void fragment() {
	float path = UV.x;
	float radial = UV.y;
	float time = TIME + time_offset * 11.0;

	float inner_fade = smoothstep(0.00, 0.18, radial);
	float outer_fade = 1.0 - smoothstep(0.90, 1.0, radial);
	float ring_mask = inner_fade * outer_fade;
	float center_line = clamp(1.0 - abs(radial * 2.0 - 1.0), 0.0, 1.0);
	float sharp_line = pow(center_line, 2.65);
	float soft_body = pow(center_line, 0.52);
	float outer_halo = smoothstep(0.22, 0.84, radial) * (1.0 - smoothstep(0.88, 1.0, radial));

	float head_a = fract(time * flow_speed + time_offset);
	float head_b = fract(time * flow_speed * 0.58 + time_offset + 0.43);
	float band_a = comet(path, head_a, primary_width, primary_trail);
	float band_b = comet(path, head_b, primary_width * 1.55, primary_trail * 0.72) * secondary_strength;
	float stream = clamp(max(band_a, band_b), 0.0, 1.35);
	float pulse = 1.0 + sin(time * 2.15 + time_offset * 6.28318) * pulse_strength;

	float base = base_alpha * (soft_body * 0.42 + outer_halo * halo_strength);
	float band_body = stream * (soft_body * 0.78 + outer_halo * 0.62);
	float hot_line = stream * sharp_line * line_strength;
	float energy = base + band_body + hot_line;
	float alpha = clamp(ring_mask * energy * opacity * pulse, 0.0, 1.0);
	vec3 glow = mix(glow_color.rgb, hot_color.rgb, clamp(stream * 0.82 + hot_line * 0.8, 0.0, 1.0));

	COLOR = vec4(glow * alpha * glow_intensity, alpha);
}
