extends Node2D
class_name CurveGuideLine

const RIBBON_SHADER := """
shader_type canvas_item;
render_mode unshaded, blend_add;

const int FOG_STRIP_COUNT = 18;

uniform vec4 fog_color : source_color = vec4(0.08, 0.42, 1.0, 0.34);
uniform vec4 tip_color : source_color = vec4(0.70, 0.96, 1.0, 0.68);
uniform float flow_speed = 0.62;
uniform float strip_alpha = 0.16;
uniform float bridge_alpha = 0.0;
uniform float start_alpha_scale = 0.22;
uniform float end_alpha_scale = 1.0;
uniform float mesh_padding = 1.9;
uniform float noise_strength = 0.56;
uniform float pulse_strength = 1.15;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float value_noise(vec2 p) {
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
	float result = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		result += value_noise(p) * amp;
		p = p * 2.04 + vec2(19.2, 7.7);
		amp *= 0.5;
	}
	return result;
}

void fragment() {
	float u = UV.x;
	float v = UV.y;
	float end_focus = smoothstep(0.56, 1.0, u);
	float beam_half_uv = 0.5 / mesh_padding;
	float lane_spread = mix(1.0, 0.10, end_focus);
	float strip_sum = 0.0;

	for (int i = 0; i < FOG_STRIP_COUNT; i++) {
		float seed = float(i) + 1.0;
		float order = float(i) / float(FOG_STRIP_COUNT - 1);
		float lane_base = mix(-0.82, 0.82, order);
		lane_base += (hash21(vec2(seed, 8.2)) - 0.5) * 0.13;
		float lane = 0.5 + lane_base * beam_half_uv * 0.82 * lane_spread;

		float lane_noise = fbm(vec2(u * (2.0 + hash21(vec2(seed, 2.0)) * 4.0) - TIME * flow_speed * 0.44, seed * 5.1));
		lane += (lane_noise - 0.5) * beam_half_uv * noise_strength * 0.24 * lane_spread;

		float strip_width = beam_half_uv * mix(0.045, 0.105, hash21(vec2(seed, 5.4)));
		strip_width *= mix(1.0, 0.58, end_focus);
		float strip_distance = abs(v - lane) / max(strip_width, 0.0001);
		float strip_mask = exp(-strip_distance * strip_distance * 1.55);

		float cloud = fbm(vec2(u * 3.2 - TIME * flow_speed * 0.62 + seed * 3.0, v * 3.0 + seed));
		float flow = fbm(vec2(u * 12.0 - TIME * flow_speed * 1.7 + cloud * 0.8 + seed, v * 4.8));
		float pulse_count = mix(1.25, 2.85, hash21(vec2(seed, 16.6)));
		float pulse_speed = flow_speed * mix(0.72, 1.48, hash21(vec2(seed, 21.4)));
		float pulse_phase = fract(u * pulse_count - TIME * pulse_speed + hash21(vec2(seed, 31.9)));
		float pulse = smoothstep(0.02, 0.20, pulse_phase) * (1.0 - smoothstep(0.48, 0.92, pulse_phase));
		float strip = strip_mask * mix(0.55, 1.28, cloud) * mix(0.78, 1.20, flow);
		strip *= 0.58 + pulse * pulse_strength;
		strip_sum += strip * mix(0.72, 1.18, hash21(vec2(seed, 12.0)));
	}

	float lateral = abs(v * 2.0 - 1.0) * mesh_padding;
	float edge_guard = 1.0 - smoothstep(0.82, 1.0, lateral);
	float bridge = (1.0 - smoothstep(0.20, 1.0, lateral)) * bridge_alpha;
	float density = (strip_sum * strip_alpha + bridge) * edge_guard;

	float fade = smoothstep(0.0, 0.026, u) * (1.0 - smoothstep(0.965, 1.0, u));
	float along_alpha = mix(start_alpha_scale, end_alpha_scale, smoothstep(0.0, 1.0, u));
	float alpha = clamp(density, 0.0, 0.82) * fade * along_alpha;
	vec3 rgb = mix(fog_color.rgb, tip_color.rgb, end_focus * 0.36 + density * 0.10);
	COLOR = vec4(rgb, alpha);
}
"""

