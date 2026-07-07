@tool
extends Control

const CARD_SIZE := Vector2(224.0, 326.0)
const CARD_RADIUS := 18.0

const INK := Color("11110e")
const PAPER := Color("fff4dd")
const TEAL := Color("00bfa6")
const DEEP_TEAL := Color("008b86")
const PINK := Color("f33283")
const YELLOW := Color("f7cf3a")
const SLIME := Color("45d19f")
const SLIME_DARK := Color("1f997d")

var _elapsed := 0.0
var _cards: Array[Dictionary] = [
	{
		"cost": "1",
		"title": "分裂",
		"art": "split",
		"accent": TEAL,
		"lines": [
			[
				{"text": "生成 ", "color": INK},
				{"text": "2", "color": PINK},
				{"text": " 个小史莱姆。", "color": INK},
			],
		],
	},
	{
		"cost": "1",
		"title": "甘露",
		"art": "nectar",
		"accent": DEEP_TEAL,
		"lines": [
			[
				{"text": "为所有友方恢复", "color": INK},
			],
			[
				{"text": "4", "color": PINK},
				{"text": " 点生命。", "color": INK},
			],
		],
	},
	{
		"cost": "2",
		"title": "吞噬",
		"art": "devour",
		"accent": PINK,
		"lines": [
			[
				{"text": "对一个敌方造成", "color": INK},
			],
			[
				{"text": "7", "color": PINK},
				{"text": " 点伤害。", "color": INK},
			],
		],
	},
	{
		"cost": "1",
		"title": "喂食",
		"art": "feed",
		"accent": YELLOW,
		"lines": [
			[
				{"text": "使一个友方获得", "color": INK},
			],
			[
				{"text": "3", "color": PINK},
				{"text": " 点力量。", "color": INK},
			],
		],
	},
	{
		"cost": "1",
		"title": "萌芽",
		"art": "sprout",
		"accent": TEAL,
		"lines": [
			[
				{"text": "为一个友方附加", "color": INK},
			],
			[
				{"text": "2", "color": PINK},
				{"text": " 层 ", "color": INK},
				{"text": "光合作用", "color": DEEP_TEAL},
				{"text": "。", "color": INK},
			],
		],
	},
]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	_update_process_state()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_update_process_state()
	if what == NOTIFICATION_RESIZED and is_inside_tree():
		queue_redraw()


func _process(delta: float) -> void:
	_elapsed += delta
	queue_redraw()


func _draw() -> void:
	var view_size := get_viewport_rect().size
	var font := get_theme_default_font()
	if font == null:
		return

	_draw_table(view_size)
	_draw_card_row(view_size, font)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _update_process_state() -> void:
	set_process(is_visible_in_tree())


func _draw_card_row(view_size: Vector2, font: Font) -> void:
	var scale := clampf(minf(view_size.x / 1180.0, view_size.y / 560.0), 0.34, 1.52)
	var gap := CARD_SIZE.x * 0.78 * scale
	var center_x := view_size.x * 0.5 - gap * 2.0
	var base_y := view_size.y * 0.53
	var rotations := [-0.105, -0.045, 0.015, 0.055, 0.105]

	for i in range(_cards.size()):
		var card_center := Vector2(
			center_x + float(i) * gap,
			base_y + absf(float(i) - 2.0) * 13.0 * scale + sin(_elapsed * 0.9 + float(i)) * 2.6 * scale
		)
		draw_set_transform(card_center, rotations[i], Vector2.ONE * scale)
		_draw_card(_cards[i], font, i)


