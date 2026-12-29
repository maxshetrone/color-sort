class_name BoardLayout
extends RefCounted
## Computes a centered grid of bottles that fits a rectangular area.
## Bottles may have different capacities: rows are sized by their tallest
## bottle and bottles are bottom-aligned inside each row.

const MAX_BOTTLE_WIDTH := 150.0
const GAP_X_RATIO := 0.34
const LIFT_RATIO := 0.22


## `caps`: Array of per-bottle capacities (one entry per bottle).
## `pad_top`: extra headroom kept free above the grid (e.g. for editor buttons).
## `gap_y_ratio`: vertical gap between rows, relative to the bottle width.
static func compute(caps: Array, area: Vector2, pad_top: float = 0.0, gap_y_ratio: float = 0.30) -> Dictionary:
	var positions: Array[Vector2] = []
	var result: Dictionary = {"positions": positions, "width": 0.0, "height": 0.0, "cols": 0, "rows": 0}
	var n: int = caps.size()
	if n <= 0 or area.x < 40.0 or area.y < 40.0:
		return result
	var cap_arr: Array[int] = []
	for c in caps:
		cap_arr.append(maxi(2, int(c)))
	var best_w: float = 0.0
	var best_cols: int = 1
	for cols in range(1, n + 1):
		var lo: float = 10.0
		var hi: float = maxf(area.x, area.y)
		for _iter in 40:
			var mid: float = (lo + hi) * 0.5
			if _fits(mid, cols, n, cap_arr, area, pad_top, gap_y_ratio):
				lo = mid
			else:
				hi = mid
		if lo > best_w:
			best_w = lo
			best_cols = cols
	if best_w <= 10.5:
		return result
	var w: float = minf(best_w, MAX_BOTTLE_WIDTH)
	var gap_x: float = w * GAP_X_RATIO
	var gap_y: float = w * gap_y_ratio
	var lift: float = w * LIFT_RATIO
	var rows: int = int(ceil(float(n) / float(best_cols)))
	# Row heights are driven by the tallest bottle in each row.
	var row_heights: Array[float] = []
	var block_h: float = 0.0
	for r in rows:
		var row_h: float = 0.0
		for idx in range(r * best_cols, mini(n, (r + 1) * best_cols)):
			row_h = maxf(row_h, BottleArt.total_height(w, cap_arr[idx]))
		row_heights.append(row_h)
		block_h += row_h
	block_h += gap_y * float(rows - 1)
	var spare: float = area.y - pad_top - 2.0 * lift - block_h
	var y_cursor: float = pad_top + lift + maxf(0.0, spare) * 0.5
	for r in rows:
		var row_h2: float = row_heights[r]
		var start_idx: int = r * best_cols
		var row_count: int = mini(best_cols, n - start_idx)
		var row_w: float = float(row_count) * w + float(row_count - 1) * gap_x
		var x0: float = (area.x - row_w) * 0.5
		for c in row_count:
			var idx2: int = start_idx + c
			var h_i: float = BottleArt.total_height(w, cap_arr[idx2])
			positions.append(Vector2(x0 + float(c) * (w + gap_x), y_cursor + row_h2 - h_i))
		y_cursor += row_h2 + gap_y
	result["positions"] = positions
	result["width"] = w
	result["height"] = block_h
	result["cols"] = best_cols
	result["rows"] = rows
	return result


static func _fits(w: float, cols: int, n: int, cap_arr: Array[int], area: Vector2, pad_top: float, gap_y_ratio: float) -> bool:
	var rows: int = int(ceil(float(n) / float(cols)))
	var total_w: float = float(cols) * w + float(cols - 1) * w * GAP_X_RATIO
	if total_w > area.x:
		return false
	var block_h: float = float(rows - 1) * w * gap_y_ratio
	for r in rows:
		var row_h: float = 0.0
		for idx in range(r * cols, mini(n, (r + 1) * cols)):
			row_h = maxf(row_h, BottleArt.total_height(w, cap_arr[idx]))
		block_h += row_h
	return block_h + pad_top + 2.0 * w * LIFT_RATIO <= area.y