const TARGET_RING_SHADER := """
shader_type canvas_item;
render_mode unshaded, blend_add;

uniform vec4 ring_color : source_color = vec4(0.70, 0.96, 1.0, 0.58);
uniform vec4 mist_color : source_color = vec4(0.08, 0.42, 1.0, 0.24);
uniform float flow_speed = 1.65;
uniform float noise_strength = 0.48;
uniform float alpha_scale = 0.68;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float value_noise(vec2 p) {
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
	float result = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		result += value_noise(p) * amp;
		p = p * 2.04 + vec2(19.2, 7.7);
		amp *= 0.5;
	}
	return result;
}

void fragment() {
	float u = UV.x;
	float v = UV.y;
	float lateral = abs(v * 2.0 - 1.0);
	float edge_basis = clamp(1.0 - lateral, 0.0, 1.0);
	float end_fade = smoothstep(0.0, 0.045, u) * (1.0 - smoothstep(0.955, 1.0, u));

	float soft_line = pow(edge_basis, 0.58);
	float core_line = pow(edge_basis, 2.90);
	float flow_noise = fbm(vec2(u * 6.5 - TIME * flow_speed * 0.62, v * 3.8 + 11.0));
	float grain = fbm(vec2(u * 24.0 - TIME * flow_speed * 1.85 + flow_noise * 1.2, v * 8.0));

	float phase_a = fract(u * 1.35 - TIME * flow_speed * 0.82 + flow_noise * 0.10);
	float sweep_a = smoothstep(0.00, 0.18, phase_a) * (1.0 - smoothstep(0.28, 0.58, phase_a));
	float phase_b = fract(u * 2.80 - TIME * flow_speed * 0.54 + grain * 0.06 + 0.43);
	float sweep_b = smoothstep(0.00, 0.12, phase_b) * (1.0 - smoothstep(0.18, 0.38, phase_b));
	float electric = smoothstep(0.56, 0.94, grain) * noise_strength;
	float flow = sweep_a * 0.82 + sweep_b * 0.34 + electric * 0.18;

	float base_alpha = soft_line * 0.18 + core_line * 0.34;
	float flow_alpha = flow * (soft_line * 0.20 + core_line * 0.34);
	float alpha = clamp((base_alpha + flow_alpha) * alpha_scale * end_fade, 0.0, 0.74);
	vec3 base_rgb = mix(mist_color.rgb, ring_color.rgb, 0.58 + core_line * 0.22);
	vec3 rgb = base_rgb + ring_color.rgb * flow * 0.32;
	COLOR = vec4(rgb, alpha);
}
"""

@export var start_point := Vector2(320.0, 820.0)
@export var end_point := Vector2(1320.0, 340.0)
@export var start_width := 92.0
@export var end_width := 40.0
@export var arc_height := 150.0
@export var sample_count := 180
@export var flow_speed := 0.62
@export_range(0.0, 1.0, 0.01) var strip_alpha := 0.3
@export_range(0.0, 1.0, 0.01) var bridge_alpha := 0.0
@export_range(0.0, 1.0, 0.01) var start_alpha_scale := 0.22
@export_range(0.0, 1.0, 0.01) var end_alpha_scale := 1.0
@export_range(1.0, 4.0, 0.01) var mesh_padding := 1.9
@export_range(0.0, 1.0, 0.01) var noise_strength := 0.56
@export_range(0.0, 3.0, 0.01) var pulse_strength := 1.15
@export var fog_color := Color("145eea55")
@export var tip_color := Color("b3f5ffad")
@export var show_target_ring := true
@export var target_ring_radius := 20.0
@export var target_ring_width := 4.8
@export var target_ring_dot_radius := 0.0
@export_range(24.0, 150.0, 1.0) var target_ring_gap_degrees := 84.0
@export_range(0.0, 1.0, 0.01) var target_ring_alpha := 0.68
@export_range(0.70, 0.99, 0.01) var target_ring_tangent_sample := 0.95
@export_range(0.0, 1.0, 0.01) var target_ring_noise_strength := 0.48
@export_range(0.5, 4.0, 0.05) var target_ring_flow_speed_scale := 1.9
@export var target_ring_color := Color("b3f5ff")
@export var target_ring_mist_color := Color("145eea")

