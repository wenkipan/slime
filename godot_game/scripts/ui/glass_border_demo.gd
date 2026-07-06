extends Control

const SlimeTheme = preload("res://scripts/slime_theme.gd")
const GlassBorderShader = preload("res://shaders/glass_border.gdshader")
const BoardBackground = preload("res://assets/textures/borad.png")

const CARD_SIZE := Vector2(320.0, 448.0)
const CARD_RATIO := Vector2(1.0, 1.4)

var _elapsed := 0.0
var _card_shell: Control
var _card_visual: TextureRect
var _glass_material: ShaderMaterial
var _title_label: Label
var _subtitle_label: Label
var _note_label: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	_build_scene()
	_layout_scene()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_inside_tree():
		_layout_scene()


func _process(delta: float) -> void:
	_elapsed += delta
	queue_redraw()


func _draw() -> void:
	var view_size := get_viewport_rect().size
	_draw_board_background(view_size)
	_draw_lab_backdrop(view_size)
	_draw_card_shadow()


func _build_scene() -> void:
	_card_shell = Control.new()
	_card_shell.name = "GlassCard"
	_card_shell.size = CARD_SIZE
	_card_shell.custom_minimum_size = CARD_SIZE
	_card_shell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card_shell)

	_card_visual = TextureRect.new()
	_card_visual.name = "SdfGlassBorder"
	_card_visual.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card_visual.texture = _make_card_texture()
	_card_visual.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_card_visual.stretch_mode = TextureRect.STRETCH_SCALE
	_card_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glass_material = ShaderMaterial.new()
	_glass_material.shader = GlassBorderShader
	_glass_material.set_shader_parameter("rect_size", CARD_RATIO)
	_glass_material.set_shader_parameter("corner_radius", 0.118)
	_glass_material.set_shader_parameter("border_thickness", 0.018)
	_glass_material.set_shader_parameter("glass_tint", Color(0.78, 0.95, 1.0, 0.18))
	_glass_material.set_shader_parameter("refraction_amount", 0.013)
	_glass_material.set_shader_parameter("edge_sharpness", 82.0)
	_glass_material.set_shader_parameter("highlight_color", Color(1.0, 1.0, 1.0, 0.86))
	_card_visual.material = _glass_material
	_card_shell.add_child(_card_visual)

	_add_card_labels()
	_build_overlay_labels()


func _add_card_labels() -> void:
	var cost := Label.new()
	cost.text = "1"
	cost.position = Vector2(32.0, 30.0)
	cost.size = Vector2(54.0, 54.0)
	cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cost.add_theme_font_size_override("font_size", 30)
	cost.add_theme_color_override("font_color", Color("eafff4"))
	cost.add_theme_stylebox_override("normal", SlimeTheme.stylebox(Color("225649cc"), 22, Color("c9fff1aa"), 2))
	cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_shell.add_child(cost)

	var title := Label.new()
	title.text = "玻璃胞壁"
	title.position = Vector2(92.0, 34.0)
	title.size = Vector2(184.0, 42.0)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color("e7eef4"))
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_shell.add_child(title)

	var family := Label.new()
	family.text = "增长 / 折射"
	family.position = Vector2(42.0, 100.0)
	family.size = Vector2(236.0, 26.0)
	family.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	family.add_theme_font_size_override("font_size", 14)
	family.add_theme_color_override("font_color", Color("8ed8ff"))
	family.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_shell.add_child(family)

	var body := Label.new()
	body.text = "在边框中生成两道锋利高光，并把背后的实验瓶光带折射成厚玻璃质感。"
	body.position = Vector2(42.0, 306.0)
	body.size = Vector2(236.0, 72.0)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	body.add_theme_font_size_override("font_size", 16)
	body.add_theme_color_override("font_color", Color("dffff1"))
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_shell.add_child(body)


func _build_overlay_labels() -> void:
	_title_label = Label.new()
	_title_label.text = "SDF 玻璃厚壁边框"
	_title_label.add_theme_font_size_override("font_size", 30)
	_title_label.add_theme_color_override("font_color", Color("e7eef4"))
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title_label)

	_subtitle_label = Label.new()
	_subtitle_label.text = "窄边框双重边缘 + 屏幕折射"
	_subtitle_label.add_theme_font_size_override("font_size", 15)
	_subtitle_label.add_theme_color_override("font_color", Color("93a8b8"))
	_subtitle_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_subtitle_label)

	_note_label = Label.new()
	_note_label.text = "无动态光源；只保留玻璃边缘与背景折射"
	_note_label.add_theme_font_size_override("font_size", 13)
	_note_label.add_theme_color_override("font_color", Color("9fc6d2"))
	_note_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_note_label)


