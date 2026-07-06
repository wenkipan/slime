shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap, repeat_disable;

group_uniforms Card_Geometry;
uniform vec2 rect_size = vec2(1.0, 1.4);
uniform float corner_radius : hint_range(0.0, 0.5) = 0.12;
uniform float border_thickness : hint_range(0.0, 0.3) = 0.075;

group_uniforms Glass_Visuals;
uniform vec4 glass_tint : source_color = vec4(0.84, 0.96, 1.0, 0.22);
uniform float refraction_amount : hint_range(0.0, 0.1) = 0.012;
uniform float edge_sharpness : hint_range(5.0, 100.0) = 56.0;

group_uniforms Lighting;
uniform vec4 highlight_color : source_color = vec4(1.0, 1.0, 1.0, 0.9);

float sd_rounded_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + vec2(r);
	return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}

void fragment() {
	vec2 p = (UV - 0.5) * rect_size;
	vec2 half_size = rect_size * 0.5;
	float radius = min(corner_radius, min(half_size.x, half_size.y));
	float thickness = max(border_thickness, 0.0001);

	float outer_dist = sd_rounded_box(p, half_size, radius);
	float inner_dist = outer_dist + thickness;
	float aa = max(fwidth(outer_dist) * 1.5, 0.0015);
	float card_mask = 1.0 - smoothstep(-aa, aa, outer_dist);
	float face_mask = 1.0 - smoothstep(-aa, aa, inner_dist);
	float border_mask = clamp(card_mask - face_mask, 0.0, 1.0);

	vec4 card_face = texture(TEXTURE, UV);
	if (border_mask <= 0.001) {
		COLOR = vec4(card_face.rgb, card_face.a * card_mask);
	} else {
		float t = clamp(-outer_dist / thickness, 0.0, 1.0);
		float height = sin(t * 3.14159265);

		vec2 eps = vec2(0.0025, 0.0);
		float dx = sd_rounded_box(p + eps.xy, half_size, radius) - sd_rounded_box(p - eps.xy, half_size, radius);
		float dy = sd_rounded_box(p + eps.yx, half_size, radius) - sd_rounded_box(p - eps.yx, half_size, radius);
		vec2 normal_2d = normalize(vec2(dx, dy));

		float slope = cos(t * 3.14159265);
		vec2 refraction_offset = normal_2d * slope * refraction_amount;
		vec4 refracted_bg = texture(screen_texture, SCREEN_UV + refraction_offset);
		vec3 base_rgb = mix(refracted_bg.rgb, glass_tint.rgb, glass_tint.a);

		float outer_line = exp(-abs(outer_dist) * edge_sharpness);
		float inner_line = exp(-abs(inner_dist) * edge_sharpness);
		float shadow = 0.08 * (1.0 - height);

		vec3 rgb = base_rgb - vec3(shadow);
		rgb = mix(rgb, highlight_color.rgb, outer_line * 0.72 * highlight_color.a);
		rgb = mix(rgb, highlight_color.rgb, inner_line * 0.46 * highlight_color.a);

		vec4 glass = vec4(rgb, clamp(0.58 + outer_line * 0.24 + inner_line * 0.18, 0.0, 0.92));
		COLOR = mix(card_face, glass, border_mask);
		COLOR.a *= card_mask;
	}
}