func _draw_card(data: Dictionary, font: Font, index: int) -> void:
	var rect := Rect2(-CARD_SIZE * 0.5, CARD_SIZE)
	var body := rect.grow(-8.0)

	_draw_round_rect(Rect2(rect.position + Vector2(10.0, 13.0), rect.size), CARD_RADIUS, Color("03030288"))
	_draw_round_rect(rect, CARD_RADIUS, INK)
	_draw_round_rect(body, CARD_RADIUS - 7.0, PAPER)
	_draw_paper_dots(body.grow(-4.0), Color("8c6b4536"), 7, 1.1)

	var header_rect := Rect2(body.position + Vector2(12.0, 10.0), Vector2(body.size.x - 24.0, 39.0))
	_draw_round_rect(header_rect, 8.0, Color("fff8e9"))
	draw_line(
		header_rect.position + Vector2(0.0, header_rect.size.y),
		header_rect.end - Vector2(0.0, header_rect.size.y),
		INK,
		3.0,
		true
	)
	var title_rect := Rect2(header_rect.position + Vector2(29.0, -1.0), header_rect.size - Vector2(32.0, 0.0))
	_draw_centered_text(font, str(data.get("title", "")), title_rect, 22, INK)

	var art_rect := Rect2(body.position + Vector2(14.0, 57.0), Vector2(body.size.x - 28.0, 138.0))
	_draw_art_panel(art_rect, str(data.get("art", "split")), data.get("accent", TEAL), index)

	var text_rect := Rect2(body.position + Vector2(20.0, 210.0), Vector2(body.size.x - 40.0, 66.0))
	_draw_effect_box(text_rect, data.get("lines", []), font)

	_draw_bottom_marks(body)
	_draw_cost_bubble(body.position + Vector2(30.0, 25.0), str(data.get("cost", "1")), font, data.get("accent", TEAL))
	_draw_star(body.end - Vector2(24.0, 24.0), 14.0, 6.0, Color("ffdf57"), INK)


func _draw_table(view_size: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, view_size), Color("efd6c2"), true)

	var spacing := 34
	for x in range(-spacing, int(view_size.x) + spacing, spacing):
		draw_line(Vector2(float(x), 0.0), Vector2(float(x) + view_size.y * 0.18, view_size.y), Color("6c564038"), 1.0, true)
	for y in range(-spacing, int(view_size.y) + spacing, spacing):
		draw_line(Vector2(0.0, float(y)), Vector2(view_size.x, float(y) + view_size.x * 0.07), Color("6c56402c"), 1.0, true)

	_draw_filled_poly([
		Vector2(0.0, 0.0),
		Vector2(view_size.x * 0.18, 0.0),
		Vector2(view_size.x * 0.05, view_size.y),
		Vector2(0.0, view_size.y),
	], Color("062f34"), Color.TRANSPARENT, 0.0)
	_draw_filled_poly([
		Vector2(view_size.x * 0.72, 0.0),
		Vector2(view_size.x, view_size.y * 0.10),
		Vector2(view_size.x, view_size.y),
		Vector2(view_size.x * 0.90, view_size.y),
	], Color("062f34"), Color.TRANSPARENT, 0.0)
	_draw_filled_poly([
		Vector2(view_size.x * 0.64, 0.0),
		Vector2(view_size.x * 0.86, 0.0),
		Vector2(view_size.x * 0.74, view_size.y * 0.32),
	], PINK, Color.TRANSPARENT, 0.0)
	_draw_filled_poly([
		Vector2(view_size.x * 0.02, view_size.y * 0.78),
		Vector2(view_size.x * 0.26, view_size.y),
		Vector2(0.0, view_size.y),
	], PINK, Color.TRANSPARENT, 0.0)
	_draw_filled_poly([
		Vector2(view_size.x * 0.93, view_size.y * 0.68),
		Vector2(view_size.x, view_size.y * 0.58),
		Vector2(view_size.x, view_size.y * 0.84),
	], YELLOW, Color.TRANSPARENT, 0.0)
	_draw_halftone(Rect2(Vector2.ZERO, view_size), Color("11110e18"), 18, 2.2)
	draw_rect(Rect2(Vector2.ZERO, view_size), Color("00000018"), true)