func _layout_scene() -> void:
	if _card_shell == null:
		return
	var view_size := get_viewport_rect().size
	var scale := clampf(minf(view_size.x / 980.0, view_size.y / 720.0), 0.68, 1.28)
	_card_shell.scale = Vector2.ONE * scale
	_card_shell.position = view_size * Vector2(0.50, 0.55) - CARD_SIZE * scale * 0.5

	if _title_label != null:
		var text_x := maxf(34.0, _card_shell.position.x - 76.0 * scale)
		_title_label.position = Vector2(text_x, maxf(22.0, _card_shell.position.y - 96.0 * scale))
		_title_label.size = Vector2(minf(520.0, view_size.x - text_x - 28.0), 42.0)
		_subtitle_label.position = _title_label.position + Vector2(2.0, 42.0)
		_subtitle_label.size = Vector2(_title_label.size.x, 28.0)
		_note_label.position = _title_label.position + Vector2(2.0, 70.0)
		_note_label.size = Vector2(_title_label.size.x, 24.0)


func _draw_board_background(view_size: Vector2) -> void:
	var texture_size := BoardBackground.get_size()
	var scale := maxf(view_size.x / texture_size.x, view_size.y / texture_size.y)
	var draw_size := texture_size * scale
	var draw_position := (view_size - draw_size) * 0.5
	draw_texture_rect(BoardBackground, Rect2(draw_position, draw_size), false, Color(1.0, 1.0, 1.0, 1.0))
	draw_rect(Rect2(Vector2.ZERO, view_size), Color(0.03, 0.04, 0.05, 0.18), true)


func _draw_lab_backdrop(view_size: Vector2) -> void:
	var bottle := Rect2(view_size * Vector2(0.18, 0.18), view_size * Vector2(0.64, 0.63))
	draw_rect(bottle.grow(20.0), Color("06090f55"), true)
	draw_rect(bottle, Color("10293844"), true)
	draw_rect(Rect2(bottle.position, Vector2(bottle.size.x, 4.0)), Color("8ed8ff66"), true)
	draw_rect(Rect2(bottle.position + Vector2(0.0, bottle.size.y - 4.0), Vector2(bottle.size.x, 4.0)), Color("72df9a44"), true)

	for i in range(8):
		var seed := float(i)
		var y := bottle.position.y + fposmod(_elapsed * (26.0 + seed * 4.2) + seed * 86.0, bottle.size.y)
		var start := Vector2(bottle.position.x - 42.0, y)
		var end := Vector2(bottle.end.x + 42.0, y - 90.0 + sin(_elapsed * 0.8 + seed) * 34.0)
		var color := Color("72df9a55") if i % 2 == 0 else Color("8ed8ff55")
		draw_line(start, end, color, 12.0 + seed * 0.8, true)
		draw_line(start + Vector2(0.0, 10.0), end + Vector2(0.0, 10.0), Color("f4c95d24"), 3.0, true)

	for i in range(10):
		var seed := float(i)
		var center := bottle.position + Vector2(
			fposmod(seed * 149.0 + sin(_elapsed * 0.33 + seed) * 58.0, bottle.size.x),
			fposmod(seed * 97.0 + _elapsed * (18.0 + seed), bottle.size.y)
		)
		var radius := 18.0 + fposmod(seed * 7.0, 28.0)
		var color := Color("72df9a2f") if i % 3 != 0 else Color("8ed8ff2f")
		draw_circle(center, radius, color)
		draw_arc(center, radius + 8.0, -0.8 + _elapsed * 0.25, TAU - 0.8 + _elapsed * 0.25, 48, Color("f4c95d33"), 2.2, true)


func _draw_card_shadow() -> void:
	if _card_shell == null:
		return
	var scale := _card_shell.scale.x
	var rect := Rect2(_card_shell.position + Vector2(0.0, 22.0 * scale), CARD_SIZE * scale)
	draw_rect(rect.grow(18.0 * scale), Color("03060a70"), true)


func _make_card_texture() -> Texture2D:
	var width := 360
	var height := 504
	var image := Image.create(width, height, false, Image.FORMAT_RGBA8)
	for y in range(height):
		var v := float(y) / float(height - 1)
		for x in range(width):
			var u := float(x) / float(width - 1)
			var color := Color("142331").lerp(Color("235b47"), v * 0.72)
			var glow := maxf(0.0, 1.0 - Vector2(u - 0.52, v - 0.38).length() * 1.85)
			color = color.lerp(Color("3fa177"), glow * 0.34)
			var wave := sin((u * 9.0 + v * 5.0) * TAU + sin(v * 8.0) * 0.8)
			color = color.lerp(Color("8ed8ff"), maxf(0.0, wave) * 0.055)
			var vignette := smoothstep(0.78, 0.25, abs(u - 0.5)) * smoothstep(0.86, 0.18, abs(v - 0.5))
			color = color.darkened((1.0 - vignette) * 0.32)
			image.set_pixel(x, y, color)
	return ImageTexture.create_from_image(image)
