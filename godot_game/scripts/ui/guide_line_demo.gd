extends Control

@onready var guide_line := $GuideLine as CurveGuideLine

var _mouse_point := Vector2.ZERO
var _has_mouse := false
var _source_point := Vector2.ZERO
var _target_point := Vector2.ZERO
var _active_target_point := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	_mouse_point = get_viewport_rect().size * Vector2(0.70, 0.38)
	_configure_guide_line()
	_layout_points()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_inside_tree():
		_layout_points()
		queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var local := get_local_mouse_position()
		if Rect2(Vector2.ZERO, size).has_point(local):
			_has_mouse = true
			_mouse_point = local
			_layout_points()
			queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		_has_mouse = false
		_layout_points()
		queue_redraw()


func _draw() -> void:
	var view_size := get_viewport_rect().size
	_draw_memphis_background(view_size)
	_draw_culture_dish(view_size)
	_draw_slimes(view_size)
	_draw_card_hand(view_size)
	_draw_hud_stickers(view_size)


func _configure_guide_line() -> void:
	guide_line.sample_count = 13
	guide_line.dash_length = 27.0
	guide_line.dash_width = 12.5
	guide_line.arrow_length = 58.0
	guide_line.arrow_width = 44.0
	guide_line.outline_width = 5.0
	guide_line.bend_strength = 0.15
	guide_line.dash_color = Color("ffd431")
	guide_line.dash_alt_color = Color("ffef7c")
	guide_line.paper_color = Color("fff1d4")
	guide_line.outline_color = Color("11100d")
	guide_line.spark_color = Color("ffd431")


func _layout_points() -> void:
	if guide_line == null:
		return
	var view_size := get_viewport_rect().size
	var scale := _ui_scale(view_size)
	var dish_center := _dish_center(view_size)
	var dish_radius := _dish_radius(view_size)
	_source_point = dish_center + Vector2(dish_radius.x * 0.03, -dish_radius.y * 0.06)
	_target_point = dish_center + Vector2(dish_radius.x * 0.34, dish_radius.y * 0.23)
	_active_target_point = _mouse_point if _has_mouse else _target_point

	var start := _source_point + Vector2(82.0, 8.0) * scale
	var end := _active_target_point + Vector2(-34.0, -8.0) * scale
	guide_line.start_point = start
	guide_line.end_point = end
	guide_line.arc_height = clampf((start.y - end.y) * 0.10 + 72.0 * scale, 36.0 * scale, 126.0 * scale)
	guide_line.dash_length = 27.0 * scale
	guide_line.dash_width = 12.5 * scale
	guide_line.arrow_length = 58.0 * scale
	guide_line.arrow_width = 44.0 * scale
	guide_line.outline_width = 5.0 * scale
	guide_line.shadow_offset = Vector2(7.0, 7.0) * scale
	guide_line.refresh()


func _ui_scale(view_size: Vector2) -> float:
	return clampf(minf(view_size.x / 1920.0, view_size.y / 1080.0), 0.58, 1.25)


func _dish_center(view_size: Vector2) -> Vector2:
	return view_size * Vector2(0.54, 0.43)


func _dish_radius(view_size: Vector2) -> Vector2:
	return Vector2(view_size.x * 0.31, view_size.y * 0.30)


