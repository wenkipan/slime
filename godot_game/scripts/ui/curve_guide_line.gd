extends Node2D
class_name CurveGuideLine

@export var start_point := Vector2(320.0, 820.0)
@export var end_point := Vector2(1320.0, 340.0)
@export var arc_height := 120.0
@export var bend_strength := 0.18
@export var sample_count := 15
@export var dash_length := 28.0
@export var dash_width := 13.0
@export var arrow_length := 58.0
@export var arrow_width := 44.0
@export var outline_width := 5.0
@export var shadow_offset := Vector2(7.0, 7.0)
@export var dash_color := Color("ffd330")
@export var dash_alt_color := Color("ffef7d")
@export var outline_color := Color("120f0d")
@export var paper_color := Color("fff3d8")
@export var shadow_color := Color("00000088")
@export var spark_color := Color("ffd330")

var _dash_lines: Array = []


func _ready() -> void:
	refresh()


func refresh() -> void:
	_sync_line_nodes()
	queue_redraw()


func _draw() -> void:
	if start_point.distance_to(end_point) < 4.0:
		return
	_draw_lightning_at(0.54, 0.78)
	_draw_arrow_head()
	_draw_lightning_at(0.88, 0.52)


func _sync_line_nodes() -> void:
	var count := maxi(sample_count, 5)
	_ensure_line_count(count)
	var visible := start_point.distance_to(end_point) >= 4.0

	for index in range(_dash_lines.size()):
		var line_set: Dictionary = _dash_lines[index]
		for line in line_set.values():
			line.visible = visible
		if not visible:
			continue

		var t := 0.08 + float(index) / float(count - 1) * 0.74
		var frame := _frame_at(t)
		var center: Vector2 = frame["point"]
		var tangent: Vector2 = frame["tangent"]
		var length := dash_length * lerpf(0.74, 1.15, smoothstep(0.0, 1.0, t))
		var width := dash_width * lerpf(0.86, 1.08, smoothstep(0.0, 1.0, t))

		_set_dash_layer(line_set["shadow"], center + shadow_offset, tangent, length, width + outline_width * 3.8, shadow_color)
		_set_dash_layer(line_set["outline"], center, tangent, length, width + outline_width * 3.8, outline_color)
		_set_dash_layer(line_set["paper"], center, tangent, length, width + outline_width * 1.4, paper_color)
		_set_dash_layer(line_set["core"], center, tangent, length, width, dash_color if index % 2 == 0 else dash_alt_color)


func _ensure_line_count(count: int) -> void:
	while _dash_lines.size() < count:
		var index := _dash_lines.size()
		_dash_lines.append({
			"shadow": _make_line("Dash%02dShadow" % index, 0),
			"outline": _make_line("Dash%02dOutline" % index, 1),
			"paper": _make_line("Dash%02dPaper" % index, 2),
			"core": _make_line("Dash%02dCore" % index, 3),
		})

	while _dash_lines.size() > count:
		var line_set: Dictionary = _dash_lines.pop_back()
		for line in line_set.values():
			line.queue_free()


func _make_line(line_name: String, layer: int) -> Line2D:
	var line := Line2D.new()
	line.name = line_name
	line.z_index = layer
	line.antialiased = true
	line.begin_cap_mode = Line2D.LINE_CAP_BOX
	line.end_cap_mode = Line2D.LINE_CAP_BOX
	line.joint_mode = Line2D.LINE_JOINT_SHARP
	add_child(line)
	return line


func _set_dash_layer(line: Line2D, center: Vector2, tangent: Vector2, length: float, width: float, color: Color) -> void:
	var dir := tangent.normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	line.width = maxf(width, 1.0)
	line.default_color = color
	line.points = PackedVector2Array([
		center - dir * length * 0.5,
		center + dir * length * 0.5,
	])


