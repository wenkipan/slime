extends Control

const SlimeTheme = preload("res://scripts/slime_theme.gd")
const GreenEdgeGlowShader = preload("res://shaders/green_edge_glow.gdshader")
const BoardBackground = preload("res://assets/textures/borad.png")

const CARD_SIZE := Vector2(320.0, 448.0)
const CARD_RATIO := 1.4
const GLOW_PAD := 58.0
const SHELL_SIZE := CARD_SIZE + Vector2.ONE * GLOW_PAD * 2.0
const CARD_RADIUS := 30.0

var _elapsed := 0.0
var _card_shell: Control
var _card_visual: TextureRect
var _glow_material: ShaderMaterial
var _noise_texture: NoiseTexture2D
var _hand_cards: Array[Control] = []
var _sparkles: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	_build_noise_texture()
	_build_scene()
	_build_sparkles()
	_layout_scene()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_inside_tree():
		_layout_scene()


func _process(delta: float) -> void:
	_elapsed += delta
	_card_shell.rotation = sin(_elapsed * 0.72) * 0.018
	queue_redraw()


func _draw() -> void:
	var view_size := get_viewport_rect().size
	_draw_board_background(view_size)
	_draw_table_light(view_size)
	_draw_hand_rack(view_size)
	_draw_sparkles(view_size)
	_draw_card_shadow()


func _build_noise_texture() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 2407
	noise.noise_type = FastNoiseLite.TYPE_PERLIN
	noise.frequency = 0.014
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 2
	noise.fractal_lacunarity = 2.08
	noise.fractal_gain = 0.35

	_noise_texture = NoiseTexture2D.new()
	_noise_texture.width = 256
	_noise_texture.height = 256
	_noise_texture.seamless = true
	_noise_texture.normalize = true
	_noise_texture.noise = noise


func _build_scene() -> void:
	_card_shell = Control.new()
	_card_shell.name = "GreenEdgeGlowCard"
	_card_shell.size = SHELL_SIZE
	_card_shell.pivot_offset = SHELL_SIZE * 0.5
	_card_shell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card_shell)

	_card_visual = TextureRect.new()
	_card_visual.name = "AlphaSampledGlow"
	_card_visual.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card_visual.texture = _make_card_texture(CARD_SIZE, GLOW_PAD, CARD_RADIUS)
	_card_visual.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_card_visual.stretch_mode = TextureRect.STRETCH_SCALE
	_card_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow_material = ShaderMaterial.new()
	_glow_material.shader = GreenEdgeGlowShader
	_glow_material.set_shader_parameter("noise_texture", _noise_texture)
	_glow_material.set_shader_parameter("alpha_threshold", 0.055)
	_glow_material.set_shader_parameter("outline_radius_px", 0.5)
	_glow_material.set_shader_parameter("glow_radius_px", 24.0)
	_glow_material.set_shader_parameter("feather_power", 2.6)
	_glow_material.set_shader_parameter("noise_scale", 1.25)
	_glow_material.set_shader_parameter("noise_speed", Vector2(0.10, -0.19))
	_glow_material.set_shader_parameter("flow_speed", 0.62)
	_glow_material.set_shader_parameter("noise_contrast", 0.92)
	_glow_material.set_shader_parameter("flow_warp", 0.018)
	_glow_material.set_shader_parameter("wave_frequency", 1.8)
	_glow_material.set_shader_parameter("wave_noise_mix", 0.18)
	_glow_material.set_shader_parameter("wave_softness", 0.20)
	_glow_material.set_shader_parameter("glow_color", Color("21ff62"))
	_glow_material.set_shader_parameter("hot_color", Color("21ff62"))
	_glow_material.set_shader_parameter("glow_opacity", 0.82)
	_glow_material.set_shader_parameter("outline_opacity", 0.68)
	_glow_material.set_shader_parameter("outline_flow_strength", 0.22)
	_glow_material.set_shader_parameter("inner_edge_strength", 0.42)
	_card_visual.material = _glow_material
	_card_shell.add_child(_card_visual)

	_add_card_labels()
	_build_hand_cards()