func _draw_art_panel(rect: Rect2, art_key: String, accent: Color, index: int) -> void:
	draw_rect(rect.grow(4.0), INK, true)
	var inner := rect.grow(-3.0)
	draw_rect(inner, accent.darkened(0.08), true)
	_draw_pop_background(inner, accent, index)

	match art_key:
		"split":
			_draw_slime(inner.position + Vector2(74.0, 91.0), 70.0, 58.0, 0.0, false)
			_draw_slime(inner.position + Vector2(126.0, 95.0), 51.0, 45.0, 0.8, false)
		"nectar":
			_draw_plate(inner.position + Vector2(100.0, 103.0), Vector2(88.0, 21.0))
			_draw_goblet(inner.position + Vector2(101.0, 72.0))
		"devour":
			_draw_slime(inner.position + Vector2(104.0, 86.0), 104.0, 85.0, -0.6, true)
			_draw_slime(inner.position + Vector2(134.0, 103.0), 43.0, 38.0, 0.4, false)
		"feed":
			_draw_chicken_icon(inner.position + Vector2(42.0, 42.0))
			_draw_fork(inner.position + Vector2(142.0, 35.0))
			_draw_slime(inner.position + Vector2(100.0, 97.0), 82.0, 62.0, 0.2, false)
		"sprout":
			_draw_slime(inner.position + Vector2(102.0, 99.0), 86.0, 55.0, 0.0, false)
			_draw_sprout(inner.position + Vector2(103.0, 55.0))
		_:
			_draw_slime(inner.position + inner.size * 0.5, 86.0, 62.0, 0.0, false)

	draw_rect(rect.grow(4.0), INK, false, 4.0)


func _draw_pop_background(rect: Rect2, accent: Color, index: int) -> void:
	var secondary := PINK if accent != PINK else YELLOW
	var third := YELLOW if accent != YELLOW else TEAL
	draw_rect(rect, accent, true)
	_draw_filled_poly([
		rect.position,
		rect.position + Vector2(rect.size.x * 0.46, 0.0),
		rect.position + Vector2(rect.size.x * 0.25, rect.size.y),
		rect.position + Vector2(0.0, rect.size.y),
	], accent.darkened(0.2), Color.TRANSPARENT, 0.0)
	_draw_filled_poly([
		rect.position + Vector2(rect.size.x * 0.54, 0.0),
		rect.position + Vector2(rect.size.x, 0.0),
		rect.position + Vector2(rect.size.x, rect.size.y * 0.64),
		rect.position + Vector2(rect.size.x * 0.69, rect.size.y),
	], secondary, Color.TRANSPARENT, 0.0)
	_draw_filled_poly([
		rect.position + Vector2(rect.size.x * 0.03, rect.size.y),
		rect.position + Vector2(rect.size.x * 0.42, rect.size.y * 0.42),
		rect.position + Vector2(rect.size.x * 0.92, rect.size.y),
	], third, Color.TRANSPARENT, 0.0)

	if index % 2 == 0:
		_draw_burst(rect.position + Vector2(rect.size.x * 0.36, rect.size.y * 0.52), rect, Color("11110e"), 13)
	else:
		for i in range(7):
			var x := rect.position.x + 14.0 + float(i) * 26.0
			draw_line(Vector2(x, rect.position.y + 6.0), Vector2(x - 42.0, rect.end.y - 8.0), Color("11110e55"), 2.0, true)

	_draw_halftone(rect, Color("11110e2c"), 10, 2.1)
	_draw_sparkles(rect)


func _draw_effect_box(rect: Rect2, lines: Array, font: Font) -> void:
	_draw_round_rect(rect.grow(4.0), 8.0, Color("100c09"))
	_draw_round_rect(rect, 6.0, Color("fff7e9"))
	_draw_paper_dots(rect.grow(-3.0), Color("8c6b4524"), 7, 0.9)

	var line_height := 22.0
	var start_y := rect.position.y + 26.0
	if lines.size() > 1:
		start_y -= 9.0
	for i in range(lines.size()):
		_draw_segment_line(lines[i], rect.position.x + rect.size.x * 0.5, start_y + float(i) * line_height, 16, font)


func _draw_segment_line(segments: Array, center_x: float, baseline_y: float, font_size: int, font: Font) -> void:
	var width := 0.0
	for segment in segments:
		var text := str(segment.get("text", ""))
		width += font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x

	var cursor := center_x - width * 0.5
	for segment in segments:
		var text := str(segment.get("text", ""))
		var color: Color = segment.get("color", INK)
		draw_string(font, Vector2(cursor, baseline_y), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)
		cursor += font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x


func _draw_cost_bubble(center: Vector2, cost: String, font: Font, accent: Color) -> void:
	draw_circle(center + Vector2(2.0, 2.0), 30.0, Color("030302cc"))
	draw_circle(center, 28.0, INK)
	draw_circle(center, 23.0, Color("00b999") if accent != PINK else PINK)
	draw_arc(center - Vector2(3.0, 4.0), 19.0, -2.35, -0.62, 22, Color("edfff0"), 3.0, true)
	draw_string(font, center + Vector2(-23.0, 13.0), cost, HORIZONTAL_ALIGNMENT_CENTER, 46.0, 31, Color("f5fff2"))


