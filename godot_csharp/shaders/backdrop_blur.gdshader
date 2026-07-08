shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float blur_radius = 3.0;
uniform vec4 tint = vec4(0.01, 0.025, 0.03, 0.7);
uniform float overlay_alpha = 0.8;

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * blur_radius;
	vec4 blurred = texture(screen_texture, SCREEN_UV) * 0.22;
	blurred += texture(screen_texture, SCREEN_UV + vec2(px.x, 0.0)) * 0.13;
	blurred += texture(screen_texture, SCREEN_UV - vec2(px.x, 0.0)) * 0.13;
	blurred += texture(screen_texture, SCREEN_UV + vec2(0.0, px.y)) * 0.13;
	blurred += texture(screen_texture, SCREEN_UV - vec2(0.0, px.y)) * 0.13;
	blurred += texture(screen_texture, SCREEN_UV + px) * 0.065;
	blurred += texture(screen_texture, SCREEN_UV - px) * 0.065;
	blurred += texture(screen_texture, SCREEN_UV + vec2(px.x, -px.y)) * 0.065;
	blurred += texture(screen_texture, SCREEN_UV + vec2(-px.x, px.y)) * 0.065;

	COLOR = vec4(mix(blurred.rgb, tint.rgb, tint.a), overlay_alpha);
}
