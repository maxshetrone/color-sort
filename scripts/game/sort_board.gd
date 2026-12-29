class_name SortBoard
extends Control
## Container for bottle views that draws a soft shadow under each slot.

var shadow_rects: Array[Rect2] = []
var _sb_shadow: StyleBoxFlat = null


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS


func set_shadows(rects: Array[Rect2]) -> void:
	shadow_rects = rects
	queue_redraw()


func _draw() -> void:
	if shadow_rects.is_empty():
		return
	if _sb_shadow == null:
		_sb_shadow = StyleBoxFlat.new()
		_sb_shadow.bg_color = Color(0.0, 0.0, 0.0, 0.28)
	for r in shadow_rects:
		var rad: int = int(r.size.y * 0.5)
		_sb_shadow.corner_radius_top_left = rad
		_sb_shadow.corner_radius_top_right = rad
		_sb_shadow.corner_radius_bottom_left = rad
		_sb_shadow.corner_radius_bottom_right = rad
		draw_style_box(_sb_shadow, r)