var _beam: MeshInstance2D
var _target_ring: MeshInstance2D
var _material: ShaderMaterial
var _target_ring_material: ShaderMaterial
var _elapsed := 0.0


func _ready() -> void:
	_build_beam()


func _process(delta: float) -> void:
	_elapsed += delta
	_update_material()
	_beam.mesh = _build_ribbon_mesh()
	_update_target_ring()
	queue_redraw()


func _draw() -> void:
	if show_target_ring:
		_draw_target_ring_base()


func _build_beam() -> void:
	_beam = MeshInstance2D.new()
	_beam.name = "FogRibbon"
	_beam.show_behind_parent = true
	add_child(_beam)
	var shader := Shader.new()
	shader.code = RIBBON_SHADER
	_material = ShaderMaterial.new()
	_material.shader = shader
	_beam.material = _material
	_update_material()
	_beam.mesh = _build_ribbon_mesh()
	_target_ring = MeshInstance2D.new()
	_target_ring.name = "TargetRing"
	_target_ring.z_index = 12
	var target_ring_shader := Shader.new()
	target_ring_shader.code = TARGET_RING_SHADER
	_target_ring_material = ShaderMaterial.new()
	_target_ring_material.shader = target_ring_shader
	_target_ring.material = _target_ring_material
	add_child(_target_ring)
	_update_target_ring()
	var marker_material := CanvasItemMaterial.new()
	marker_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = marker_material


func _draw_target_ring_base() -> void:
	var arc := _target_ring_arc_angles()
	var base := target_ring_color
	base.a = target_ring_alpha * 0.34
	draw_arc(end_point, target_ring_radius, arc.x, arc.y, 96, base, maxf(target_ring_width * 0.42, 1.0), true)
	if target_ring_dot_radius <= 0.0:
		return
	var dot := target_ring_color
	dot.a = target_ring_alpha * 0.36
	draw_circle(end_point, target_ring_dot_radius, dot)


func _update_target_ring() -> void:
	if _target_ring == null:
		return
	_target_ring.visible = show_target_ring
	if not show_target_ring:
		_target_ring.mesh = null
		return
	_update_target_ring_material()
	_target_ring.mesh = _build_target_ring_mesh()


func _update_target_ring_material() -> void:
	if _target_ring_material == null:
		return
	var mist := target_ring_mist_color
	mist.a = target_ring_alpha * 0.36
	var core := target_ring_color
	core.a = target_ring_alpha
	_target_ring_material.set_shader_parameter("ring_color", core)
	_target_ring_material.set_shader_parameter("mist_color", mist)
	_target_ring_material.set_shader_parameter("flow_speed", flow_speed * target_ring_flow_speed_scale)
	_target_ring_material.set_shader_parameter("noise_strength", target_ring_noise_strength)
	_target_ring_material.set_shader_parameter("alpha_scale", target_ring_alpha)


func _build_target_ring_mesh() -> ArrayMesh:
	var arc := _target_ring_arc_angles()
	var start_angle := arc.x
	var arc_span := arc.y - arc.x
	var segments := 84
	var inner_radius := maxf(target_ring_radius - target_ring_width * 0.5, 1.0)
	var outer_radius := target_ring_radius + target_ring_width * 0.5
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	for index in range(segments + 1):
		var u := float(index) / float(segments)
		var angle := start_angle + arc_span * u
		var direction := Vector2.RIGHT.rotated(angle)
		var inner := end_point + direction * inner_radius
		var outer := end_point + direction * outer_radius
		vertices.append(Vector3(inner.x, inner.y, 0.0))
		vertices.append(Vector3(outer.x, outer.y, 0.0))
		uvs.append(Vector2(u, 0.0))
		uvs.append(Vector2(u, 1.0))

		if index < segments:
			var base := index * 2
			indices.append_array(PackedInt32Array([
				base, base + 2, base + 1,
				base + 1, base + 2, base + 3,
			]))

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _target_ring_arc_angles() -> Vector2:
	var tangent := _end_tangent()
	var gap_center := (-tangent).angle()
	var gap_half := deg_to_rad(target_ring_gap_degrees) * 0.5
	var start_angle := gap_center + gap_half
	return Vector2(start_angle, start_angle + TAU - gap_half * 2.0)


