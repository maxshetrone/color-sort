class_name EditBottleView
extends Control
## Editable bottle widget for the level editor: click / drag to paint colors.
## Left click with a color  -> fill empty slots up to the clicked one, or
##                             recolor the clicked layer.
## Left click with the eraser / right click -> remove the clicked layer.

signal edited

var editor = null # reference to the editor script (duck-typed)
var bottle_idx: int = 0

# metrics (same math as BottleView)
var body_w: float = 64.0
var slot_h: float = 36.0
var wall_t: float = 5.0
var rim_h: float = 10.0
var cav_top: float = 12.0
var cav_bot: float = 156.0
var inner_w: float = 54.0
var bottom_r: float = 27.0
var _capacity: int = 4
var configured: bool = false
var locked: bool = false

var _hover_slot: int = -1
var _dragging: bool = false
var _last_slot: int = -1

var _sb_glass: StyleBoxFlat
var _sb_rim: StyleBoxFlat
var _sb_gloss: StyleBoxFlat
var _sb_shade: StyleBoxFlat
var _sb_surface_shine: StyleBoxFlat
var _sb_slot_plain: StyleBoxFlat
var _sb_slot_bottom: StyleBoxFlat
var _sb_hover: StyleBoxFlat
var _sb_lock: StyleBoxFlat
var _sb_layers: Dictionary = {}
var _border_base: Color = Color(1, 1, 1, 0.30)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_NONE


func setup(width: float, cap: int) -> void:
	_capacity = cap
	body_w = width
	slot_h = BottleArt.slot_height(width)
	wall_t = BottleArt.wall(width)
	rim_h = BottleArt.rim_height(width)
	cav_top = BottleArt.cavity_top(width)
	cav_bot = cav_top + slot_h * float(cap)
	inner_w = width - 2.0 * wall_t
	bottom_r = inner_w * 0.5
	size = Vector2(width, BottleArt.total_height(width, cap))
	configured = true
	_rebuild_styles()
	queue_redraw()


func _rebuild_styles() -> void:
	var w: float = body_w
	var skin: Dictionary = UiKit.bottle_skin(App.skin_id)
	var border_w: int = int(skin["border_w"])
	var r_body_bottom: int = int(round(w * 0.5))
	var r_body_top: int = int(round(rim_h * 0.5))
	_border_base = skin["glass_border"]
	_sb_glass = BottleArt.style(skin["glass_bg"], r_body_top, r_body_top, r_body_bottom, r_body_bottom, _border_base, border_w)
	var r_rim: int = int(round(rim_h * 0.45))
	_sb_rim = BottleArt.style(skin["rim_bg"], r_rim, r_rim, r_rim, r_rim, skin["rim_border"], border_w)
	var strip_w: float = maxf(4.0, inner_w * 0.13)
	var strip_r: int = int(round(strip_w * 0.5))
	_sb_gloss = BottleArt.style(Color(1, 1, 1, float(skin["gloss"])), strip_r, strip_r, strip_r, strip_r)
	_sb_shade = BottleArt.style(Color(0, 0, 0, 0.09), strip_r, strip_r, strip_r, strip_r)
	var r_surf: int = int(round(maxf(3.0, w * 0.075)))
	_sb_surface_shine = BottleArt.style(Color(1, 1, 1, 0.22), r_surf, r_surf, 2, 2)
	_sb_slot_plain = BottleArt.style(Color(1, 1, 1, 0.045), 8, 8, 8, 8, Color(1, 1, 1, 0.14), 1)
	var rb: int = maxi(6, int(round(bottom_r)) - 3)
	_sb_slot_bottom = BottleArt.style(Color(1, 1, 1, 0.045), 8, 8, rb, rb, Color(1, 1, 1, 0.14), 1)
	_sb_hover = BottleArt.style(Color(1, 1, 1, 0.24), 8, 8, 8, 8, Color(1, 1, 1, 0.75), 2)
	_sb_lock = BottleArt.style(Color.TRANSPARENT, r_body_top, r_body_top, r_body_bottom, r_body_bottom, Color("#ffd93d"), 2)
	_sb_layers.clear()


func _layer_style(rounded_bottom: bool, rounded_top: bool) -> StyleBoxFlat:
	var key: String = ("b" if rounded_bottom else "-") + ("t" if rounded_top else "-")
	if _sb_layers.has(key):
		return _sb_layers[key]
	var rb: int = int(round(bottom_r)) if rounded_bottom else 0
	var rt: int = int(round(maxf(3.0, body_w * 0.075))) if rounded_top else 0
	var sb: StyleBoxFlat = BottleArt.style(Color.WHITE, rt, rt, rb, rb)
	_sb_layers[key] = sb
	return sb


func _units() -> Array:
	if editor == null:
		return []
	var all: Array = editor.level.bottles
	if bottle_idx < 0 or bottle_idx >= all.size():
		return []
	return all[bottle_idx]


func _slot_at(pos: Vector2) -> int:
	if pos.x < 0.0 or pos.x > body_w:
		return -1
	var rel: float = cav_bot - pos.y
	if rel < 0.0:
		return -1
	var s: int = int(floor(rel / slot_h))
	if s < 0 or s >= _capacity:
		return -1
	return s


func _gui_input(event: InputEvent) -> void:
	if editor == null or locked:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_dragging = true
				_last_slot = -1
				_paint_at(mb.position)
				accept_event()
			else:
				_dragging = false
				_last_slot = -1
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			_erase_at(mb.position)
			accept_event()
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		var hs: int = _slot_at(mm.position)
		if hs != _hover_slot:
			_hover_slot = hs
			queue_redraw()
		if _dragging:
			_paint_at(mm.position)


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		if _hover_slot != -1:
			_hover_slot = -1
			queue_redraw()


