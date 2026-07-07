shader_type canvas_item;

uniform vec2 size = vec2(260.0, 360.0);
uniform float corner_radius = 16.0;
uniform float border_width = 5.0;
uniform vec4 border_color : source_color = vec4(0.06, 0.08, 0.11, 1.0);
uniform vec4 bg_color : source_color = vec4(0.96, 0.95, 0.92, 1.0); // f6f3ea

uniform bool enable_accents = true;
uniform vec4 accent_color_1 : source_color = vec4(0.93, 0.0, 0.52, 1.0); // ee0085 (pink)
uniform vec4 accent_color_2 : source_color = vec4(0.09, 0.75, 0.60, 1.0); // 0ebf9a (teal)
uniform float accent_scale = 1.0;

float noise(vec2 co) {
	return fract(sin(dot(co.xy, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	// Center coordinate system
	vec2 p = (UV - 0.5) * size;
	vec2 b = size * 0.5;
	
	// SDF of rounded box
	vec2 d = abs(p) - b + vec2(corner_radius);
	float dist = min(max(d.x, d.y), 0.0) + length(max(d, 0.0)) - corner_radius;
	
	// Outside card
	if (dist > 0.0) {
		discard;
	}
	
	// Border
	if (dist > -border_width) {
		COLOR = border_color;
		return;
	}
	
	// Background
	vec4 col = bg_color;
	
	// Add paper texture noise
	float n = noise(floor(UV * size * 2.5));
	col.rgb = mix(col.rgb, col.rgb * 0.94, n);
	
	// Accent stripes (top-right corner)
	if (enable_accents) {
		float diag = (p.x - p.y) * accent_scale;
		
		// Stripe 1 (Outer Pink)
		float stripe1_start = size.x * 0.62;
		float stripe2_start = size.x * 0.42;
		
		if (diag > stripe1_start) {
			col = mix(accent_color_1, col * 0.9, n * 0.1); // Pink stripe with texture
		}
		// Stripe 2 (Inner Teal)
		else if (diag > stripe2_start) {
			col = mix(accent_color_2, col * 0.9, n * 0.1); // Teal stripe with texture
		}
		
		// Black stripe dividers
		float border_smooth = 1.2;
		if (abs(diag - stripe1_start) < border_smooth || abs(diag - stripe2_start) < border_smooth) {
			col = border_color;
		}
	}
	
	COLOR = col;
}