func _end_tangent() -> Vector2:
	var sample_frame := _frame_at(clampf(target_ring_tangent_sample, 0.0, 0.99))
	var sample_point: Vector2 = sample_frame["point"]
	var tangent := (end_point - sample_point).normalized()
	if tangent == Vector2.ZERO:
		tangent = sample_frame["tangent"]
	return tangent


func _update_material() -> void:
	if _material == null:
		return
	_material.set_shader_parameter("fog_color", fog_color)
	_material.set_shader_parameter("tip_color", tip_color)
	_material.set_shader_parameter("flow_speed", flow_speed)
	_material.set_shader_parameter("strip_alpha", strip_alpha)
	_material.set_shader_parameter("bridge_alpha", bridge_alpha)
	_material.set_shader_parameter("start_alpha_scale", start_alpha_scale)
	_material.set_shader_parameter("end_alpha_scale", end_alpha_scale)
	_material.set_shader_parameter("mesh_padding", mesh_padding)
	_material.set_shader_parameter("noise_strength", noise_strength)
	_material.set_shader_parameter("pulse_strength", pulse_strength)


func _build_ribbon_mesh() -> ArrayMesh:
	var count := maxi(sample_count, 8)
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	for index in range(count):
		var t := float(index) / float(count - 1)
		var frame := _frame_at(t)
		var point: Vector2 = frame["point"]
		var normal: Vector2 = frame["normal"]
		var half_width := _beam_half_width(t) * mesh_padding
		var left := point - normal * half_width
		var right := point + normal * half_width
		vertices.append(Vector3(left.x, left.y, 0.0))
		vertices.append(Vector3(right.x, right.y, 0.0))
		uvs.append(Vector2(t, 0.0))
		uvs.append(Vector2(t, 1.0))

		if index < count - 1:
			var base := index * 2
			indices.append_array(PackedInt32Array([
				base, base + 2, base + 1,
				base + 1, base + 2, base + 3,
			]))

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _frame_at(t: float) -> Dictionary:
	var distance := maxf(start_point.distance_to(end_point), 1.0)
	var direction := (end_point - start_point) / distance
	var lift := Vector2.UP * clampf(arc_height, 20.0, 260.0)
	var side := Vector2(-direction.y, direction.x) * clampf(distance * 0.4, 16.0, 96.0)
	var c1 := start_point + direction * distance * 0.34 + lift * 0.72 + side * 0.16
	var c2 := end_point - direction * distance * 0.23 + lift * 0.26 - side * 0.08
	var point := _cubic_bezier(start_point, c1, c2, end_point, t)
	var tangent := _cubic_bezier_derivative(start_point, c1, c2, end_point, t).normalized()
	if tangent == Vector2.ZERO:
		tangent = direction
	return {
		"point": point,
		"tangent": tangent,
		"normal": Vector2(-tangent.y, tangent.x),
	}


func _beam_half_width(t: float) -> float:
	var taper := smoothstep(0.0, 1.0, t)
	var width := lerpf(start_width, end_width, taper)
	return width * 0.5


func _cubic_bezier(a: Vector2, b: Vector2, c: Vector2, d: Vector2, t: float) -> Vector2:
	var inv := 1.0 - t
	return a * inv * inv * inv + b * 3.0 * inv * inv * t + c * 3.0 * inv * t * t + d * t * t * t


func _cubic_bezier_derivative(a: Vector2, b: Vector2, c: Vector2, d: Vector2, t: float) -> Vector2:
	var inv := 1.0 - t
	return (b - a) * 3.0 * inv * inv + (c - b) * 6.0 * inv * t + (d - c) * 3.0 * t * t