func _draw_bottom_marks(body: Rect2) -> void:
	var start := body.position + Vector2(44.0, body.size.y - 32.0)
	var end := body.position + Vector2(body.size.x - 48.0, body.size.y - 20.0)
	_draw_dashed_line(start, end, INK, 2.0, 9.0, 6.0)
	for i in range(3):
		var p := body.position + Vector2(17.0 + float(i) * 9.0, body.size.y - 24.0 + float(i % 2) * 2.0)
		draw_circle(p, 1.9, Color("11110e55"))


func _draw_centered_text(font: Font, text: String, rect: Rect2, font_size: int, color: Color) -> void:
	var baseline := rect.position.y + rect.size.y * 0.5 + float(font_size) * 0.36
	draw_string(font, Vector2(rect.position.x, baseline), text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, font_size, color)


func _draw_slime(center: Vector2, width: float, height: float, face_phase: float, mouth_open: bool) -> void:
	_draw_ellipse(center + Vector2(0.0, height * 0.35), Vector2(width * 0.55, height * 0.14), Color("04030266"), 34)

	var points := PackedVector2Array()
	for i in range(20):
		var t := float(i) / 19.0
		var angle := PI - t * PI
		var wobble := sin(t * TAU * 2.0 + face_phase) * height * 0.025
		points.append(Vector2(
			center.x + cos(angle) * width * 0.5,
			center.y + height * 0.34 - sin(angle) * height * 0.88 + wobble
		))
	points.append(center + Vector2(width * 0.44, height * 0.38))
	points.append(center + Vector2(width * 0.10, height * 0.45))
	points.append(center + Vector2(-width * 0.42, height * 0.38))

	draw_colored_polygon(points, SLIME)
	var closed := points
	closed.append(points[0])
	draw_polyline(closed, INK, 7.0, true)
	draw_polyline(closed, Color("f7fff0"), 3.0, true)

	_draw_ellipse(center + Vector2(-width * 0.17, -height * 0.18), Vector2(width * 0.13, height * 0.06), Color("d8fff2a8"), 18)
	_draw_ellipse(center + Vector2(-width * 0.02, -height * 0.28), Vector2(width * 0.07, height * 0.035), Color("ffffff8a"), 18)

	var left_eye := center + Vector2(width * 0.08, -height * 0.07)
	var right_eye := center + Vector2(width * 0.25, -height * 0.01)
	draw_circle(left_eye, maxf(2.8, width * 0.035), INK)
	draw_circle(right_eye, maxf(2.8, width * 0.035), INK)
	draw_circle(left_eye + Vector2(1.0, -1.0), maxf(0.8, width * 0.009), Color.WHITE)
	draw_circle(right_eye + Vector2(1.0, -1.0), maxf(0.8, width * 0.009), Color.WHITE)

	if mouth_open:
		_draw_ellipse(center + Vector2(width * 0.19, height * 0.12), Vector2(width * 0.17, height * 0.27), INK, 24)
	else:
		draw_arc(center + Vector2(width * 0.18, height * 0.08), width * 0.055, 0.15, PI - 0.15, 18, INK, 2.0, true)


func _draw_goblet(center: Vector2) -> void:
	_draw_ellipse(center + Vector2(0.0, 55.0), Vector2(31.0, 8.0), Color("382915"), 26)
	_draw_ellipse(center + Vector2(0.0, 53.0), Vector2(27.0, 6.0), YELLOW, 26)
	draw_line(center + Vector2(0.0, 7.0), center + Vector2(0.0, 51.0), Color("f9fff0"), 11.0, true)
	draw_line(center + Vector2(0.0, 8.0), center + Vector2(0.0, 50.0), SLIME_DARK, 7.0, true)
	_draw_filled_poly([
		center + Vector2(-33.0, -45.0),
		center + Vector2(31.0, -45.0),
		center + Vector2(22.0, 2.0),
		center + Vector2(4.0, 16.0),
		center + Vector2(-18.0, 1.0),
	], Color("f7fff0"), INK, 6.0)
	_draw_filled_poly([
		center + Vector2(-25.0, -37.0),
		center + Vector2(24.0, -37.0),
		center + Vector2(16.0, -1.0),
		center + Vector2(2.0, 8.0),
		center + Vector2(-13.0, -3.0),
	], Color("64e5af"), Color.TRANSPARENT, 0.0)
	_draw_ellipse(center + Vector2(-8.0, -18.0), Vector2(9.0, 20.0), Color("c9fff2aa"), 20)
	_draw_sparkle(center + Vector2(44.0, -15.0), 9.0, Color("fff47d"))
	_draw_sparkle(center + Vector2(-44.0, -4.0), 7.0, Color("fff47d"))


