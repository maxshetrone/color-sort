class_name BottleArt
extends RefCounted
## Shared geometry + drawing helpers for the bottle visuals.
## Silhouette: thick lip band, short neck, flared shoulders, round-bottomed body.

const SLOT_RATIO := 0.56
const QUESTION_COLOR := Color(0.60, 0.62, 0.80, 0.92)

static var _font_cache: Font = null


## Bold fallback font for the hidden-layer "?" glyphs (kept local so this
## class has no dependency on the UI kit / autoloads).
static func bold_font() -> Font:
	if _font_cache == null:
		var fv := FontVariation.new()
		fv.base_font = ThemeDB.fallback_font
		fv.variation_embolden = 0.55
		_font_cache = fv
	return _font_cache


static func slot_height(width: float) -> float:
	return width * SLOT_RATIO


static func wall(width: float) -> float:
	return clampf(width * 0.08, 4.0, 7.0)


## Height of the thick lip band at the very top of the bottle.
static func rim_height(width: float) -> float:
	return clampf(width * 0.16, 9.0, 16.0)


static func lip_width(width: float) -> float:
	return maxf(width * 0.62, 24.0)


## Corner radius of the fat rounded jar shoulders (body top corners).
static func shoulder_radius(width: float) -> float:
	return width * 0.22


static func bottom_radius(width: float) -> float:
	return width * 0.27


## Y of the flat body top edge (the lip band overlaps it from above).
static func body_top(width: float) -> float:
	return rim_height(width) * 0.80


static func cavity_top(width: float) -> float:
	return rim_height(width) + shoulder_radius(width) + maxf(2.0, width * 0.02)


static func outline_width(width: float) -> float:
	return maxf(2.4, width * 0.048)


static func total_height(width: float, capacity: int) -> float:
	return cavity_top(width) + slot_height(width) * float(capacity) + wall(width) + 1.0


static func _arc(center: Vector2, radius: float, a0: float, a1: float, steps: int = 6) -> Array:
	var out: Array = []
	for i in range(steps + 1):
		var a: float = lerpf(a0, a1, float(i) / float(steps))
		out.append(center + Vector2(cos(a), sin(a)) * radius)
	return out


static func _bezier(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, steps: int) -> Array:
	var out: Array = []
	for i in range(steps + 1):
		var t: float = float(i) / float(steps)
		var mt: float = 1.0 - t
		out.append(p0 * (mt * mt * mt) + p1 * (3.0 * mt * mt * t) + p2 * (3.0 * mt * t * t) + p3 * (t * t * t))
	return out


## Closed outline of the bottle silhouette in local coordinates of a
## `width` x `total_h` view: a round-shouldered jar body (fat top corners)
## with the thick lip band sitting on its flat top.
static func silhouette(width: float, total_h: float) -> PackedVector2Array:
	var cx: float = width * 0.5
	var bh: float = width * 0.5
	var y_top: float = body_top(width)
	var y_bot: float = total_h - 1.0
	var rt: float = minf(shoulder_radius(width), bh * 0.9)
	var rb: float = minf(bottom_radius(width), bh * 0.9)
	var pts: Array = []
	# left shoulder arc (left side -> flat top), flat top, right shoulder arc
	pts.append_array(_arc(Vector2(cx - bh + rt, y_top + rt), rt, PI, PI * 1.5, 8))
	pts.append_array(_arc(Vector2(cx + bh - rt, y_top + rt), rt, PI * 1.5, TAU, 8))
	# right side, bottom-right arc, bottom edge, bottom-left arc, left side
	pts.append(Vector2(cx + bh, y_bot - rb))
	pts.append_array(_arc(Vector2(cx + bh - rb, y_bot - rb), rb, 0.0, PI * 0.5, 7))
	pts.append_array(_arc(Vector2(cx - bh + rb, y_bot - rb), rb, PI * 0.5, PI, 7))
	pts.append(Vector2(cx - bh, y_top + rt))
	return PackedVector2Array(pts)


## Dark glass fill + soft neon halo + outline stroke + thick lip ring.
static func draw_shell(canvas: CanvasItem, outline: PackedVector2Array, width: float, skin: Dictionary, hover: bool, lip_style: StyleBoxFlat) -> void:
	var outline_col: Color = skin["glass_border"]
	if hover:
		outline_col = outline_col.lightened(0.28)
	var stroke_w: float = outline_width(width)
	# glass fill (concave silhouette -> triangles)
	var tris: PackedInt32Array = Geometry2D.triangulate_polygon(outline)
	if tris.is_empty():
		canvas.draw_colored_polygon(outline, skin["glass_bg"])
	else:
		var fill: Color = skin["glass_bg"]
		for i in range(0, tris.size(), 3):
			canvas.draw_colored_polygon(PackedVector2Array([outline[tris[i]], outline[tris[i + 1]], outline[tris[i + 2]]]), fill)
	# halo + bright outline
	canvas.draw_polyline(outline, Color(outline_col, 0.13), stroke_w * 4.0, true)
	canvas.draw_polyline(outline, Color(outline_col, 0.24), stroke_w * 2.1, true)
	canvas.draw_polyline(outline, outline_col, stroke_w, true)
	# lip band on top
	var lw: float = lip_width(width)
	var rim: float = rim_height(width)
	var bw: int = maxi(2, int(round(stroke_w)))
	lip_style.bg_color = skin["rim_bg"]
	lip_style.border_color = outline_col
	lip_style.border_width_left = bw
	lip_style.border_width_right = bw
	lip_style.border_width_top = bw
	lip_style.border_width_bottom = bw
	canvas.draw_style_box(lip_style, Rect2(width * 0.5 - lw * 0.5, 0.0, lw, rim))