func _draw_arrow_head() -> void:
	var frame := _frame_at(0.985)
	var tangent: Vector2 = frame["tangent"]
	if tangent == Vector2.ZERO:
		tangent = (end_point - start_point).normalized()

	var shadow := _arrow_points(end_point + shadow_offset, tangent, arrow_length + outline_width * 2.4, arrow_width + outline_width * 2.2)
	draw_colored_polygon(shadow, shadow_color)

	var outline := _arrow_points(end_point, tangent, arrow_length + outline_width * 2.1, arrow_width + outline_width * 2.1)
	draw_colored_polygon(outline, outline_color)

	var paper := _arrow_points(end_point, tangent, arrow_length + outline_width * 0.84, arrow_width + outline_width * 0.84)
	draw_colored_polygon(paper, paper_color)

	var fill := _arrow_points(end_point, tangent, arrow_length, arrow_width)
	draw_colored_polygon(fill, dash_color)

	var dir := tangent.normalized()
	var normal := Vector2(-dir.y, dir.x)
	var shine := PackedVector2Array([
		end_point - dir * arrow_length * 0.30 + normal * arrow_width * 0.10,
		end_point - dir * arrow_length * 0.62 + normal * arrow_width * 0.23,
		end_point - dir * arrow_length * 0.52 + normal * arrow_width * 0.08,
	])
	draw_colored_polygon(shine, Color("fff7b0aa"))


func _draw_lightning_at(t: float, scale: float) -> void:
	var frame := _frame_at(clampf(t, 0.02, 0.98))
	var center: Vector2 = frame["point"]
	var tangent: Vector2 = frame["tangent"]
	var normal: Vector2 = frame["normal"]
	center += normal * dash_width * 2.0
	var angle := tangent.angle() + 0.64
	var local := [
		Vector2(-18.0, -20.0),
		Vector2(1.0, -4.0),
		Vector2(-5.0, -1.0),
		Vector2(18.0, 20.0),
		Vector2(-2.0, 4.0),
		Vector2(4.0, 1.0),
	]
	var points := PackedVector2Array()
	for point in local:
		points.append(center + point.rotated(angle) * scale)

	draw_polyline(_offset_points(points, shadow_offset * 0.55), Color("00000066"), maxf(outline_width * 2.8, 1.0), true)
	draw_polyline(points, outline_color, maxf(outline_width * 2.0, 1.0), true)
	draw_polyline(points, spark_color, maxf(outline_width * 0.95, 1.0), true)


func _frame_at(t: float) -> Dictionary:
	var controls := _control_points()
	var a: Vector2 = controls[0]
	var b: Vector2 = controls[1]
	var c: Vector2 = controls[2]
	var d: Vector2 = controls[3]
	var point := _cubic_bezier(a, b, c, d, t)
	var tangent := _cubic_bezier_derivative(a, b, c, d, t).normalized()
	if tangent == Vector2.ZERO:
		tangent = (end_point - start_point).normalized()
	if tangent == Vector2.ZERO:
		tangent = Vector2.RIGHT
	return {
		"point": point,
		"tangent": tangent,
		"normal": Vector2(-tangent.y, tangent.x),
	}


func _control_points() -> Array:
	var distance := maxf(start_point.distance_to(end_point), 1.0)
	var direction := (end_point - start_point) / distance
	var side := Vector2(-direction.y, direction.x) * distance * bend_strength
	var lift := Vector2.UP * clampf(arc_height, 8.0, 260.0)
	var c1 := start_point + direction * distance * 0.33 + lift * 0.78 + side
	var c2 := end_point - direction * distance * 0.24 + lift * 0.26 - side * 0.46
	return [start_point, c1, c2, end_point]


func _arrow_points(tip: Vector2, tangent: Vector2, length: float, width: float) -> PackedVector2Array:
	var dir := tangent.normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	var normal := Vector2(-dir.y, dir.x)
	var base := tip - dir * length
	var shoulder := tip - dir * length * 0.70
	var notch := tip - dir * length * 0.48
	return PackedVector2Array([
		tip,
		shoulder + normal * width * 0.50,
		base + normal * width * 0.28,
		notch,
		base - normal * width * 0.28,
		shoulder - normal * width * 0.50,
	])


func _offset_points(points: PackedVector2Array, offset: Vector2) -> PackedVector2Array:
	var result := PackedVector2Array()
	for point in points:
		result.append(point + offset)
	return result


func _cubic_bezier(a: Vector2, b: Vector2, c: Vector2, d: Vector2, t: float) -> Vector2:
	var inv := 1.0 - t
	return a * inv * inv * inv + b * 3.0 * inv * inv * t + c * 3.0 * inv * t * t + d * t * t * t


func _cubic_bezier_derivative(a: Vector2, b: Vector2, c: Vector2, d: Vector2, t: float) -> Vector2:
	var inv := 1.0 - t
	return (b - a) * 3.0 * inv * inv + (c - b) * 6.0 * inv * t + (d - c) * 3.0 * t * t
