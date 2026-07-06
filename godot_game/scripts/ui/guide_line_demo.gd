extends Control

const SlimeTheme = preload("res://scripts/slime_theme.gd")
const BoardBackground = preload("res://assets/textures/borad.png")

@onready var guide_line := $GuideLine

var _elapsed := 0.0
var _mouse_point := Vector2.ZERO
var _has_mouse := false
var _card_rect := Rect2(Vector2.ZERO, Vector2(220.0, 310.0))
var _target_point := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	_mouse_point = get_viewport_rect().size * Vector2(0.70, 0.34)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var local := get_local_mouse_position()
		if Rect2(Vector2.ZERO, size).has_point(local):
			_has_mouse = true
			_mouse_point = local
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		_has_mouse = false


func _process(delta: float) -> void:
	_elapsed += delta
	var view_size := get_viewport_rect().size
	_card_rect.position = Vector2(view_size.x * 0.15, view_size.y - 350.0)
	_target_point = view_size * Vector2(0.72, 0.34) + Vector2(sin(_elapsed * 0.72) * 72.0, cos(_elapsed * 0.58) * 34.0)

	var end_point := _mouse_point if _has_mouse else _target_point
	var start_point := _card_rect.position + Vector2(_card_rect.size.x * 0.5, 42.0)
	guide_line.start_point = start_point
	guide_line.end_point = end_point
	guide_line.arc_height = clampf((start_point.y - end_point.y) * 0.14 + 46.0, 28.0, 118.0)
	queue_redraw()


func _draw() -> void:
	var view_size := get_viewport_rect().size
	_draw_board_background(view_size)
	_draw_bottle_zone(view_size)
	_draw_card(_card_rect)
	_draw_slime(_target_point)


func _draw_board_background(view_size: Vector2) -> void:
	var texture_size := BoardBackground.get_size()
	var scale := maxf(view_size.x / texture_size.x, view_size.y / texture_size.y)
	var draw_size := texture_size * scale
	var draw_position := (view_size - draw_size) * 0.5
	draw_texture_rect(BoardBackground, Rect2(draw_position, draw_size), false, Color(1.0, 1.0, 1.0, 1.0))
	draw_rect(Rect2(Vector2.ZERO, view_size), Color(0.03, 0.04, 0.05, 0.20), true)


func _draw_bottle_zone(view_size: Vector2) -> void:
	var bottle_rect := Rect2(view_size * Vector2(0.42, 0.13), view_size * Vector2(0.38, 0.62))
	draw_rect(bottle_rect.grow(18.0), Color("10182488"), true)
	draw_rect(bottle_rect, Color("172334aa"), true)
	draw_rect(Rect2(bottle_rect.position, Vector2(bottle_rect.size.x, 3.0)), Color("8ed8ff55"), true)
	draw_rect(Rect2(bottle_rect.position + Vector2(0.0, bottle_rect.size.y - 3.0), Vector2(bottle_rect.size.x, 3.0)), Color("8ed8ff33"), true)


func _draw_card(rect: Rect2) -> void:
	draw_rect(rect.grow(10.0), Color("06090f88"), true)
	draw_rect(rect, Color("21374a"), true)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x, 8.0)), Color("72df9a"), true)
	for i in range(5):
		var radius := 14.0 + float(i % 2) * 5.0
		var center := rect.position + Vector2(45.0 + float(i % 2) * 76.0, 72.0 + float(i) * 39.0)
		draw_circle(center, radius, Color("72df9a33"))
		draw_arc(center, radius + 5.0, -0.6, TAU - 0.6, 32, Color("f4c95d66"), 2.0, true)
	draw_rect(Rect2(rect.position + Vector2(24.0, rect.size.y - 64.0), Vector2(rect.size.x - 48.0, 18.0)), Color("dffff155"), true)
	draw_rect(Rect2(rect.position + Vector2(24.0, rect.size.y - 36.0), Vector2(rect.size.x - 88.0, 12.0)), Color("dffff12d"), true)


func _draw_slime(center: Vector2) -> void:
	var pulse := 0.5 + 0.5 * sin(_elapsed * 3.2)
	draw_circle(center + Vector2(0.0, 16.0), 72.0, Color("05091088"))
	draw_circle(center, 62.0 + pulse * 3.0, Color("72df9a2a"))
	draw_circle(center, 46.0 + pulse * 2.0, Color("72df9a92"))
	draw_circle(center + Vector2(-15.0, -12.0), 8.0, Color("dffff1"))
	draw_circle(center + Vector2(15.0, -12.0), 8.0, Color("dffff1"))
	draw_arc(center, 67.0 + pulse * 7.0, 0.0, TAU, 64, Color("f4c95d88"), 3.0, true)
