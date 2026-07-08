shader_type canvas_item;
render_mode unshaded;

uniform float flip_x : hint_range(0.0, 1.0) = 0.0;
uniform float flip_y : hint_range(0.0, 1.0) = 0.0;
uniform float cut_threshold : hint_range(0.0, 2.0) = 0.86;
uniform float mask_softness : hint_range(0.001, 0.3) = 0.045;
uniform float wave_strength : hint_range(0.0, 0.3) = 0.075;
uniform float wave_a = 7.2;
uniform float wave_b = 11.0;
uniform float phase = 0.0;

void fragment() {
	vec2 corner_uv = vec2(
		mix(UV.x, 1.0 - UV.x, flip_x),
		mix(1.0 - UV.y, UV.y, flip_y)
	);

	float long_wave = sin(corner_uv.x * wave_a + corner_uv.y * wave_b + phase);
	float short_wave = sin(corner_uv.x * 18.0 - corner_uv.y * 13.0 + phase * 0.53);
	float boundary = cut_threshold + (long_wave * 0.68 + short_wave * 0.32) * wave_strength;
	float corner_field = corner_uv.x + corner_uv.y;
	float mask = smoothstep(boundary - mask_softness, boundary + mask_softness, corner_field);

	COLOR = texture(TEXTURE, UV) * COLOR;
	COLOR.a *= mask;
}
