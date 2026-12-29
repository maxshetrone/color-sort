class_name UiSwatch
extends BaseButton
## Circular color swatch (with optional count badge) for the editor palette.

var swatch_color: Color = Color.WHITE:
	set(v):
		swatch_color = v
		queue_redraw()
var selected_swatch: bool = false:
	set(v):
		selected_swatch = v
		queue_redraw()
var is_eraser: bool = false
var color_id: int = -1
var badge: int = -1:
	set(v):
		badge = v
		queue_redraw()


func _init() -> void:
	custom_minimum_size = Vector2(52, 64)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_NONE
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)


func _draw() -> void:
	var c: Vector2 = size * 0.5
	c.y -= 6.0
	var r: float = minf(size.x, size.y - 14.0) * 0.34
	var hovered: bool = is_hovered()
	if selected_swatch:
		draw_arc(c, r + 5.0, 0.0, TAU, 40, Color(1, 1, 1, 0.28), 6.0, true)
		draw_arc(c, r + 5.0, 0.0, TAU, 40, Color.WHITE, 3.0, true)
	elif hovered:
		draw_arc(c, r + 5.0, 0.0, TAU, 40, Color(1, 1, 1, 0.35), 2.0, true)
	if is_eraser:
		draw_circle(c, r, Color(1, 1, 1, 0.10))
		draw_arc(c, r, 0.0, TAU, 40, Color(1, 1, 1, 0.55), 2.0, true)
		var d: Vector2 = Vector2(1, 1).normalized()
		draw_line(c - d * r * 0.50, c + d * r * 0.50, Color(1, 1, 1, 0.85), 4.0, true)
	else:
		draw_circle(c, r, swatch_color)
		draw_circle(c + Vector2(-r * 0.30, -r * 0.36), r * 0.34, Color(1, 1, 1, 0.30))
		draw_arc(c, r, 0.0, TAU, 40, Color(0, 0, 0, 0.25), 2.0, true)
		if color_id >= 0 and App.colorblind:
			SymbolArt.draw(self, color_id, c, r * 0.46, Color(1, 1, 1, 0.85))
	if badge >= 0:
		var font: Font = ThemeDB.fallback_font
		draw_string(font, Vector2(0.0, size.y - 1.0), str(badge), HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, Color(1, 1, 1, 0.78))