## Draws the liquid as chunky rounded "pill" blocks (one per contiguous color
## run), with bold "?" glyphs for unrevealed layers in hidden-colors mode.
static func draw_liquid(canvas: CanvasItem, colors: Array, slot_h: float, cav_bot: float, wall_t: float, inner_w: float, drain: float, grow_color: int, grow_fill: float, hide_lower: bool, colorblind: bool, style_cache: Dictionary) -> void:
	var total: int = colors.size()
	var pad_x: float = maxf(1.5, inner_w * 0.055)
	var pill_x: float = wall_t + pad_x
	var pill_w: float = inner_w - 2.0 * pad_x
	if pill_w < 6.0:
		pill_x = wall_t
		pill_w = inner_w
	var base_r: float = minf(pill_w * 0.16, slot_h * 0.34)
	var vgap: float = maxf(1.0, slot_h * 0.04)
	# Build visible/hidden segments (color, slot index, fill fraction, visible).
	var segs: Array = []
	for i in total:
		var frac: float = 1.0
		if i == total - 1 and drain > 0.0:
			frac = clampf(1.0 - drain, 0.0, 1.0)
		if frac <= 0.02:
			continue
		segs.append({"c": int(colors[i]), "i": i, "f": frac, "vis": (not hide_lower) or i == total - 1})
	if grow_color >= 0 and grow_fill > 0.02:
		segs.append({"c": grow_color, "i": total, "f": clampf(grow_fill, 0.0, 1.0), "vis": true})
	# Hidden layers: bold "?" glyphs, one per unrevealed slot.
	var font: Font = bold_font()
	var q_size: int = int(round(slot_h * 0.54))
	for seg in segs:
		if not bool(seg["vis"]):
			var qy: float = cav_bot - (float(int(seg["i"])) + 0.5) * slot_h
			canvas.draw_string(font, Vector2(pill_x, qy + float(q_size) * 0.36), "?", HORIZONTAL_ALIGNMENT_CENTER, pill_w, q_size, QUESTION_COLOR)
	# Merge visible neighbours of the same color into runs.
	var runs: Array = []
	for seg in segs:
		if not bool(seg["vis"]):
			continue
		if not runs.is_empty() and int((runs[runs.size() - 1] as Dictionary)["c"]) == int(seg["c"]):
			var last: Dictionary = runs[runs.size() - 1]
			last["top_i"] = int(seg["i"])
			last["top_f"] = float(seg["f"])
			continue
		runs.append({"c": int(seg["c"]), "bot_i": int(seg["i"]), "top_i": int(seg["i"]), "top_f": float(seg["f"])})
	for ri in runs.size():
		var run: Dictionary = runs[ri]
		var raw_top: float = cav_bot - (float(int(run["top_i"])) + float(run["top_f"])) * slot_h
		var raw_bot: float = cav_bot - float(int(run["bot_i"])) * slot_h
		var has_above: bool = ri < runs.size() - 1
		var has_below: bool = int(run["bot_i"]) > 0
		var y0: float = raw_top + (vgap * 0.5 if has_above else 0.0)
		var y1: float = raw_bot - (vgap * 0.5 if has_below else 0.0)
		var hh: float = y1 - y0
		if hh < 1.5:
			continue
		var r: int = int(round(minf(base_r, hh * 0.5)))
		var col: Color = GamePalette.color_for(int(run["c"]))
		var sb: StyleBoxFlat = _pill_style(style_cache, r)
		sb.bg_color = col
		canvas.draw_style_box(sb, Rect2(pill_x, y0, pill_w, hh))
		# Soft top sheen (flat colours, no glitter).
		var shine_h: float = minf(maxf(3.0, hh * 0.18), 6.0)
		if hh > 12.0:
			var hi_r: int = int(round(minf(base_r * 0.8, shine_h * 0.8)))
			var hi_sb: StyleBoxFlat = _pill_style(style_cache, hi_r)
			hi_sb.bg_color = Color(col.lightened(0.24), 0.30)
			canvas.draw_style_box(hi_sb, Rect2(pill_x + float(r) * 0.55, y0 + 1.2, pill_w - float(r) * 1.1, shine_h))
		if colorblind:
			var rr: float = minf(pill_w * 0.20, hh * 0.30)
			if rr >= 3.0:
				SymbolArt.draw(canvas, int(run["c"]), Vector2(pill_x + pill_w * 0.5, y0 + hh * 0.5), rr, Color(1.0, 1.0, 1.0, 0.58))


static func _pill_style(cache: Dictionary, radius: int) -> StyleBoxFlat:
	if cache.has(radius):
		return cache[radius]
	var sb: StyleBoxFlat = style(Color.WHITE, radius, radius, radius, radius)
	cache[radius] = sb
	return sb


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