func _draw_memphis_background(view_size: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, view_size), Color("10b8ad"), true)
	draw_rect(Rect2(Vector2(view_size.x * 0.70, 0.0), Vector2(view_size.x * 0.34, view_size.y)), Color("f03b8d"), true)
	draw_rect(Rect2(Vector2(0.0, view_size.y * 0.38), Vector2(view_size.x * 0.34, view_size.y * 0.22)), Color("f8f0df"), true)

	_draw_checker_strip(view_size * Vector2(0.05, 0.46), 42.0 * _ui_scale(view_size), 10, 3, -0.33)
	_draw_checker_strip(view_size * Vector2(0.84, 0.20), 34.0 * _ui_scale(view_size), 7, 3, 0.27)
	_draw_triangle(PackedVector2Array([
		view_size * Vector2(0.60, 0.02),
		view_size * Vector2(0.64, 0.14),
		view_size * Vector2(0.56, 0.14),
	]), Color("ffd431"))
	_draw_triangle(PackedVector2Array([
		view_size * Vector2(0.91, 0.72),
		view_size * Vector2(0.97, 0.86),
		view_size * Vector2(0.85, 0.86),
	]), Color("ffd431"))
	_draw_triangle(PackedVector2Array([
		view_size * Vector2(0.34, 0.30),
		view_size * Vector2(0.41, 0.42),
		view_size * Vector2(0.30, 0.43),
	]), Color("ef2f89"))

	draw_circle(view_size * Vector2(0.15, 0.50), 56.0 * _ui_scale(view_size), Color("f03b8d"))
	draw_circle(view_size * Vector2(0.96, 0.82), 92.0 * _ui_scale(view_size), Color("f03b8d"))
	draw_circle(view_size * Vector2(0.11, 0.17), 38.0 * _ui_scale(view_size), Color("ffd431"))

	for index in range(118):
		var x := fposmod(float(index) * 137.0 + 23.0, view_size.x)
		var y := fposmod(float(index) * 83.0 + 41.0, view_size.y)
		var angle := fposmod(float(index) * 0.78, TAU)
		var length := 13.0 + fposmod(float(index) * 2.7, 12.0)
		var center := Vector2(x, y)
		var dir := Vector2.RIGHT.rotated(angle)
		var color := Color("062f3260") if index % 3 != 0 else Color("f8f0df88")
		draw_line(center - dir * length * 0.5, center + dir * length * 0.5, color, 4.0, true)

	for index in range(72):
		var x := fposmod(float(index) * 59.0 + view_size.x * 0.75, view_size.x)
		var y := fposmod(float(index) * 47.0 + 13.0, view_size.y)
		var radius := 2.2 + fposmod(float(index) * 0.7, 3.0)
		draw_circle(Vector2(x, y), radius, Color("11100d88"))


func _draw_culture_dish(view_size: Vector2) -> void:
	var center := _dish_center(view_size)
	var radius := _dish_radius(view_size)
	_draw_ellipse(center + Vector2(16.0, 20.0) * _ui_scale(view_size), radius * 1.05, Color("00000055"))
	_draw_ellipse(center, radius * 1.07, Color("10100e"))
	_draw_ellipse(center, radius * 1.035, Color("f0cfbd"))
	_draw_ellipse(center, radius, Color("9fe3ddcc"))
	_draw_ellipse(center + Vector2(-radius.x * 0.04, -radius.y * 0.12), radius * Vector2(0.82, 0.68), Color("dff8ef66"))

	for row in range(17):
		for col in range(34):
			var point := center - radius * Vector2(0.78, 0.55) + Vector2(float(col) * radius.x * 0.046, float(row) * radius.y * 0.060)
			var local := (point - center) / radius
			if local.length() > 0.90:
				continue
			var alpha := lerpf(0.06, 0.23, float(col) / 33.0)
			draw_circle(point, 2.2 + float((col + row) % 3), Color(0.02, 0.12, 0.12, alpha))

	_draw_ellipse(center + Vector2(-radius.x * 0.30, -radius.y * 0.28), Vector2(24.0, 13.0) * _ui_scale(view_size), Color("188f8088"))
	_draw_ellipse(center + Vector2( radius.x * 0.17,  radius.y * 0.34), Vector2(18.0, 10.0) * _ui_scale(view_size), Color("188f8080"))
	_draw_ellipse(center + Vector2( radius.x * 0.43, -radius.y * 0.19), Vector2(30.0, 12.0) * _ui_scale(view_size), Color("188f8088"))


func _draw_slimes(view_size: Vector2) -> void:
	var scale := _ui_scale(view_size)
	var dish_center := _dish_center(view_size)
	var dish_radius := _dish_radius(view_size)

	_draw_slime(dish_center + Vector2(-dish_radius.x * 0.32, -dish_radius.y * 0.31), 0.70 * scale, false)
	_draw_status_badge(dish_center + Vector2(-dish_radius.x * 0.32, -dish_radius.y * 0.56), "光合", Color("80c94a"), scale)
	_draw_slime(dish_center + Vector2(-dish_radius.x * 0.45, dish_radius.y * 0.12), 0.52 * scale, false)
	_draw_slime(dish_center + Vector2(-dish_radius.x * 0.02, dish_radius.y * 0.36), 0.54 * scale, false)
	_draw_slime(dish_center + Vector2(dish_radius.x * 0.50, -dish_radius.y * 0.25), 0.55 * scale, false)
	_draw_status_badge(dish_center + Vector2(dish_radius.x * 0.56, -dish_radius.y * 0.43), "寄生", Color("d94a58"), scale)
	_draw_slime(_source_point, 1.18 * scale, true)
	_draw_status_badge(_source_point + Vector2(-8.0, -92.0) * scale, "韧性", Color("d94a58"), scale)

	_draw_burst(_active_target_point + Vector2(6.0, 10.0) * scale, 68.0 * scale, Color("ffd431"))
	_draw_slime(_active_target_point, 0.82 * scale, false)