func _draw_plate(center: Vector2, radii: Vector2) -> void:
	_draw_ellipse(center + Vector2(0.0, 4.0), radii, INK, 42)
	_draw_ellipse(center, radii * 0.92, Color("fff5c9"), 42)
	_draw_ellipse(center, radii * Vector2(0.68, 0.56), YELLOW, 42)


func _draw_chicken_icon(center: Vector2) -> void:
	_draw_ellipse(center + Vector2(0.0, 6.0), Vector2(20.0, 17.0), Color("fff8e7"), 24)
	_draw_ellipse(center + Vector2(7.0, -8.0), Vector2(13.0, 12.0), Color("fff8e7"), 20)
	draw_circle(center + Vector2(11.0, -21.0), 5.0, Color("ed2b35"))
	draw_circle(center + Vector2(2.0, -18.0), 5.0, Color("ed2b35"))
	_draw_filled_poly([
		center + Vector2(19.0, -8.0),
		center + Vector2(33.0, -4.0),
		center + Vector2(19.0, 1.0),
	], YELLOW, INK, 3.0)
	draw_circle(center + Vector2(10.0, -9.0), 2.4, INK)
	_draw_filled_poly([
		center + Vector2(-17.0, -2.0),
		center + Vector2(-31.0, -12.0),
		center + Vector2(-26.0, 7.0),
	], Color("e29028"), INK, 3.0)


func _draw_fork(origin: Vector2) -> void:
	for i in range(4):
		var x := origin.x + float(i) * 6.0
		draw_line(Vector2(x, origin.y), Vector2(x - 18.0, origin.y + 61.0), Color("f0f4f0"), 4.0, true)
	draw_line(origin + Vector2(7.0, 12.0), origin + Vector2(-30.0, 97.0), Color("d8dddd"), 8.0, true)
	draw_line(origin + Vector2(7.0, 12.0), origin + Vector2(-30.0, 97.0), INK, 2.0, true)


func _draw_sprout(base: Vector2) -> void:
	draw_line(base + Vector2(0.0, 42.0), base, Color("f7fff0"), 10.0, true)
	draw_line(base + Vector2(0.0, 42.0), base, Color("68c752"), 6.0, true)
	_draw_ellipse(base + Vector2(-18.0, -3.0), Vector2(22.0, 11.0), Color("8ddc52"), 24)
	_draw_ellipse(base + Vector2(18.0, -7.0), Vector2(23.0, 12.0), Color("8ddc52"), 24)
	draw_arc(base + Vector2(-18.0, -3.0), 16.0, 2.95, TAU - 0.45, 18, Color("f4ffe4"), 2.0, true)
	draw_arc(base + Vector2(18.0, -7.0), 16.0, PI + 0.25, TAU - 0.1, 18, Color("f4ffe4"), 2.0, true)


func _draw_burst(center: Vector2, bounds: Rect2, color: Color, count: int) -> void:
	for i in range(count):
		var a0 := float(i) / float(count) * TAU
		var a1 := float(i + 1) / float(count) * TAU
		if i % 2 == 0:
			var p0 := center + Vector2(cos(a0), sin(a0)) * 10.0
			var p1 := center + Vector2(cos((a0 + a1) * 0.5), sin((a0 + a1) * 0.5)) * maxf(bounds.size.x, bounds.size.y)
			var p2 := center + Vector2(cos(a1), sin(a1)) * 12.0
			_draw_filled_poly([p0, p1, p2], color, Color.TRANSPARENT, 0.0)