func _add_card_labels() -> void:
	var card_origin := Vector2.ONE * GLOW_PAD

	var cost := Label.new()
	cost.text = "2"
	cost.position = card_origin + Vector2(25.0, 24.0)
	cost.size = Vector2(58.0, 58.0)
	cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cost.add_theme_font_size_override("font_size", 31)
	cost.add_theme_color_override("font_color", Color("edfff2"))
	cost.add_theme_stylebox_override("normal", SlimeTheme.stylebox(Color("123d2dcc"), 22, Color("baff80cc"), 2))
	cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_shell.add_child(cost)

	var title := Label.new()
	title.text = "绿潮共鸣"
	title.position = card_origin + Vector2(94.0, 30.0)
	title.size = Vector2(184.0, 44.0)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 27)
	title.add_theme_color_override("font_color", Color("effff2"))
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_shell.add_child(title)

	var family := Label.new()
	family.text = "增长 / 选择"
	family.position = card_origin + Vector2(42.0, 96.0)
	family.size = Vector2(236.0, 26.0)
	family.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	family.add_theme_font_size_override("font_size", 14)
	family.add_theme_color_override("font_color", Color("9cffb1"))
	family.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_shell.add_child(family)

	var body := Label.new()
	body.text = "选择一个史莱姆。若它本回合增长过，获得 1 点能量，并让下一张增长牌复制一次。"
	body.position = card_origin + Vector2(42.0, 314.0)
	body.size = Vector2(236.0, 82.0)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	body.add_theme_font_size_override("font_size", 16)
	body.add_theme_color_override("font_color", Color("e5ffe9"))
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_shell.add_child(body)


func _build_hand_cards() -> void:
	var names := ["细胞膜", "光合作用", "膨压"]
	var costs := ["1", "0", "1"]
	for i in range(names.size()):
		var shell := Control.new()
		shell.name = "DimHandCard%d" % i
		shell.size = Vector2(132.0, 185.0)
		shell.pivot_offset = shell.size * 0.5
		shell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(shell)

		var texture := TextureRect.new()
		texture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		texture.texture = _make_small_card_texture(shell.size, 16.0, 17.0, Color("182a25"), Color("254439"))
		texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		texture.stretch_mode = TextureRect.STRETCH_SCALE
		texture.modulate = Color(0.78, 0.86, 0.82, 0.72)
		texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shell.add_child(texture)

		var cost := Label.new()
		cost.text = costs[i]
		cost.position = Vector2(13.0, 11.0)
		cost.size = Vector2(30.0, 30.0)
		cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cost.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cost.add_theme_font_size_override("font_size", 17)
		cost.add_theme_color_override("font_color", Color("dfffe5"))
		cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shell.add_child(cost)

		var title := Label.new()
		title.text = names[i]
		title.position = Vector2(42.0, 13.0)
		title.size = Vector2(74.0, 28.0)
		title.add_theme_font_size_override("font_size", 15)
		title.add_theme_color_override("font_color", Color("d5eee0"))
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shell.add_child(title)
		_hand_cards.append(shell)


func _build_sparkles() -> void:
	_sparkles.clear()
	for i in range(18):
		_sparkles.append({
			"seed": float(i),
			"offset": Vector2(fposmod(float(i) * 83.0, 640.0), fposmod(float(i) * 137.0, 420.0)),
			"radius": 2.0 + fposmod(float(i) * 1.7, 4.0),
		})


func _layout_scene() -> void:
	if _card_shell == null:
		return
	var view_size := get_viewport_rect().size
	var scale := clampf(minf(view_size.x / 920.0, view_size.y / 760.0), 0.62, 1.22)
	_card_shell.scale = Vector2.ONE * scale
	_card_shell.position = view_size * Vector2(0.50, 0.48) - SHELL_SIZE * scale * 0.5

	var hand_scale := scale * 0.82
	var total_width := float(_hand_cards.size()) * 132.0 * hand_scale + maxf(0.0, float(_hand_cards.size() - 1)) * 12.0 * hand_scale
	var start_x := (view_size.x - total_width) * 0.5
	var hand_y := minf(view_size.y - 184.0 * hand_scale - 28.0, _card_shell.position.y + SHELL_SIZE.y * scale - 34.0 * scale)
	for i in range(_hand_cards.size()):
		var card := _hand_cards[i]
		card.scale = Vector2.ONE * hand_scale
		card.rotation = deg_to_rad(float(i - 1) * 5.0)
		card.position = Vector2(start_x + float(i) * 144.0 * hand_scale, hand_y + absf(float(i - 1)) * 8.0 * hand_scale)


func _draw_board_background(view_size: Vector2) -> void:
	var texture_size := BoardBackground.get_size()
	var scale := maxf(view_size.x / texture_size.x, view_size.y / texture_size.y)
	var draw_size := texture_size * scale
	var draw_position := (view_size - draw_size) * 0.5
	draw_texture_rect(BoardBackground, Rect2(draw_position, draw_size), false, Color(0.82, 1.0, 0.88, 1.0))
	draw_rect(Rect2(Vector2.ZERO, view_size), Color(0.02, 0.035, 0.028, 0.58), true)