func _draw_card_hand(view_size: Vector2) -> void:
	var scale := _ui_scale(view_size)
	var card_size := Vector2(220.0, 308.0) * scale
	var center_y := view_size.y - 142.0 * scale
	var gap := 184.0 * scale
	var start_x := view_size.x * 0.50 - gap * 2.0
	var names := ["分裂", "甘露", "吞噬", "喂食", "萌芽"]
	var costs := ["1", "1", "2", "1", "1"]
	var colors := [Color("11b6aa"), Color("168db7"), Color("f03b8d"), Color("ffd431"), Color("0a9e87")]

	for index in range(names.size()):
		var center := Vector2(start_x + float(index) * gap, center_y + absf(float(index) - 2.0) * 18.0 * scale)
		var rotation := deg_to_rad((float(index) - 2.0) * 4.0)
		var selected := index == 2
		_draw_pop_card(center, card_size * (1.10 if selected else 1.0), rotation, names[index], costs[index], colors[index], selected)


func _draw_hud_stickers(view_size: Vector2) -> void:
	var scale := _ui_scale(view_size)
	_draw_panel(Rect2(Vector2(34.0, 34.0) * scale, Vector2(260.0, 110.0) * scale), Color("fff1d4"), 8.0 * scale, Color("11100d"), 5.0 * scale)
	_draw_panel(Rect2(Vector2(34.0, 34.0) * scale, Vector2(96.0, 34.0) * scale), Color("f03b8d"), 0.0, Color("11100d"), 4.0 * scale)
	_draw_text("目标", Vector2(56.0, 61.0) * scale, int(25.0 * scale), Color("11100d"), false)
	_draw_text("25", Vector2(68.0, 128.0) * scale, int(70.0 * scale), Color("11100d"), false)
	_draw_ellipse(Vector2(215.0, 92.0) * scale, Vector2(28.0, 38.0) * scale, Color("f6f4de"))
	_draw_ellipse(Vector2(215.0, 103.0) * scale, Vector2(20.0, 26.0) * scale, Color("22b89d"))

	var round_rect := Rect2(Vector2(view_size.x - 318.0 * scale, 42.0 * scale), Vector2(260.0, 78.0) * scale)
	_draw_panel(round_rect, Color("fff1d4"), 0.0, Color("11100d"), 5.0 * scale)
	_draw_text("第 3 轮", round_rect.position + Vector2(62.0, 55.0) * scale, int(38.0 * scale), Color("11100d"), false)

	var button_rect := Rect2(Vector2(view_size.x - 330.0 * scale, view_size.y * 0.49), Vector2(250.0, 92.0) * scale)
	_draw_panel(_offset_rect(button_rect, Vector2(9.0, 9.0) * scale), Color("11100d"), 0.0, Color("11100d"), 0.0)
	_draw_panel(button_rect, Color("f03b8d"), 0.0, Color("fff1d4"), 7.0 * scale)
	_draw_text("结束回合", button_rect.position + Vector2(42.0, 57.0) * scale, int(34.0 * scale), Color("11100d"), false)


