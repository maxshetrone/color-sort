class_name BottleArt
extends RefCounted
## Shared geometry + stylebox helpers for the bottle visuals.

const SLOT_RATIO := 0.56


static func slot_height(width: float) -> float:
	return width * SLOT_RATIO


static func wall(width: float) -> float:
	return clampf(width * 0.08, 4.0, 7.0)


static func rim_height(width: float) -> float:
	return clampf(width * 0.16, 9.0, 14.0)


static func cavity_top(width: float) -> float:
	return rim_height(width) + 2.0


static func total_height(width: float, capacity: int) -> float:
	return cavity_top(width) + slot_height(width) * float(capacity) + wall(width) + 1.0


static func style(bg: Color, tl: int, tr: int, bl: int, br: int, border: Color = Color.TRANSPARENT, border_w: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.corner_radius_top_left = tl
	sb.corner_radius_top_right = tr
	sb.corner_radius_bottom_left = bl
	sb.corner_radius_bottom_right = br
	if border_w > 0:
		sb.border_color = border
		sb.border_width_left = border_w
		sb.border_width_right = border_w
		sb.border_width_top = border_w
		sb.border_width_bottom = border_w
	return sb