func _draw_table_light(view_size: Vector2) -> void:
	var center := view_size * Vector2(0.5, 0.46)
	for i in range(6):
		var t := float(i) / 5.0
		var radius := lerpf(460.0, 120.0, t) * clampf(view_size.y / 900.0, 0.72, 1.16)
		var alpha := lerpf(0.00, 0.13, t)
		draw_circle(center, radius, Color(0.18, 0.95, 0.32, alpha))

	var plate := Rect2(center - Vector2(290.0, 216.0), Vector2(580.0, 432.0))
	draw_rect(plate.grow(28.0), Color("03130b55"), true)
	draw_rect(plate, Color("0b211766"), true)
	draw_rect(Rect2(plate.position, Vector2(plate.size.x, 3.0)), Color("95ff5f66"), true)
	draw_rect(Rect2(plate.position + Vector2(0.0, plate.size.y - 3.0), Vector2(plate.size.x, 3.0)), Color("35ff8255"), true)

	for i in range(7):
		var seed := float(i)
		var y := plate.position.y + fposmod(_elapsed * (18.0 + seed * 3.0) + seed * 71.0, plate.size.y)
		var start := Vector2(plate.position.x - 38.0, y)
		var end := Vector2(plate.end.x + 38.0, y - 58.0 + sin(_elapsed * 0.7 + seed) * 28.0)
		var color := Color("50ff7550") if i % 2 == 0 else Color("c9ff583c")
		draw_line(start, end, color, 8.0 + seed * 0.7, true)


func _draw_hand_rack(view_size: Vector2) -> void:
	var rack_height := clampf(view_size.y * 0.20, 150.0, 210.0)
	var rack := Rect2(Vector2(0.0, view_size.y - rack_height), Vector2(view_size.x, rack_height))
	draw_rect(rack, Color("03110b9a"), true)
	draw_rect(Rect2(rack.position, Vector2(rack.size.x, 2.0)), Color("6dff7588"), true)


func _draw_sparkles(view_size: Vector2) -> void:
	var field := Rect2(view_size * Vector2(0.25, 0.16), view_size * Vector2(0.50, 0.58))
	for sparkle in _sparkles:
		var seed := float(sparkle["seed"])
		var offset := sparkle["offset"] as Vector2
		var radius := float(sparkle["radius"])
		var pos := field.position + Vector2(
			fposmod(offset.x + sin(_elapsed * 0.37 + seed) * 42.0, field.size.x),
			fposmod(offset.y - _elapsed * (16.0 + seed * 0.8), field.size.y)
		)
		var pulse := 0.45 + sin(_elapsed * 2.1 + seed * 1.8) * 0.35
		draw_circle(pos, radius, Color(0.52, 1.0, 0.36, 0.08 + pulse * 0.11))
		draw_circle(pos, radius * 0.36, Color(0.86, 1.0, 0.46, 0.18 + pulse * 0.20))


func _draw_card_shadow() -> void:
	if _card_shell == null:
		return
	var scale := _card_shell.scale.x
	var card_rect := Rect2(_card_shell.position + Vector2.ONE * GLOW_PAD * scale + Vector2(0.0, 24.0 * scale), CARD_SIZE * scale)
	draw_rect(card_rect.grow(28.0 * scale), Color("0106049a"), true)


