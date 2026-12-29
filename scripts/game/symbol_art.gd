class_name SymbolArt
extends RefCounted
## Draws a distinct glyph for every color id (color-blind friendly mode).
## 6 shapes, single or double "pips" -> 12 unique combinations.

static func draw(canvas: CanvasItem, color_id: int, center: Vector2, radius: float, tint: Color) -> void:
	var id: int = posmod(color_id, 12)
	var shape: int = id % 6
	var pips: int = int(id / 6)
	if pips == 0:
		_draw_shape(canvas, shape, center, radius, tint)
	else:
		var r2: float = radius * 0.62
		_draw_shape(canvas, shape, center + Vector2(-radius * 0.80, 0.0), r2, tint)
		_draw_shape(canvas, shape, center + Vector2(radius * 0.80, 0.0), r2, tint)


static func _draw_shape(canvas: CanvasItem, shape: int, c: Vector2, r: float, tint: Color) -> void:
	match shape:
		0: # circle
			canvas.draw_circle(c, r, tint)
		1: # square
			canvas.draw_rect(Rect2(c - Vector2(r, r) * 0.85, Vector2(r, r) * 1.7), tint)
		2: # triangle
			canvas.draw_colored_polygon(PackedVector2Array([
				c + Vector2(0.0, -r),
				c + Vector2(-r * 0.9, r * 0.8),
				c + Vector2(r * 0.9, r * 0.8),
			]), tint)
		3: # diamond
			canvas.draw_colored_polygon(PackedVector2Array([
				c + Vector2(0.0, -r),
				c + Vector2(r * 0.85, 0.0),
				c + Vector2(0.0, r),
				c + Vector2(-r * 0.85, 0.0),
			]), tint)
		4: # plus
			canvas.draw_rect(Rect2(c - Vector2(r * 0.30, r * 0.9), Vector2(r * 0.6, r * 1.8)), tint)
			canvas.draw_rect(Rect2(c - Vector2(r * 0.9, r * 0.30), Vector2(r * 1.8, r * 0.6)), tint)
		_: # ring
			canvas.draw_arc(c, r * 0.72, 0.0, TAU, 20, tint, maxf(1.5, r * 0.45), true)