func _draw_sparkles(rect: Rect2) -> void:
	_draw_sparkle(rect.position + Vector2(rect.size.x * 0.82, rect.size.y * 0.28), 8.0, Color("fff27a"))
	_draw_sparkle(rect.position + Vector2(rect.size.x * 0.16, rect.size.y * 0.23), 6.0, Color("fff27a"))
	_draw_sparkle(rect.position + Vector2(rect.size.x * 0.74, rect.size.y * 0.72), 5.0, Color("fff27a"))


func _draw_sparkle(center: Vector2, radius: float, color: Color) -> void:
	draw_line(center + Vector2(-radius, 0.0), center + Vector2(radius, 0.0), color, 3.0, true)
	draw_line(center + Vector2(0.0, -radius), center + Vector2(0.0, radius), color, 3.0, true)
	draw_line(center + Vector2(-radius * 0.45, -radius * 0.45), center + Vector2(radius * 0.45, radius * 0.45), color, 1.8, true)
	draw_line(center + Vector2(-radius * 0.45, radius * 0.45), center + Vector2(radius * 0.45, -radius * 0.45), color, 1.8, true)


func _draw_star(center: Vector2, outer_radius: float, inner_radius: float, fill: Color, outline: Color) -> void:
	var points := PackedVector2Array()
	for i in range(10):
		var radius := outer_radius if i % 2 == 0 else inner_radius
		var angle := -PI * 0.5 + float(i) * PI / 5.0
		points.append(center + Vector2(cos(angle), sin(angle)) * radius)
	draw_colored_polygon(points, fill)
	points.append(points[0])
	draw_polyline(points, outline, 3.0, true)


func _draw_halftone(rect: Rect2, color: Color, spacing: int, radius: float) -> void:
	for y in range(int(rect.position.y) + spacing, int(rect.end.y), spacing):
		for x in range(int(rect.position.x) + spacing, int(rect.end.x), spacing):
			var offset := 0.0 if int(float(y) / float(spacing)) % 2 == 0 else float(spacing) * 0.5
			var px := float(x) + offset
			if px < rect.end.x:
				draw_circle(Vector2(px, float(y)), radius, color)


func _draw_paper_dots(rect: Rect2, color: Color, spacing: int, radius: float) -> void:
	for y in range(int(rect.position.y), int(rect.end.y), spacing):
		for x in range(int(rect.position.x), int(rect.end.x), spacing):
			if (x + y) % (spacing * 3) != 0:
				draw_circle(Vector2(float(x), float(y)), radius, color)


func _draw_dashed_line(start: Vector2, end: Vector2, color: Color, width: float, dash: float, gap: float) -> void:
	var delta := end - start
	var length := delta.length()
	if length <= 0.01:
		return
	var direction := delta / length
	var cursor := 0.0
	while cursor < length:
		var next := minf(cursor + dash, length)
		draw_line(start + direction * cursor, start + direction * next, color, width, true)
		cursor += dash + gap


func _draw_round_rect(rect: Rect2, radius: float, color: Color) -> void:
	var r := minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
	draw_rect(Rect2(rect.position + Vector2(r, 0.0), Vector2(rect.size.x - r * 2.0, rect.size.y)), color, true)
	draw_rect(Rect2(rect.position + Vector2(0.0, r), Vector2(rect.size.x, rect.size.y - r * 2.0)), color, true)
	draw_circle(rect.position + Vector2(r, r), r, color)
	draw_circle(rect.position + Vector2(rect.size.x - r, r), r, color)
	draw_circle(rect.position + Vector2(r, rect.size.y - r), r, color)
	draw_circle(rect.position + Vector2(rect.size.x - r, rect.size.y - r), r, color)


func _draw_ellipse(center: Vector2, radii: Vector2, color: Color, segments: int) -> void:
	var points := PackedVector2Array()
	for i in range(segments):
		var angle := float(i) / float(segments) * TAU
		points.append(center + Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
	draw_colored_polygon(points, color)


func _draw_filled_poly(points_array: Array, fill: Color, outline: Color, outline_width: float) -> void:
	var points := PackedVector2Array()
	for point in points_array:
		points.append(point)
	draw_colored_polygon(points, fill)
	if outline_width > 0.0 and points.size() > 1:
		points.append(points[0])
		draw_polyline(points, outline, outline_width, true)
