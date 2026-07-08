shader_type canvas_item;
render_mode unshaded;

uniform vec4 shadow_color : source_color = vec4(0.045, 0.038, 0.032, 0.42);
uniform float shadow_size_px = 4.0;

void fragment() {
	vec2 blur = shadow_size_px * TEXTURE_PIXEL_SIZE;
	float alpha = 0.0;
	alpha += texture(TEXTURE, UV).a * 0.24;
	alpha += texture(TEXTURE, UV + vec2(blur.x, 0.0)).a * 0.11;
	alpha += texture(TEXTURE, UV + vec2(-blur.x, 0.0)).a * 0.11;
	alpha += texture(TEXTURE, UV + vec2(0.0, blur.y)).a * 0.11;
	alpha += texture(TEXTURE, UV + vec2(0.0, -blur.y)).a * 0.11;
	alpha += texture(TEXTURE, UV + blur).a * 0.08;
	alpha += texture(TEXTURE, UV - blur).a * 0.08;
	alpha += texture(TEXTURE, UV + vec2(blur.x, -blur.y)).a * 0.08;
	alpha += texture(TEXTURE, UV + vec2(-blur.x, blur.y)).a * 0.08;

	COLOR = vec4(shadow_color.rgb, alpha * shadow_color.a * COLOR.a);
}
