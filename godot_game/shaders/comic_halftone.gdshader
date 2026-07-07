shader_type canvas_item;

uniform vec4 bg_color : source_color = vec4(0.09, 0.36, 0.28, 1.0);
uniform vec4 dot_color : source_color = vec4(0.06, 0.25, 0.20, 1.0);
uniform float dot_scale = 30.0;
uniform float dot_size : hint_range(0.0, 1.0) = 0.28;
uniform float starburst_intensity : hint_range(0.0, 1.0) = 0.4;
uniform float starburst_beams = 12.0;
uniform float time_speed = 0.5;

void fragment() {
	vec2 center_dist = UV - vec2(0.5);
	float angle = atan(center_dist.y, center_dist.x);
	float dist_from_center = length(center_dist);
	
	// Add some rotation over time to the starburst
	float time_offset = TIME * time_speed;
	float starburst = sin(angle * starburst_beams + time_offset) * 0.5 + 0.5;
	
	// Dots scale and grid calculation
	vec2 grid_uv = UV * dot_scale;
	vec2 fpos = fract(grid_uv);
	
	float dot_dist = length(fpos - vec2(0.5));
	
	// Dot size varies based on position and starburst pattern
	float size_factor = dot_size + (starburst * starburst_intensity * (0.12 + dist_from_center * 0.25));
	
	// Antialiased circle dot
	float dot_mask = smoothstep(size_factor + 0.05, size_factor - 0.05, dot_dist);
	
	COLOR = mix(bg_color, dot_color, dot_mask);
}