func _paint_at(pos: Vector2) -> void:
	if locked:
		return
	var slot: int = _slot_at(pos)
	if slot < 0 or slot == _last_slot:
		return
	_last_slot = slot
	var units: Array = _units()
	var sel: int = int(editor.selected_color)
	var changed: bool = false
	if sel >= 0:
		if slot >= units.size():
			if units.size() < _capacity:
				var add_count: int = mini(slot - units.size() + 1, _capacity - units.size())
				for _i in add_count:
					units.append(sel)
				changed = true
		else:
			if int(units[slot]) != sel:
				units[slot] = sel
				changed = true
	else:
		if slot < units.size():
			units.remove_at(slot)
			changed = true
	if changed:
		edited.emit()
		queue_redraw()


func _erase_at(pos: Vector2) -> void:
	if locked:
		return
	var slot: int = _slot_at(pos)
	if slot < 0:
		return
	var units: Array = _units()
	if slot < units.size():
		units.remove_at(slot)
		edited.emit()
		queue_redraw()


func _draw() -> void:
	if _sb_glass == null:
		return
	var h_total: float = size.y
	var units: Array = _units()
	var hover_active: bool = _hover_slot >= 0 and not locked
	_sb_glass.border_color = _border_base.lightened(0.35) if hover_active else _border_base
	draw_style_box(_sb_glass, Rect2(0.0, 0.0, body_w, h_total))
	# empty slot guides
	for i in range(units.size(), _capacity):
		var bottom_y: float = cav_bot - float(i) * slot_h
		var rect := Rect2(wall_t + 2.0, bottom_y - slot_h + 3.0, inner_w - 4.0, slot_h - 6.0)
		var sb: StyleBoxFlat = _sb_slot_bottom if i == 0 else _sb_slot_plain
		draw_style_box(sb, rect)
	# liquid layers
	var total: int = units.size()
	for i in total:
		var bottom_y2: float = cav_bot - float(i) * slot_h
		_draw_layer_unit(Rect2(wall_t, bottom_y2 - slot_h, inner_w, slot_h), int(units[i]), i == 0, i == total - 1)
	_draw_gloss()
	draw_style_box(_sb_rim, Rect2(-2.0, 0.0, body_w + 4.0, rim_h))
	if locked:
		draw_style_box(_sb_lock, Rect2(-4.0, -4.0, body_w + 8.0, h_total + 8.0))
	if _hover_slot >= 0 and not locked:
		_draw_hover(units)


func _draw_layer_unit(rect: Rect2, color_id: int, rounded_bottom: bool, surface: bool) -> void:
	var col: Color = GamePalette.color_for(color_id)
	var sb: StyleBoxFlat = _layer_style(rounded_bottom, surface)
	sb.bg_color = col
	draw_style_box(sb, rect)
	if surface:
		var shine_h: float = minf(5.0, rect.size.y * 0.30)
		if shine_h >= 1.0:
			_sb_surface_shine.bg_color = col.lightened(0.28)
			_sb_surface_shine.bg_color.a = 0.75
			draw_style_box(_sb_surface_shine, Rect2(rect.position.x + 2.0, rect.position.y + 0.5, rect.size.x - 4.0, shine_h))
	if App.colorblind:
		var rr: float = minf(rect.size.x * 0.22, rect.size.y * 0.30)
		if rr >= 3.0:
			SymbolArt.draw(self, color_id, rect.position + rect.size * 0.5, rr, Color(1.0, 1.0, 1.0, 0.58))


func _draw_gloss() -> void:
	var strip_w: float = maxf(4.0, inner_w * 0.13)
	var gy: float = cav_top + slot_h * 0.20
	var gh: float = (cav_bot - cav_top) - slot_h * 0.42
	if gh > 10.0:
		draw_style_box(_sb_gloss, Rect2(wall_t + inner_w * 0.14, gy, strip_w, gh))
		draw_style_box(_sb_shade, Rect2(wall_t + inner_w - inner_w * 0.16 - strip_w, gy + 4.0, strip_w, gh - 8.0))


func _draw_hover(units: Array) -> void:
	var sel: int = int(editor.selected_color)
	var from_slot: int = 0
	var to_slot: int = 0
	var mode: String = "none"
	if sel >= 0:
		if _hover_slot >= units.size():
			if units.size() >= _capacity:
				return
			mode = "add"
			from_slot = units.size()
			to_slot = mini(_hover_slot, _capacity - 1)
		else:
			mode = "recolor"
			from_slot = _hover_slot
			to_slot = _hover_slot
	else:
		if _hover_slot < units.size():
			mode = "erase"
			from_slot = _hover_slot
			to_slot = _hover_slot
		else:
			return
	if to_slot < from_slot:
		return
	for s in range(from_slot, to_slot + 1):
		var bottom_y: float = cav_bot - float(s) * slot_h
		var rect := Rect2(wall_t + 1.0, bottom_y - slot_h + 1.0, inner_w - 2.0, slot_h - 2.0)
		if mode == "add":
			var c: Color = GamePalette.color_for(sel)
			_sb_hover.bg_color = Color(c, 0.45)
			_sb_hover.border_color = Color(c.lightened(0.35), 0.95)
		elif mode == "erase":
			_sb_hover.bg_color = Color(1.0, 0.35, 0.40, 0.30)
			_sb_hover.border_color = Color(1.0, 0.50, 0.55, 0.85)
		else:
			_sb_hover.bg_color = Color(1, 1, 1, 0.22)
			_sb_hover.border_color = Color(1, 1, 1, 0.75)
		draw_style_box(_sb_hover, rect)
