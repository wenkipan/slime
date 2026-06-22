extends RefCounted

const COLOR_BG := Color("0c111b")
const COLOR_PANEL := Color("151e2b")
const COLOR_PANEL_LIGHT := Color("1c2a3a")
const COLOR_TEXT := Color("e7eef4")
const COLOR_MUTED := Color("93a8b8")
const COLOR_LIME := Color("72df9a")
const COLOR_YELLOW := Color("f4c95d")
const COLOR_RED := Color("ee6b6e")


static func card_color(family: String) -> Color:
	match family:
		"growth":
			return Color("235b47")
		"shape":
			return Color("2c4f73")
		"status":
			return Color("5d4778")
		"hazard":
			return Color("713e48")
	return COLOR_PANEL_LIGHT


static func stylebox(color: Color, radius: int, border_color: Color = Color.TRANSPARENT, border_width: int = 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_left = radius
	style.corner_radius_bottom_right = radius
	style.border_color = border_color
	style.border_width_left = border_width
	style.border_width_top = border_width
	style.border_width_right = border_width
	style.border_width_bottom = border_width
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	return style


static func apply_button_style(button: Button, normal: Color, hover: Color, font_color: Color) -> void:
	button.add_theme_stylebox_override("normal", stylebox(normal, 10, normal.lightened(0.2), 1))
	button.add_theme_stylebox_override("hover", stylebox(hover, 10, COLOR_YELLOW, 1))
	button.add_theme_stylebox_override("pressed", stylebox(normal.darkened(0.15), 10, COLOR_YELLOW, 2))
	button.add_theme_color_override("font_color", font_color)