func _draw_pop_card(center: Vector2, card_size: Vector2, rotation: float, title: String, cost: String, color: Color, selected: bool) -> void:
	draw_set_transform(center, rotation, Vector2.ONE)
	var rect := Rect2(-card_size * 0.5, card_size)
	var border := 6.0 * card_size.x / 220.0
	var shadow := Vector2(10.0, 12.0) * card_size.x / 220.0
	_draw_panel(_offset_rect(rect.grow(7.0), shadow), Color("00000088"), 8.0, Color("00000000"), 0.0)
	_draw_panel(rect.grow(8.0 if selected else 4.0), Color("fff8e8"), 7.0, Color("11100d"), border)
	_draw_panel(rect, Color("fff1d4"), 6.0, Color("11100d"), border * 0.62)
	_draw_panel(Rect2(rect.position + Vector2(15.0, 54.0) * card_size.x / 220.0, Vector2(card_size.x - 30.0, card_size.y * 0.48)), color, 0.0, Color("11100d"), border * 0.42)

	_draw_triangle(PackedVector2Array([
		rect.position + Vector2(card_size.x * 0.18, card_size.y * 0.22),
		rect.position + Vector2(card_size.x * 0.88, card_size.y * 0.23),
		rect.position + Vector2(card_size.x * 0.32, card_size.y * 0.62),
	]), Color("ffd431"))
	for dot_index in range(26):
		var x: float = rect.position.x + card_size.x * 0.18 + fposmod(float(dot_index) * 31.0, card_size.x * 0.62)
		var y: float = rect.position.y + card_size.y * 0.26 + floorf(float(dot_index) / 6.0) * 18.0
		draw_circle(Vector2(x, y), 2.4, Color("11100d55"))

	_draw_slime(Vector2(0.0, -card_size.y * 0.05), card_size.x / 420.0, false, false)
	_draw_panel(Rect2(rect.position + Vector2(18.0, 12.0) * card_size.x / 220.0, Vector2(50.0, 50.0) * card_size.x / 220.0), Color("23c9a6"), 22.0, Color("11100d"), border * 0.44)
	_draw_text(cost, rect.position + Vector2(34.0, 51.0) * card_size.x / 220.0, int(31.0 * card_size.x / 220.0), Color("11100d"), false)
	_draw_text(title, rect.position + Vector2(88.0, 47.0) * card_size.x / 220.0, int(27.0 * card_size.x / 220.0), Color("11100d"), false)
	_draw_text("生成 2 个小史莱姆" if title == "分裂" else "选择一个目标", rect.position + Vector2(28.0, card_size.y - 55.0) * card_size.x / 220.0, int(17.0 * card_size.x / 220.0), Color("11100d"), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_slime(center: Vector2, scale: float, big: bool, draw_face: bool = true) -> void:
	var body := Color("2cc49b") if big else Color("4acb8c")
	_draw_slime_shape(center + Vector2(8.0, 10.0) * scale, scale, Color("00000066"), 1.13)
	_draw_slime_shape(center, scale, Color("fff4dc"), 1.17)
	_draw_slime_shape(center, scale, Color("16654d"), 1.07)
	_draw_slime_shape(center, scale, body, 1.0)

	_draw_ellipse(center + Vector2(-24.0, -28.0) * scale, Vector2(22.0, 11.0) * scale, Color("dffff0aa"))
	_draw_ellipse(center + Vector2(18.0, 12.0) * scale, Vector2(16.0, 10.0) * scale, Color("1b8c6b66"))
	_draw_ellipse(center + Vector2(-35.0, 17.0) * scale, Vector2(13.0, 8.0) * scale, Color("7ee4b766"))

	if not draw_face:
		return
	draw_circle(center + Vector2(-18.0, -8.0) * scale, 7.0 * scale, Color("10100d"))
	draw_circle(center + Vector2(18.0, -8.0) * scale, 7.0 * scale, Color("10100d"))
	if big:
		_draw_ellipse(center + Vector2(0.0, 16.0) * scale, Vector2(16.0, 22.0) * scale, Color("10100d"))
	else:
		draw_line(center + Vector2(-7.0, 10.0) * scale, center + Vector2(7.0, 13.0) * scale, Color("10100d"), 3.0 * scale, true)


func _draw_slime_shape(center: Vector2, scale: float, color: Color, inflate: float) -> void:
	_draw_ellipse(center + Vector2(0.0, 16.0) * scale, Vector2(66.0, 31.0) * scale * inflate, color)
	_draw_ellipse(center + Vector2(-27.0, 6.0) * scale, Vector2(32.0, 27.0) * scale * inflate, color)
	_draw_ellipse(center + Vector2(24.0, 4.0) * scale, Vector2(37.0, 31.0) * scale * inflate, color)
	_draw_ellipse(center + Vector2(1.0, -14.0) * scale, Vector2(54.0, 44.0) * scale * inflate, color)


func _draw_status_badge(center: Vector2, text: String, icon_color: Color, scale: float) -> void:
	var rect := Rect2(center + Vector2(-54.0, -20.0) * scale, Vector2(116.0, 40.0) * scale)
	_draw_panel(_offset_rect(rect, Vector2(5.0, 5.0) * scale), Color("00000066"), 17.0 * scale, Color("00000000"), 0.0)
	_draw_panel(rect, Color("11100d"), 17.0 * scale, Color("fff1d4"), 3.5 * scale)
	draw_circle(rect.position + Vector2(22.0, 20.0) * scale, 15.0 * scale, icon_color)
	_draw_text(text, rect.position + Vector2(46.0, 27.0) * scale, int(22.0 * scale), Color("fff1d4"), false)


func _draw_burst(center: Vector2, radius: float, color: Color) -> void:
	var points := PackedVector2Array()
	for index in range(16):
		var angle := -PI * 0.5 + float(index) / 16.0 * TAU
		var r := radius if index % 2 == 0 else radius * 0.52
		points.append(center + Vector2.RIGHT.rotated(angle) * r)
	draw_colored_polygon(_offset_points(points, Vector2(8.0, 8.0) * radius / 68.0), Color("00000066"))
	draw_colored_polygon(points, color)


func _draw_checker_strip(origin: Vector2, cell: float, columns: int, rows: int, rotation: float) -> void:
	draw_set_transform(origin, rotation, Vector2.ONE)
	var rect := Rect2(Vector2.ZERO, Vector2(float(columns) * cell, float(rows) * cell))
	draw_rect(rect.grow(cell * 0.16), Color("11100d"), true)
	for row in range(rows):
		for column in range(columns):
			var color := Color("11100d") if (row + column) % 2 == 0 else Color("fff1d4")
			draw_rect(Rect2(Vector2(float(column) * cell, float(row) * cell), Vector2.ONE * cell), color, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_triangle(points: PackedVector2Array, color: Color) -> void:
	draw_colored_polygon(_offset_points(points, Vector2(7.0, 7.0)), Color("00000055"))
	draw_colored_polygon(_offset_polygon_radial(points, _polygon_center(points), 5.0), Color("11100d"))
	draw_colored_polygon(points, color)


func _draw_ellipse(center: Vector2, radius: Vector2, color: Color, segments: int = 64) -> void:
	var points := PackedVector2Array()
	for index in range(segments):
		var angle := float(index) / float(segments) * TAU
		points.append(center + Vector2(cos(angle) * radius.x, sin(angle) * radius.y))
	draw_colored_polygon(points, color)


func _draw_panel(rect: Rect2, fill: Color, radius: float, border_color: Color, border_width: float) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	var corner := int(maxf(radius, 0.0))
	style.corner_radius_top_left = corner
	style.corner_radius_top_right = corner
	style.corner_radius_bottom_left = corner
	style.corner_radius_bottom_right = corner
	var border := int(maxf(border_width, 0.0))
	style.border_width_left = border
	style.border_width_top = border
	style.border_width_right = border
	style.border_width_bottom = border
	style.border_color = border_color
	draw_style_box(style, rect)


func _offset_rect(rect: Rect2, offset: Vector2) -> Rect2:
	return Rect2(rect.position + offset, rect.size)


func _draw_text(text: String, position: Vector2, font_size: int, color: Color, shadow: bool = true) -> void:
	var font := get_theme_default_font()
	if shadow:
		draw_string(font, position + Vector2(3.0, 3.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Color("000000aa"))
	draw_string(font, position, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)


func _polygon_center(points: PackedVector2Array) -> Vector2:
	var center := Vector2.ZERO
	for point in points:
		center += point
	return center / maxf(float(points.size()), 1.0)


func _offset_points(points: PackedVector2Array, offset: Vector2) -> PackedVector2Array:
	var result := PackedVector2Array()
	for point in points:
		result.append(point + offset)
	return result


func _offset_polygon_radial(points: PackedVector2Array, center: Vector2, amount: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	for point in points:
		var direction := (point - center).normalized()
		if direction == Vector2.ZERO:
			direction = Vector2.RIGHT
		result.append(point + direction * amount)
	return result