func _make_card_texture(card_size: Vector2, pad: float, radius: float) -> Texture2D:
	var width := int(card_size.x + pad * 2.0)
	var height := int(card_size.y + pad * 2.0)
	var image := Image.create(width, height, false, Image.FORMAT_RGBA8)
	var half := card_size * 0.5
	var card_origin := Vector2.ONE * pad
	var art_rect := Rect2(card_origin + Vector2(36.0, 126.0), Vector2(248.0, 166.0))
	var text_rect := Rect2(card_origin + Vector2(34.0, 304.0), Vector2(252.0, 102.0))

	for y in range(height):
		for x in range(width):
			var local := Vector2(float(x), float(y)) - card_origin
			var dist := _rounded_rect_distance(local - half, half, radius)
			var alpha := 1.0 - smoothstep(-0.4, 1.6, dist)
			if alpha <= 0.001:
				image.set_pixel(x, y, Color.TRANSPARENT)
				continue

			var u := clampf(local.x / card_size.x, 0.0, 1.0)
			var v := clampf(local.y / card_size.y, 0.0, 1.0)
			var color := Color("0d1715").lerp(Color("214b33"), v * 0.78)
			var top_glow := maxf(0.0, 1.0 - Vector2(u - 0.53, v - 0.30).length() * 1.75)
			var bottom_glow := maxf(0.0, 1.0 - Vector2(u - 0.47, v - 0.78).length() * 2.20)
			color = color.lerp(Color("3ddb70"), top_glow * 0.20)
			color = color.lerp(Color("b7ff58"), bottom_glow * 0.10)

			var inset_dist := _rounded_rect_distance(local - half, half - Vector2(13.0, 13.0), radius - 10.0)
			var rim := smoothstep(7.0, -1.0, absf(inset_dist))
			color = color.lerp(Color("77ff84"), rim * 0.10)

			if art_rect.has_point(Vector2(float(x), float(y))):
				var art_local := Vector2(float(x), float(y)) - art_rect.position
				var art_dist := _rounded_rect_distance(art_local - art_rect.size * 0.5, art_rect.size * 0.5, 18.0)
				var art_mask := 1.0 - smoothstep(-0.4, 1.2, art_dist)
				var art_u := art_local.x / art_rect.size.x
				var art_v := art_local.y / art_rect.size.y
				var art_color := Color("071511").lerp(Color("1f3d2c"), art_v)
				var blob := _organic_blob(Vector2(art_u, art_v), _elapsed)
				art_color = art_color.lerp(Color("3aff7c"), blob * 0.46)
				art_color = art_color.lerp(Color("dcff58"), maxf(0.0, blob - 0.58) * 0.42)
				var vein := maxf(0.0, sin((art_u * 5.8 + art_v * 4.0) * TAU) * 0.5 + 0.5)
				art_color = art_color.lerp(Color("91ffa6"), pow(vein, 8.0) * 0.18)
				color = color.lerp(art_color, art_mask)

			if text_rect.has_point(Vector2(float(x), float(y))):
				var text_local := Vector2(float(x), float(y)) - text_rect.position
				var text_dist := _rounded_rect_distance(text_local - text_rect.size * 0.5, text_rect.size * 0.5, 14.0)
				var text_mask := 1.0 - smoothstep(-0.4, 1.2, text_dist)
				color = color.lerp(Color("08130fee"), text_mask * 0.55)

			var vignette := smoothstep(0.86, 0.26, absf(u - 0.5)) * smoothstep(0.92, 0.20, absf(v - 0.5))
			color = color.darkened((1.0 - vignette) * 0.26)
			color.a = alpha
			image.set_pixel(x, y, color)

	return ImageTexture.create_from_image(image)


func _make_small_card_texture(size: Vector2, pad: float, radius: float, top: Color, bottom: Color) -> Texture2D:
	var width := int(size.x)
	var height := int(size.y)
	var image := Image.create(width, height, false, Image.FORMAT_RGBA8)
	var half := size * 0.5
	for y in range(height):
		for x in range(width):
			var p := Vector2(float(x), float(y))
			var dist := _rounded_rect_distance(p - half, half - Vector2.ONE * pad, radius)
			var alpha := 1.0 - smoothstep(-0.5, 1.4, dist)
			if alpha <= 0.001:
				image.set_pixel(x, y, Color.TRANSPARENT)
				continue
			var v := float(y) / maxf(1.0, float(height - 1))
			var color := top.lerp(bottom, v)
			var rim := smoothstep(4.0, -1.0, absf(dist + 7.0))
			color = color.lerp(Color("7dff8d"), rim * 0.12)
			color.a = alpha
			image.set_pixel(x, y, color)
	return ImageTexture.create_from_image(image)


func _organic_blob(uv: Vector2, phase: float) -> float:
	var p := (uv - Vector2(0.5, 0.52)) * Vector2(1.28, 1.78)
	var wobble := sin((p.x * 3.0 + phase * 0.0) * TAU) * 0.035
	wobble += cos((p.y * 2.2 - p.x * 1.2) * TAU) * 0.026
	return 1.0 - smoothstep(0.34, 0.78, p.length() + wobble)


func _rounded_rect_distance(point: Vector2, half_size: Vector2, radius: float) -> float:
	var clamped_radius := minf(radius, minf(half_size.x, half_size.y))
	var q := Vector2(absf(point.x), absf(point.y)) - half_size + Vector2.ONE * clamped_radius
	return minf(maxf(q.x, q.y), 0.0) + Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() - clamped_radius
