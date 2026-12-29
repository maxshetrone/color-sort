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

var _outline: PackedVector2Array = PackedVector2Array()
var _skin: Dictionary = {}
var _sb_lip: StyleBoxFlat
var _sb_slot_plain: StyleBoxFlat
var _sb_slot_bottom: StyleBoxFlat
var _sb_hover: StyleBoxFlat
var _sb_lock: StyleBoxFlat
var _pill_styles: Dictionary = {}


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
	bottom_r = BottleArt.bottom_radius(width)
	size = Vector2(width, BottleArt.total_height(width, cap))
	_outline = BottleArt.silhouette(width, size.y)
	configured = true
	_rebuild_styles()
	queue_redraw()


func _rebuild_styles() -> void:
	var w: float = body_w
	var skin: Dictionary = UiKit.bottle_skin(App.skin_id)
	_skin = skin
	var stroke: int = maxi(2, int(round(BottleArt.outline_width(w))))
	var r_lip: int = int(round(rim_h * 0.46))
	_sb_lip = BottleArt.style(skin["rim_bg"], r_lip, r_lip, r_lip, r_lip, skin["rim_border"], stroke)
	var pad_x: float = maxf(1.5, inner_w * 0.055)
	var pill_w: float = inner_w - 2.0 * pad_x
	var r_pill: int = int(round(minf(pill_w * 0.16, slot_h * 0.34)))
	_sb_slot_plain = BottleArt.style(Color(1, 1, 1, 0.035), r_pill, r_pill, r_pill, r_pill, Color(1, 1, 1, 0.10), 1)
	_sb_slot_bottom = _sb_slot_plain
	_sb_hover = BottleArt.style(Color(1, 1, 1, 0.24), r_pill, r_pill, r_pill, r_pill, Color(1, 1, 1, 0.75), 2)
	var rb: int = int(round(bottom_r))
	_sb_lock = BottleArt.style(Color.TRANSPARENT, r_lip, r_lip, rb, rb, Color("#ffd93d"), 2)
	_pill_styles.clear()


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
	if _outline.is_empty():
		return
	var h_total: float = size.y
	var units: Array = _units()
	var hover_active: bool = _hover_slot >= 0 and not locked
	BottleArt.draw_shell(self, _outline, body_w, _skin, hover_active, _sb_lip)
	# empty slot guides
	var pad_x: float = maxf(1.5, inner_w * 0.055)
	for i in range(units.size(), _capacity):
		var bottom_y: float = cav_bot - float(i) * slot_h
		var rect := Rect2(wall_t + pad_x, bottom_y - slot_h + 3.0, inner_w - 2.0 * pad_x, slot_h - 6.0)
		draw_style_box(_sb_slot_plain, rect)
	# liquid blocks
	BottleArt.draw_liquid(self, units, slot_h, cav_bot, wall_t, inner_w, 0.0, -1, 0.0, false, App.colorblind, _pill_styles)
	if locked:
		draw_style_box(_sb_lock, Rect2(-4.0, -4.0, body_w + 8.0, h_total + 8.0))
	if _hover_slot >= 0 and not locked:
		_draw_hover(units)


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
		var h_pad: float = maxf(1.5, inner_w * 0.055)
		var rect := Rect2(wall_t + h_pad, bottom_y - slot_h + 1.5, inner_w - 2.0 * h_pad, slot_h - 3.0)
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
